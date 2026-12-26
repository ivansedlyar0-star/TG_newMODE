#include "syncclient.h"
#include "tgbridge.h"

#include <QCryptographicHash>
#include <QDateTime>
#include <QFile>
#include <QFileInfo>
#include <QHttpMultiPart>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRandomGenerator>
#include <QSslSocket>
#include <QUrl>

SyncClient::SyncClient(TgBridge* bridge, QObject* parent)
    : QObject(parent)
    , m_bridge(bridge)
{
    m_reconnectTimer.setInterval(5000);
    m_reconnectTimer.setSingleShot(true);
    connect(&m_reconnectTimer, &QTimer::timeout, this, &SyncClient::openWsSocket);

    m_pingTimer.setInterval(25000);
    connect(&m_pingTimer, &QTimer::timeout, this, [this]() {
        if (m_connected && m_wsHandshakeDone) {
            sendWsText(QStringLiteral(R"({"type":"ping"})"));
        }
    });
}

void SyncClient::setServerUrl(const QString& url) {
    QString clean = url.trimmed();
    while (clean.endsWith('/')) clean.chop(1);
    if (m_serverUrl == clean) return;
    m_serverUrl = clean;
    emit connectionChanged();
    connectLive();
}

void SyncClient::setLocalPreviewProfiles(const QHash<qint64, QVariantMap>& profiles) {
    for (auto it = profiles.begin(); it != profiles.end(); ++it) {
        m_profiles.insert(it.key(), it.value());
        emit profileReceived(it.key(), it.value());
    }
    emit profilesUpdated();
}

void SyncClient::connectLive() {
    if (m_serverUrl.isEmpty()) return;
    checkHealth();
    openWsSocket();
}

void SyncClient::checkHealth() {
    QNetworkRequest req(QUrl(m_serverUrl + "/health"));
    req.setTransferTimeout(4000);
    auto* reply = m_nam.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        reply->deleteLater();
        bool ok = (reply->error() == QNetworkReply::NoError);
        if (!ok && m_connected) {
            m_connected = false;
            emit connectionChanged();
        }
    });
}

void SyncClient::openWsSocket() {
    if (m_ws) {
        m_ws->disconnect(this);
        m_ws->abort();
        m_ws->deleteLater();
        m_ws = nullptr;
    }
    m_wsHandshakeDone = false;
    m_wsBuffer.clear();

    QUrl u(m_serverUrl);
    if (!u.isValid() || u.host().isEmpty()) return;
    bool useTls = (u.scheme() == "https" || u.scheme() == "wss");
    int port = u.port(useTls ? 443 : 80);

    if (useTls) {
        m_ws = new QSslSocket(this);
    } else {
        m_ws = new QTcpSocket(this);
    }

    connect(m_ws, &QTcpSocket::connected, this, [this, u, port]() {
        QByteArray nonce(16, 0);
        for (int i = 0; i < 16; ++i) {
            nonce[i] = static_cast<char>(QRandomGenerator::global()->generate() & 0xFF);
        }
        QByteArray key = nonce.toBase64();
        QByteArray hostHeader = u.host().toUtf8();
        if (port != 80 && port != 443) hostHeader += ":" + QByteArray::number(port);
        QByteArray path = u.path().toUtf8() + "/v1/ws";
        QByteArray req =
            "GET " + path + " HTTP/1.1\r\n"
            "Host: " + hostHeader + "\r\n"
            "Upgrade: websocket\r\n"
            "Connection: Upgrade\r\n"
            "Sec-WebSocket-Key: " + key + "\r\n"
            "Sec-WebSocket-Version: 13\r\n\r\n";
        m_ws->write(req);
    });

    connect(m_ws, &QTcpSocket::readyRead, this, &SyncClient::onWsData);
    connect(m_ws, &QTcpSocket::disconnected, this, [this]() {
        bool was = m_connected;
        m_connected = false;
        m_wsHandshakeDone = false;
        m_pingTimer.stop();
        if (was) emit connectionChanged();
        m_reconnectTimer.start();
    });
    connect(m_ws, &QAbstractSocket::errorOccurred, this, [this](QAbstractSocket::SocketError) {
        if (m_connected) {
            m_connected = false;
            emit connectionChanged();
        }
        m_pingTimer.stop();
        if (!m_reconnectTimer.isActive()) m_reconnectTimer.start();
    });

    if (useTls) {
        static_cast<QSslSocket*>(m_ws)->connectToHostEncrypted(u.host(), static_cast<quint16>(port));
    } else {
        m_ws->connectToHost(u.host(), static_cast<quint16>(port));
    }
}

