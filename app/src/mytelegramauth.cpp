#include "mytelegramauth.h"

#include <QDesktopServices>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkCookie>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QUrl>
#include <QUrlQuery>

MyTelegramAuth::MyTelegramAuth(QObject* parent)
    : QObject(parent)
    , m_cookies(new QNetworkCookieJar(this))
{
    m_nam.setCookieJar(m_cookies);
}

QString MyTelegramAuth::normalizePhone(const QString& raw) {
    QString out;
    for (QChar ch : raw) {
        if (ch.isDigit() || (ch == '+' && out.isEmpty())) out.append(ch);
    }
    if (!out.isEmpty() && !out.startsWith('+')) out.prepend('+');
    return out;
}

void MyTelegramAuth::reset() {
    m_step = "idle";
    m_statusText.clear();
    m_randomHash.clear();
    if (m_cookies) {
        delete m_cookies;
        m_cookies = new QNetworkCookieJar(this);
        m_nam.setCookieJar(m_cookies);
    }
    emit changed();
}

void MyTelegramAuth::openTelegramWeb() {
    QDesktopServices::openUrl(QUrl(QStringLiteral("https://web.telegram.org/k/")));
}

void MyTelegramAuth::openMyTelegramPortal() {
    QDesktopServices::openUrl(QUrl(QStringLiteral("https://my.telegram.org/apps")));
}

void MyTelegramAuth::setError(const QString& msg) {
    m_step = "error";
    m_statusText = msg;
    emit changed();
    emit failed(msg);
}

void MyTelegramAuth::sendConfirmationCode(const QString& rawPhone) {
    QString cleaned = normalizePhone(rawPhone);
    if (cleaned.size() < 7) {
        setError(QStringLiteral("Введи корректный номер в международном формате, например +79991234567"));
        return;
    }
    m_phone = cleaned;
    m_randomHash.clear();
    m_step = "sending";
    m_statusText = QStringLiteral("Отправляем код подтверждения через Telegram Web (my.telegram.org)...");
    emit changed();

    QNetworkRequest req(QUrl(QStringLiteral("https://my.telegram.org/auth/send_password")));
    req.setHeader(QNetworkRequest::ContentTypeHeader, "application/x-www-form-urlencoded; charset=UTF-8");
    req.setRawHeader("Origin", "https://my.telegram.org");
    req.setRawHeader("Referer", "https://my.telegram.org/auth");
    req.setRawHeader("X-Requested-With", "XMLHttpRequest");
    req.setRawHeader("User-Agent", "Mozilla/5.0 (X11; Linux x86_64) RevolverTG/0.1");
    req.setTransferTimeout(15000);

    QUrlQuery q;
    q.addQueryItem("phone", m_phone);
    auto* reply = m_nam.post(req, q.toString(QUrl::FullyEncoded).toUtf8());

    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        reply->deleteLater();
        QByteArray body = reply->readAll();
        if (reply->error() != QNetworkReply::NoError) {
            setError(QStringLiteral("Не удалось связаться с my.telegram.org: ") + reply->errorString());
            return;
        }
        auto doc = QJsonDocument::fromJson(body);
        if (doc.isObject() && doc.object().contains("random_hash")) {
            m_randomHash = doc.object()["random_hash"].toString();
            m_step = "code_sent";
            m_statusText = QStringLiteral("Код отправлен в твой Telegram / Telegram Web (чат Telegram). Введи его ниже:");
            emit changed();
            return;
        }
        QString txt = QString::fromUtf8(body).trimmed();
        if (txt.contains("too many", Qt::CaseInsensitive) || txt.contains("limit", Qt::CaseInsensitive)) {
            setError(QStringLiteral("Telegram временно ограничил запросы кода. Подожди пару минут или введи API ID вручную."));
        } else {
            setError(QStringLiteral("Ответ my.telegram.org: ") + (txt.isEmpty() ? QStringLiteral("неверный номер или ошибка") : txt.left(140)));
        }
    });
}

void MyTelegramAuth::verifyConfirmationCode(const QString& rawCode) {
    QString code = rawCode.trimmed();
    if (code.isEmpty() || m_randomHash.isEmpty()) {
        setError(QStringLiteral("Введи код подтверждения из сообщения Telegram"));
        return;
    }
    m_step = "verifying";
    m_statusText = QStringLiteral("Проверяем код подтверждения...");
    emit changed();

    QNetworkRequest req(QUrl(QStringLiteral("https://my.telegram.org/auth/login")));
    req.setHeader(QNetworkRequest::ContentTypeHeader, "application/x-www-form-urlencoded; charset=UTF-8");
    req.setRawHeader("Origin", "https://my.telegram.org");
    req.setRawHeader("Referer", "https://my.telegram.org/auth");
    req.setRawHeader("X-Requested-With", "XMLHttpRequest");
    req.setRawHeader("User-Agent", "Mozilla/5.0 (X11; Linux x86_64) RevolverTG/0.1");
    req.setTransferTimeout(15000);

    QUrlQuery q;
    q.addQueryItem("phone", m_phone);
    q.addQueryItem("random_hash", m_randomHash);
    q.addQueryItem("password", code);
    auto* reply = m_nam.post(req, q.toString(QUrl::FullyEncoded).toUtf8());

    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        reply->deleteLater();
        QByteArray body = reply->readAll();
        QString txt = QString::fromUtf8(body).trimmed();
        if (reply->error() != QNetworkReply::NoError) {
            setError(QStringLiteral("Ошибка проверки кода: ") + reply->errorString());
            return;
        }
        bool ok = (txt == "true" || txt.contains("\"ok\":true") || txt.contains("true"));
        if (!ok && txt.contains("Invalid", Qt::CaseInsensitive)) {
            m_step = "code_sent";
            m_statusText = QStringLiteral("Неверный код подтверждения. Скопируй его целиком из чата Telegram.");
            emit changed();
            return;
        }
        fetchAppsPage();
    });
}

