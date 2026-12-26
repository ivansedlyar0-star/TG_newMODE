#pragma once

#include <QNetworkAccessManager>
#include <QNetworkCookieJar>
#include <QObject>
#include <QString>

// Official my.telegram.org web authorization helper (ZERO hardcoded keys!).
// Lets users obtain their own personal api_id & api_hash using only their
// phone number and the confirmation code Telegram sends to their app / Telegram Web.
class MyTelegramAuth : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString step READ step NOTIFY changed) // "idle" | "sending" | "code_sent" | "verifying" | "creating_app" | "done" | "error"
    Q_PROPERTY(QString statusText READ statusText NOTIFY changed)
    Q_PROPERTY(QString phone READ phone NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)

public:
    explicit MyTelegramAuth(QObject* parent = nullptr);

    QString step() const { return m_step; }
    QString statusText() const { return m_statusText; }
    QString phone() const { return m_phone; }
    bool busy() const { return m_step == "sending" || m_step == "verifying" || m_step == "creating_app"; }

    Q_INVOKABLE void sendConfirmationCode(const QString& phone);
    Q_INVOKABLE void verifyConfirmationCode(const QString& code);
    Q_INVOKABLE void reset();
    Q_INVOKABLE void openTelegramWeb();
    Q_INVOKABLE void openMyTelegramPortal();

signals:
    void changed();
    void credentialsObtained(int apiId, QString apiHash, QString phone);
    void failed(QString errorMessage);

private:
    void fetchAppsPage();
    void createAppWithHash(const QString& hash);
    bool tryParseCredentials(const QString& html, int& outApiId, QString& outApiHash) const;
    QString parseCreateHash(const QString& html) const;
    void setError(const QString& msg);
    static QString normalizePhone(const QString& raw);

    QNetworkAccessManager m_nam;
    QNetworkCookieJar* m_cookies = nullptr;
    QString m_step = "idle";
    QString m_statusText;
    QString m_phone;
    QString m_randomHash;
};