void SyncClient::onWsData() {
    if (!m_ws) return;
    m_wsBuffer.append(m_ws->readAll());

    if (!m_wsHandshakeDone) {
        int hdrEnd = m_wsBuffer.indexOf("\r\n\r\n");
        if (hdrEnd < 0) return;
        QByteArray headers = m_wsBuffer.left(hdrEnd);
        m_wsBuffer.remove(0, hdrEnd + 4);
        if (!headers.contains("101")) {
            m_ws->disconnectFromHost();
            return;
        }
        m_wsHandshakeDone = true;
        m_connected = true;
        m_pingTimer.start();
        emit connectionChanged();
    }

    // Minimal RFC 6455 frame decoder (server->client frames are unmasked)
    while (m_wsBuffer.size() >= 2) {
        quint8 b0 = static_cast<quint8>(m_wsBuffer[0]);
        quint8 b1 = static_cast<quint8>(m_wsBuffer[1]);
        quint8 opcode = b0 & 0x0F;
        bool masked = (b1 & 0x80) != 0;
        quint64 len = b1 & 0x7F;
        int offset = 2;

        if (len == 126) {
            if (m_wsBuffer.size() < 4) return;
            len = (static_cast<quint8>(m_wsBuffer[2]) << 8) | static_cast<quint8>(m_wsBuffer[3]);
            offset = 4;
        } else if (len == 127) {
            if (m_wsBuffer.size() < 10) return;
            len = 0;
            for (int i = 0; i < 8; ++i) {
                len = (len << 8) | static_cast<quint8>(m_wsBuffer[2 + i]);
            }
            offset = 10;
        }
        if (masked) offset += 4;
        if (static_cast<quint64>(m_wsBuffer.size()) < static_cast<quint64>(offset) + len) return;

        QByteArray payload = m_wsBuffer.mid(offset, static_cast<int>(len));
        if (masked) {
            QByteArray mask = m_wsBuffer.mid(offset - 4, 4);
            for (int i = 0; i < payload.size(); ++i) payload[i] = payload[i] ^ mask[i % 4];
        }
        m_wsBuffer.remove(0, offset + static_cast<int>(len));

        if (opcode == 0x1) {
            handleIncomingJson(payload);
        } else if (opcode == 0x8) {
            m_ws->disconnectFromHost();
            return;
        } else if (opcode == 0x9) {
            // Reply Pong
            QByteArray frame;
            frame.append(static_cast<char>(0x8A));
            frame.append(static_cast<char>(0x80 | (payload.size() & 0x7F)));
            frame.append(4, '\0');
            frame.append(payload.left(125));
            m_ws->write(frame);
        }
    }
}

void SyncClient::sendWsText(const QString& text) {
    if (!m_ws || !m_wsHandshakeDone) return;
    QByteArray payload = text.toUtf8();
    QByteArray frame;
    frame.append(static_cast<char>(0x81)); // FIN + text frame
    if (payload.size() < 126) {
        frame.append(static_cast<char>(0x80 | payload.size()));
    } else if (payload.size() < 65536) {
        frame.append(static_cast<char>(0x80 | 126));
        frame.append(static_cast<char>((payload.size() >> 8) & 0xFF));
        frame.append(static_cast<char>(payload.size() & 0xFF));
    } else {
        return;
    }
    QByteArray mask(4, 0);
    for (int i = 0; i < 4; ++i) {
        mask[i] = static_cast<char>(QRandomGenerator::global()->generate() & 0xFF);
    }
    frame.append(mask);
    for (int i = 0; i < payload.size(); ++i) {
        frame.append(static_cast<char>(payload[i] ^ mask[i % 4]));
    }
    m_ws->write(frame);
}

