#include "chatmodel.h"
#include "messagemodel.h"
#include "mytelegramauth.h"
#include "perfmonitor.h"
#include "qrprovider.h"
#include "syncclient.h"
#include "themeengine.h"
#include "tgbridge.h"

#include <QCoreApplication>
#include <QDir>
#include <QElapsedTimer>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QTimer>
#include <cstdio>

int main(int argc, char* argv[]) {
    QElapsedTimer bootTimer;
    bootTimer.start();

    QQuickStyle::setStyle("Basic");
    QCoreApplication::setOrganizationName("TG_newMODE");
    QCoreApplication::setApplicationName("RevolverTG");

    QGuiApplication app(argc, argv);

    bool argPreview = false;
    bool argBench = false;
    QString argPreset;
    QString argLayout;
    QString argProfileOpen;
    QString argSettingsOpen;
    QString argScreenshot;

    const QStringList args = QCoreApplication::arguments();
    for (int i = 1; i < args.size(); ++i) {
        if (args[i] == "--preview") argPreview = true;
        else if (args[i] == "--bench") argBench = true;
        else if (args[i] == "--preset" && i + 1 < args.size()) argPreset = args[++i];
        else if (args[i] == "--layout" && i + 1 < args.size()) argLayout = args[++i];
        else if (args[i] == "--open-profile") argProfileOpen = "1";
        else if (args[i] == "--open-settings") argSettingsOpen = "1";
        else if (args[i] == "--screenshot" && i + 1 < args.size()) argScreenshot = args[++i];
    }

    QString configDir = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
    QString dataDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(configDir);
    QDir().mkpath(dataDir);

    ThemeEngine theme(configDir);
    if (!argPreset.isEmpty()) theme.applyPreset(argPreset);
    if (!argLayout.isEmpty()) theme.setLayoutMode(argLayout);

    ChatModel chatModel;
    MessageModel messageModel;
    TgBridge bridge(dataDir, &chatModel, &messageModel);
    MyTelegramAuth webAuth;
    SyncClient syncClient(&bridge);
    syncClient.setServerUrl(theme.syncServerUrl());

    QObject::connect(&webAuth, &MyTelegramAuth::credentialsObtained, &bridge,
                     [&](int apiId, const QString& apiHash, const QString& phone) {
        bridge.saveApiCredentialsAndPhone(apiId, apiHash, phone);
    });

    QObject::connect(&theme, &ThemeEngine::syncConfigChanged, &syncClient, [&]() {
        syncClient.setServerUrl(theme.syncServerUrl());
    });

    // When Telegram loads dialogs, batch-fetch custom profiles for ALL users in one request!
    QObject::connect(&bridge, &TgBridge::dialogsReadyForSync, &syncClient, [&](const QVariantList& userIds) {
        if (bridge.previewMode()) {
            QHash<qint64, QVariantMap> demoProfiles;
            bridge.populatePreviewProfiles(demoProfiles);
            syncClient.setLocalPreviewProfiles(demoProfiles);
        }
        syncClient.fetchProfilesBatch(userIds);
    });

    // Mark mod users directly inside the chat list when their custom profile arrives live!
    QObject::connect(&syncClient, &SyncClient::profileReceived, &chatModel, [&](qint64 uid, const QVariantMap& p) {
        chatModel.markModUser(
            uid,
            p["status_emoji"].toString(),
            syncClient.resolveMediaUrl(p["status_image_url"].toString()),
            p["avatar_frame_preset"].toString(),
            syncClient.resolveMediaUrl(p["avatar_frame_url"].toString())
        );
    });

    QObject::connect(&syncClient, &SyncClient::mediaUploaded, &theme, [&](const QString& targetField, const QString& remoteUrl, bool isAnimated) {
        QString full = syncClient.resolveMediaUrl(remoteUrl);
        if (targetField == "banner") {
            theme.setMyBannerUrl(full);
            theme.setMyBannerIsAnimated(isAnimated);
        } else if (targetField == "profile_bg") {
            theme.setMyProfileBgUrl(full);
        } else if (targetField == "avatar_frame") {
            theme.setMyAvatarFrameUrl(full);
        } else if (targetField == "status_image") {
            theme.setMyStatusImageUrl(full);
        } else if (targetField == "wallpaper") {
            theme.setWallpaperUrl(full);
        }
        theme.save();
    });

    // Start live WebSocket sync silently in background
    syncClient.connectLive();

    if (argBench) {
        bridge.loadBenchmarkDataset(1500, 1000);
    } else if (argPreview) {
        bridge.enterPreviewMode();
    } else if (bridge.apiId() > 0 && !bridge.apiHash().isEmpty()) {
        bridge.connectTelegram();
    }

    qint64 startupMs = bootTimer.elapsed();
    PerfMonitor perf(startupMs);

    QQmlApplicationEngine engine;
    engine.addImageProvider("qr", new QrImageProvider());
    auto* ctx = engine.rootContext();
    ctx->setContextProperty("theme", &theme);
    ctx->setContextProperty("chatModel", &chatModel);
    ctx->setContextProperty("messageModel", &messageModel);
    ctx->setContextProperty("tg", &bridge);
    ctx->setContextProperty("webAuth", &webAuth);
    ctx->setContextProperty("syncClient", &syncClient);
    ctx->setContextProperty("perf", &perf);
    ctx->setContextProperty("initialOpenProfile", !argProfileOpen.isEmpty());
    ctx->setContextProperty("initialOpenSettings", !argSettingsOpen.isEmpty());

    engine.load(QUrl("qrc:/qml/Main.qml"));
    if (engine.rootObjects().isEmpty()) {
        return 1;
    }

    auto* win = qobject_cast<QQuickWindow*>(engine.rootObjects().first());
    if (win) {
        QObject::connect(win, &QQuickWindow::frameSwapped, &perf, &PerfMonitor::recordFrameSwapped);
        QObject::connect(win, &QQuickWindow::sceneGraphInitialized, &perf, [win, &perf]() {
            auto api = win->rendererInterface()->graphicsApi();
            QString name = "Software";
            if (api == QSGRendererInterface::Vulkan) name = "Vulkan";
            else if (api == QSGRendererInterface::OpenGL) name = "OpenGL";
            else if (api == QSGRendererInterface::Metal) name = "Metal";
            else if (api == QSGRendererInterface::Direct3D11) name = "D3D11";
            perf.setRhiBackend(name);
        });
    }

    if (argBench && win) {
        // Measure filter latency across 1,500 chats + warm render frames, then output JSON
        QTimer::singleShot(1800, &app, [&, win]() {
            QElapsedTimer filterTimer;
            filterTimer.start();
            chatModel.setSearchQuery("Benchmark Chat #123");
            int matched = chatModel.rowCount();
            chatModel.setSearchQuery("");
            double filterMs = static_cast<double>(filterTimer.nsecsElapsed()) / 1e6;

            QJsonObject report{
                {"app", "TG_newMODE (RevolverTG)"},
                {"startup_ms", static_cast<double>(startupMs)},
                {"rss_mb", perf.currentRssMb()},
                {"fps", perf.fps()},
                {"frame_ms_p95", perf.frameMsP95()},
                {"rhi_backend", perf.rhiBackend()},
                {"chats_loaded", chatModel.totalCount()},
                {"messages_loaded", messageModel.rowCount()},
                {"search_filter_ms_1500_chats", filterMs},
                {"search_matched", matched},
                {"sync_profiles_cached", syncClient.cachedProfilesCount()},
            };
            std::puts(QJsonDocument(report).toJson(QJsonDocument::Compact).constData());
            std::fflush(stdout);
            app.quit();
        });
    } else if (!argScreenshot.isEmpty() && win) {
        QTimer::singleShot(1200, &app, [&, win, argScreenshot]() {
            QImage snap = win->grabWindow();
            snap.save(argScreenshot);
            std::fprintf(stderr, "saved screenshot: %s (%dx%d) rss=%.1fMB boot=%lldms\n",
                         argScreenshot.toUtf8().constData(), snap.width(), snap.height(),
                         perf.currentRssMb(), static_cast<long long>(startupMs));
            app.quit();
        });
    }

    return app.exec();
}
