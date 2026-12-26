#pragma once

#include <QNetworkAccessManager>
#include <QNetworkCookieJar>
#include <QNetworkReply>
#include <QObject>
#include <QPointer>
#include <QString>
#include <QTimer>

// Official my.telegram.org web authorization helper (no hardcoded API keys).
// Uses HTTP/1.1 + explicit cancelable request watchdog to avoid TLS/HTTP2 hangs on VPN/TUN routes.
class MyTelegramAuth : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString step READ step NOTIFY changed) // "idle" | "sending" | "code_sent" | "verifying" | "creating_app" | "done" | "error"
    Q_PROPERTY(QString statusText READ statusText NOTIFY changed)
    Q_PROPERTY(QString phone READ phone NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(bool showPortalLink READ showPortalLink NOTIFY changed)

public:
    explicit MyTelegramAuth(QObject* parent = nullptr);

    QString step() const { return m_step; }
    QString statusText() const { return m_statusText; }
    QString phone() const { return m_phone; }
    bool busy() const { return m_step == "sending" || m_step == "verifying" || m_step == "creating_app"; }
    bool showPortalLink() const { return m_showPortalLink; }

    Q_INVOKABLE void sendConfirmationCode(const QString& phone);
    Q_INVOKABLE void verifyConfirmationCode(const QString& code);
    Q_INVOKABLE void cancel();
    Q_INVOKABLE void reset();
    Q_INVOKABLE void openTelegramWeb();
    Q_INVOKABLE void openMyTelegramPortal();

    static bool tryParseCredentials(const QString& html, int& outApiId, QString& outApiHash);
    static QString parseCreateHash(const QString& html);

signals:
    void changed();
    void credentialsObtained(int apiId, QString apiHash, QString phone);
    void failed(QString errorMessage);

private:
    void prepareRequest(QNetworkRequest& req, const QString& referer, bool isAjax) const;
    void trackReply(QNetworkReply* reply, int timeoutMs, const QString& timeoutMsg);
    void clearActiveReply();
    void fetchAppsPage();
    void createAppWithHash(const QString& hash);
    static QString extractServerError(const QByteArray& body);
    void setError(const QString& msg, bool portalLink = true);
    static QString normalizePhone(const QString& raw);

    QNetworkAccessManager m_nam;
    QNetworkCookieJar* m_cookies = nullptr;
    QPointer<QNetworkReply> m_activeReply;
    QTimer m_watchdog;
    QString m_timeoutMsg;
    QString m_step = "idle";
    QString m_statusText;
    QString m_phone;
    QString m_randomHash;
    bool m_showPortalLink = false;
    bool m_createAttempted = false;
};