void SyncClient::handleIncomingJson(const QByteArray& json) {
    auto doc = QJsonDocument::fromJson(json);
    if (!doc.isObject()) return;
    QJsonObject obj = doc.object();
    QString type = obj["type"].toString();
    if (type == "profile_updated" && obj["profile"].isObject()) {
        QJsonObject p = obj["profile"].toObject();
        qint64 uid = p["tg_user_id"].toInteger();
        if (uid != 0) storeProfile(uid, p.toVariantMap());
    } else if (type == "profile_deleted") {
        qint64 uid = obj["tg_user_id"].toInteger();
        m_profiles.remove(uid);
        emit profilesUpdated();
    }
}

void SyncClient::storeProfile(qint64 uid, const QVariantMap& profile) {
    m_profiles.insert(uid, profile);
    emit profileReceived(uid, profile);
    emit profilesUpdated();
}

void SyncClient::fetchProfile(qint64 tgUserId) {
    if (tgUserId <= 0 || m_serverUrl.isEmpty()) return;
    QNetworkRequest req(QUrl(m_serverUrl + "/v1/profiles/" + QString::number(tgUserId)));
    req.setTransferTimeout(5000);
    auto* reply = m_nam.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply, tgUserId]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) return;
        auto doc = QJsonDocument::fromJson(reply->readAll());
        if (doc.isObject()) storeProfile(tgUserId, doc.object().toVariantMap());
    });
}

void SyncClient::fetchProfilesBatch(const QVariantList& tgUserIds) {
    if (tgUserIds.isEmpty() || m_serverUrl.isEmpty()) return;
    QJsonArray arr;
    for (const auto& v : tgUserIds) {
        qint64 id = v.toLongLong();
        if (id > 0) arr.append(id);
    }
    if (arr.isEmpty()) return;
    QNetworkRequest req(QUrl(m_serverUrl + "/v1/profiles/batch"));
    req.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
    req.setTransferTimeout(6000);
    QByteArray body = QJsonDocument(QJsonObject{{"ids", arr}}).toJson(QJsonDocument::Compact);
    auto* reply = m_nam.post(req, body);
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) return;
        auto doc = QJsonDocument::fromJson(reply->readAll());
        QJsonObject profiles = doc.object()["profiles"].toObject();
        bool any = false;
        for (auto it = profiles.begin(); it != profiles.end(); ++it) {
            if (it.value().isObject()) {
                qint64 uid = it.key().toLongLong();
                m_profiles.insert(uid, it.value().toObject().toVariantMap());
                emit profileReceived(uid, it.value().toObject().toVariantMap());
                any = true;
            }
        }
        if (any) emit profilesUpdated();
    });
}

void SyncClient::pushMyProfile(qint64 tgUserId, const QVariantMap& profileMap) {
    if (tgUserId <= 0 || m_serverUrl.isEmpty() || !m_bridge) return;
    QString profileJson = QString::fromUtf8(
        QJsonDocument(QJsonObject::fromVariantMap(profileMap)).toJson(QJsonDocument::Compact));
    qint64 ts = QDateTime::currentSecsSinceEpoch();
    QString toSign = QString("%1:%2:%3").arg(tgUserId).arg(ts).arg(profileJson);
    QString pubkey = m_bridge->devicePubkey();
    QString sig = m_bridge->signPayload(toSign);

    if (pubkey.isEmpty() || sig.isEmpty()) {
        emit syncMessage(QStringLiteral("Локальный ключ подписи недоступен"), true);
        return;
    }

    QJsonObject body{
        {"pubkey_b64", pubkey},
        {"timestamp", ts},
        {"signature_b64", sig},
        {"profile_json", profileJson},
    };
    QNetworkRequest req(QUrl(m_serverUrl + "/v1/profiles/" + QString::number(tgUserId)));
    req.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
    req.setTransferTimeout(8000);
    auto* reply = m_nam.put(req, QJsonDocument(body).toJson(QJsonDocument::Compact));
    connect(reply, &QNetworkReply::finished, this, [this, reply, tgUserId, profileMap]() {
        reply->deleteLater();
        if (reply->error() == QNetworkReply::NoError) {
            storeProfile(tgUserId, profileMap);
            emit syncMessage(QStringLiteral("Кастом синхронизирован — другие юзеры мода видят его!"), false);
        } else {
            emit syncMessage(QStringLiteral("Не удалось синхронизировать (сервер: ") + reply->errorString() + ")", true);
        }
    });
}