void MyTelegramAuth::fetchAppsPage() {
    m_statusText = QStringLiteral("Получаем твои api_id и api_hash с my.telegram.org/apps...");
    emit changed();

    QNetworkRequest req(QUrl(QStringLiteral("https://my.telegram.org/apps")));
    req.setRawHeader("Referer", "https://my.telegram.org/");
    req.setRawHeader("User-Agent", "Mozilla/5.0 (X11; Linux x86_64) RevolverTG/0.1");
    req.setTransferTimeout(15000);

    auto* reply = m_nam.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        reply->deleteLater();
        QString html = QString::fromUtf8(reply->readAll());
        if (reply->error() != QNetworkReply::NoError) {
            setError(QStringLiteral("Не удалось открыть my.telegram.org/apps: ") + reply->errorString());
            return;
        }
        int apiId = 0;
        QString apiHash;
        if (tryParseCredentials(html, apiId, apiHash)) {
            m_step = "done";
            m_statusText = QStringLiteral("Готово! Получены личные API ключи — подключаем Telegram MTProto...");
            emit changed();
            emit credentialsObtained(apiId, apiHash, m_phone);
            return;
        }
        QString createHash = parseCreateHash(html);
        if (!createHash.isEmpty()) {
            createAppWithHash(createHash);
            return;
        }
        setError(QStringLiteral("Не удалось автоматически получить api_id/api_hash. Код мог не подойти или my.telegram.org обновил страницу — открой my.telegram.org/apps."));
    });
}

void MyTelegramAuth::createAppWithHash(const QString& hash) {
    m_step = "creating_app";
    m_statusText = QStringLiteral("Создаём твоё личное приложение RevolverTG на my.telegram.org...");
    emit changed();

    QNetworkRequest req(QUrl(QStringLiteral("https://my.telegram.org/apps/create")));
    req.setHeader(QNetworkRequest::ContentTypeHeader, "application/x-www-form-urlencoded; charset=UTF-8");
    req.setRawHeader("Origin", "https://my.telegram.org");
    req.setRawHeader("Referer", "https://my.telegram.org/apps");
    req.setRawHeader("X-Requested-With", "XMLHttpRequest");
    req.setRawHeader("User-Agent", "Mozilla/5.0 (X11; Linux x86_64) RevolverTG/0.1");
    req.setTransferTimeout(15000);

    QUrlQuery q;
    q.addQueryItem("hash", hash);
    q.addQueryItem("app_title", "RevolverTG");
    q.addQueryItem("app_shortname", "revolvertg");
    q.addQueryItem("app_url", "https://github.com/ivansedlyar0-star/TG_newMODE");
    q.addQueryItem("app_platform", "desktop");
    q.addQueryItem("app_desc", "Custom desktop Telegram theme client");

    auto* reply = m_nam.post(req, q.toString(QUrl::FullyEncoded).toUtf8());
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        reply->deleteLater();
        QString body = QString::fromUtf8(reply->readAll()).trimmed();
        if (reply->error() != QNetworkReply::NoError) {
            setError(QStringLiteral("Ошибка создания приложения на my.telegram.org: ") + reply->errorString());
            return;
        }
        if (body.compare("ERROR", Qt::CaseInsensitive) == 0) {
            setError(QStringLiteral("my.telegram.org отклонил авто-создание приложения (частая защита Telegram). Нажми «Открыть my.telegram.org» и скопируй api_id/api_hash вручную."));
            return;
        }
        // Re-fetch /apps to read newly created api_id and api_hash
        fetchAppsPage();
    });
}

bool MyTelegramAuth::tryParseCredentials(const QString& html, int& outApiId, QString& outApiHash) const {
    // Support both classic my.telegram.org layout and refreshed 2026 DOM
    QRegularExpression idPatterns[] = {
        QRegularExpression(R"re(app_api_id[\s\S]{0,180}?(\d{5,12}))re"),
        QRegularExpression(R"re(api_id[\s\S]{0,120}?<strong>\s*(\d{5,12})\s*</strong>)re"),
        QRegularExpression(R"re(api_id[\s\S]{0,120}?value=["'](\d{5,12})["'])re"),
    };
    QRegularExpression hashPatterns[] = {
        QRegularExpression(R"re(app_api_hash[\s\S]{0,200}?([0-9a-fA-F]{32}))re"),
        QRegularExpression(R"re(api_hash[\s\S]{0,160}?([0-9a-fA-F]{32}))re"),
    };

    outApiId = 0;
    outApiHash.clear();
    for (const auto& rx : idPatterns) {
        auto m = rx.match(html);
        if (m.hasMatch()) {
            outApiId = m.captured(1).toInt();
            if (outApiId > 0) break;
        }
    }
    for (const auto& rx : hashPatterns) {
        auto m = rx.match(html);
        if (m.hasMatch()) {
            outApiHash = m.captured(1).toLower();
            if (outApiHash.size() == 32) break;
        }
    }
    return outApiId > 0 && outApiHash.size() == 32;
}

QString MyTelegramAuth::parseCreateHash(const QString& html) const {
    QRegularExpression rx1(R"re(<input[^>]*name=["']hash["'][^>]*value=["']([a-zA-Z0-9_-]{8,})["'])re");
    auto m1 = rx1.match(html);
    if (m1.hasMatch()) return m1.captured(1);

    QRegularExpression rx2(R"re(<input[^>]*value=["']([a-zA-Z0-9_-]{8,})["'][^>]*name=["']hash["'])re");
    auto m2 = rx2.match(html);
    if (m2.hasMatch()) return m2.captured(1);
    return {};
}
