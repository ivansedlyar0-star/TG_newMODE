#pragma once

#include <QNetworkAccessManager>
#include <QObject>
#include <QSet>
#include <QTcpSocket>
#include <QTimer>
#include <QVariantMap>

class TgBridge;

class SyncClient : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool connected READ connected NOTIFY connectionChanged)
    Q_PROPERTY(QString serverUrl READ serverUrl WRITE setServerUrl NOTIFY connectionChanged)
    Q_PROPERTY(int cachedProfilesCount READ cachedProfilesCount NOTIFY profilesUpdated)

public:
    explicit SyncClient(TgBridge* bridge, QObject* parent = nullptr);

    bool connected() const { return m_connected; }
    QString serverUrl() const { return m_serverUrl; }
    int cachedProfilesCount() const { return m_profiles.size(); }

    void setServerUrl(const QString& url);
    void setLocalPreviewProfiles(const QHash<qint64, QVariantMap>& profiles);

    Q_INVOKABLE void connectLive();
    Q_INVOKABLE void checkHealth();
    Q_INVOKABLE void fetchProfile(qint64 tgUserId);
    Q_INVOKABLE void fetchProfilesBatch(const QVariantList& tgUserIds);
    Q_INVOKABLE void pushMyProfile(qint64 tgUserId, const QVariantMap& profileMap);
    Q_INVOKABLE void uploadMedia(const QString& localPathOrUrl, const QString& targetField);
    Q_INVOKABLE QVariantMap getCachedProfile(qint64 tgUserId) const;
    Q_INVOKABLE bool hasProfile(qint64 tgUserId) const;
    Q_INVOKABLE QString resolveMediaUrl(const QString& rawUrl) const;
    Q_INVOKABLE void fetchCommunityThemes();
    Q_INVOKABLE void publishCommunityTheme(qint64 authorId, const QString& authorName, const QString& name, const QString& desc, const QString& layoutMode, const QVariantMap& themeMap);

signals:
    void connectionChanged();
    void profilesUpdated();
    void profileReceived(qint64 tgUserId, QVariantMap profile);
    void mediaUploaded(QString targetField, QString remoteUrl, bool isAnimated);
    void syncMessage(QString text, bool isError);
    void communityThemesLoaded(QVariantList themes);

private:
    void openWsSocket();
    void onWsData();
    void sendWsText(const QString& text);
    void handleIncomingJson(const QByteArray& json);
    void storeProfile(qint64 uid, const QVariantMap& profile);

    TgBridge* m_bridge = nullptr;
    QNetworkAccessManager m_nam;
    QTcpSocket* m_ws = nullptr;
    QTimer m_reconnectTimer;
    QTimer m_pingTimer;
    QString m_serverUrl = "http://127.0.0.1:8787";
    bool m_connected = false;
    bool m_wsHandshakeDone = false;
    QByteArray m_wsBuffer;
    QHash<qint64, QVariantMap> m_profiles;
};