void SyncClient::uploadMedia(const QString& localPathOrUrl, const QString& targetField) {
    QUrl u(localPathOrUrl);
    QString path = u.isLocalFile() ? u.toLocalFile() : localPathOrUrl;
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) {
        emit syncMessage(QStringLiteral("Не удалось открыть файл: ") + path, true);
        return;
    }
    QByteArray bytes = f.readAll();
    if (bytes.size() > 16 * 1024 * 1024) {
        emit syncMessage(QStringLiteral("Файл больше 16 МБ"), true);
        return;
    }

    QNetworkRequest req(QUrl(m_serverUrl + "/v1/media/raw"));
    QString lower = path.toLower();
    QString ct = "application/octet-stream";
    if (lower.endsWith(".png")) ct = "image/png";
    else if (lower.endsWith(".jpg") || lower.endsWith(".jpeg")) ct = "image/jpeg";
    else if (lower.endsWith(".webp")) ct = "image/webp";
    else if (lower.endsWith(".gif")) ct = "image/gif";
    else if (lower.endsWith(".mp4")) ct = "video/mp4";
    else if (lower.endsWith(".webm")) ct = "video/webm";
    req.setHeader(QNetworkRequest::ContentTypeHeader, ct);
    req.setTransferTimeout(20000);

    auto* reply = m_nam.post(req, bytes);
    connect(reply, &QNetworkReply::finished, this, [this, reply, targetField]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) {
            emit syncMessage(QStringLiteral("Ошибка загрузки медиа: ") + reply->errorString(), true);
            return;
        }
        auto obj = QJsonDocument::fromJson(reply->readAll()).object();
        QString url = obj["url"].toString();
        bool anim = obj["is_animated"].toBool();
        if (!url.isEmpty()) {
            emit mediaUploaded(targetField, url, anim);
            emit syncMessage(QStringLiteral("Медиа загружено на sync-сервер!"), false);
        }
    });
}

QVariantMap SyncClient::getCachedProfile(qint64 tgUserId) const {
    return m_profiles.value(tgUserId);
}

bool SyncClient::hasProfile(qint64 tgUserId) const {
    return m_profiles.contains(tgUserId);
}

QString SyncClient::resolveMediaUrl(const QString& rawUrl) const {
    if (rawUrl.startsWith("/v1/media/")) return m_serverUrl + rawUrl;
    return rawUrl;
}

void SyncClient::fetchCommunityThemes() {
    QNetworkRequest req(QUrl(m_serverUrl + "/v1/themes/community?limit=50"));
    req.setTransferTimeout(6000);
    auto* reply = m_nam.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError) return;
        auto obj = QJsonDocument::fromJson(reply->readAll()).object();
        emit communityThemesLoaded(obj["themes"].toArray().toVariantList());
    });
}

void SyncClient::publishCommunityTheme(qint64 authorId, const QString& authorName, const QString& name, const QString& desc, const QString& layoutMode, const QVariantMap& themeMap) {
    if (!m_bridge || name.trimmed().isEmpty()) return;
    qint64 ts = QDateTime::currentSecsSinceEpoch();
    QString toSign = QString("THEME:%1:%2:%3").arg(authorId).arg(ts).arg(name);
    QJsonObject body{
        {"author_tg_id", authorId},
        {"author_name", authorName},
        {"name", name},
        {"description", desc},
        {"layout_mode", layoutMode},
        {"preview_url", ""},
        {"theme_json", QJsonObject::fromVariantMap(themeMap)},
        {"pubkey_b64", m_bridge->devicePubkey()},
        {"timestamp", ts},
        {"signature_b64", m_bridge->signPayload(toSign)},
    };
    QNetworkRequest req(QUrl(m_serverUrl + "/v1/themes/community"));
    req.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
    auto* reply = m_nam.post(req, QJsonDocument(body).toJson(QJsonDocument::Compact));
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        reply->deleteLater();
        if (reply->error() == QNetworkReply::NoError) {
            emit syncMessage(QStringLiteral("Тема опубликована в каталог!"), false);
            fetchCommunityThemes();
        } else {
            emit syncMessage(QStringLiteral("Ошибка публикации темы"), true);
        }
    });
}
