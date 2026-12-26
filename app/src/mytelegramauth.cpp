#include "mytelegramauth.h"

#include <QDebug>
#include <QDesktopServices>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QUrl>
#include <QUrlQuery>

MyTelegramAuth::MyTelegramAuth(QObject* parent)
    : QObject(parent)
    , m_cookies(new QNetworkCookieJar(this))
{
    m_nam.setCookieJar(m_cookies);
    m_watchdog.setSingleShot(true);
    connect(&m_watchdog, &QTimer::timeout, this, [this]() {
        if (m_activeReply) {
            qWarning() << "[web-auth] watchdog timeout:" << m_timeoutMsg;
            QNetworkReply* r = m_activeReply;
            m_activeReply = nullptr;
            r->disconnect(this);
            r->abort();
            r->deleteLater();
        }
        if (busy()) {
            setError(m_timeoutMsg.isEmpty()
                ? QStringLiteral("Истекло время ожидания ответа my.telegram.org. Проверь сеть или введи API ID вручную")
                : m_timeoutMsg, true);
        }
    });
}

QString MyTelegramAuth::normalizePhone(const QString& raw) {
    QString out;
    for (QChar ch : raw) {
        if (ch.isDigit() || (ch == '+' && out.isEmpty())) out.append(ch);
    }
    if (!out.isEmpty() && !out.startsWith('+')) out.prepend('+');
    return out;
}

void MyTelegramAuth::prepareRequest(QNetworkRequest& req, const QString& referer, bool isAjax) const {
    // Force HTTP/1.1 to prevent HTTP/2 keep-alive stalls behind TUN/VPN proxies
    req.setAttribute(QNetworkRequest::Http2AllowedAttribute, false);
    req.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    req.setRawHeader("Origin", "https://my.telegram.org");
    req.setRawHeader("Referer", referer.toUtf8());
    req.setRawHeader("User-Agent", "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36");
    req.setRawHeader("Connection", "close");
    if (isAjax) {
        req.setHeader(QNetworkRequest::ContentTypeHeader, "application/x-www-form-urlencoded; charset=UTF-8");
        req.setRawHeader("X-Requested-With", "XMLHttpRequest");
        req.setRawHeader("Accept", "application/json, text/plain, */*");
    } else {
        req.setRawHeader("Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8");
    }
    req.setTransferTimeout(10000);
}

void MyTelegramAuth::trackReply(QNetworkReply* reply, int timeoutMs, const QString& timeoutMsg) {
    clearActiveReply();
    m_activeReply = reply;
    m_timeoutMsg = timeoutMsg;
    m_watchdog.start(timeoutMs);
}

void MyTelegramAuth::clearActiveReply() {
    m_watchdog.stop();
    if (m_activeReply) {
        QNetworkReply* r = m_activeReply;
        m_activeReply = nullptr;
        r->disconnect(this);
        r->abort();
        r->deleteLater();
    }
}

void MyTelegramAuth::cancel() {
    qInfo() << "[web-auth] cancelled by user at step" << m_step;
    clearActiveReply();
    if (m_randomHash.isEmpty()) {
        m_step = "idle";
        m_statusText = QStringLiteral("Запрос отменён");
    } else {
        m_step = "code_sent";
        m_statusText = QStringLiteral("Запрос отменён. Можешь повторить ввод кода");
    }
    emit changed();
}

void MyTelegramAuth::reset() {
    clearActiveReply();
    m_step = "idle";
    m_statusText.clear();
    m_randomHash.clear();
    m_showPortalLink = false;
    m_createAttempted = false;
    delete m_cookies;
    m_cookies = new QNetworkCookieJar(this);
    m_nam.setCookieJar(m_cookies);
    emit changed();
}

void MyTelegramAuth::openTelegramWeb() {
    QDesktopServices::openUrl(QUrl(QStringLiteral("https://web.telegram.org/k/")));
}

void MyTelegramAuth::openMyTelegramPortal() {
    QDesktopServices::openUrl(QUrl(QStringLiteral("https://my.telegram.org/apps")));
}

QString MyTelegramAuth::extractServerError(const QByteArray& body) {
    QByteArray trimmed = body.trimmed();
    if (trimmed.isEmpty()) return {};
    auto doc = QJsonDocument::fromJson(trimmed);
    if (doc.isObject()) {
        QString txt = doc.object()["text"].toString().trimmed();
        if (!txt.isEmpty()) return txt;
        QString err = doc.object()["error"].toString().trimmed();
        if (!err.isEmpty()) return err;
    }
    if (trimmed.size() < 200 && !trimmed.startsWith('<')) {
        return QString::fromUtf8(trimmed);
    }
    return {};
}

void MyTelegramAuth::setError(const QString& msg, bool portalLink) {
    m_watchdog.stop();
    m_activeReply = nullptr;
    m_step = "error";
    m_statusText = msg;
    m_showPortalLink = portalLink;
    qWarning() << "[web-auth] error:" << msg;
    emit changed();
    emit failed(msg);
}

void MyTelegramAuth::sendConfirmationCode(const QString& rawPhone) {
    QString cleaned = normalizePhone(rawPhone);
    if (cleaned.size() < 7) {
        setError(QStringLiteral("Введи номер в международном формате, например +79991234567"), false);
        return;
    }
    m_phone = cleaned;
    m_randomHash.clear();
    m_showPortalLink = false;
    m_createAttempted = false;
    m_step = "sending";
    m_statusText = QStringLiteral("Отправляем запрос на my.telegram.org");
    emit changed();

    qInfo() << "[web-auth] POST /auth/send_password";
    QNetworkRequest req(QUrl(QStringLiteral("https://my.telegram.org/auth/send_password")));
    prepareRequest(req, QStringLiteral("https://my.telegram.org/auth"), true);

    QUrlQuery q;
    q.addQueryItem("phone", m_phone);
    auto* reply = m_nam.post(req, q.toString(QUrl::FullyEncoded).toUtf8());
    trackReply(reply, 12000, QStringLiteral("my.telegram.org не ответил за 12 сек. Проверь VPN/сеть или введи API ID вручную"));

    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        m_watchdog.stop();
        if (m_activeReply == reply) m_activeReply = nullptr;
        int httpCode = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        QByteArray body = reply->readAll();
        auto err = reply->error();
        QString errStr = reply->errorString();
        reply->deleteLater();

        qInfo() << "[web-auth] send_password HTTP" << httpCode << "len=" << body.size();

        auto doc = QJsonDocument::fromJson(body);
        if (httpCode >= 200 && httpCode < 300 && doc.isObject() && doc.object().contains("random_hash")) {
            m_randomHash = doc.object()["random_hash"].toString();
            m_step = "code_sent";
            m_statusText = QStringLiteral("Код отправлен в чат Telegram. Открой приложение или TG Web и введи его ниже");
            emit changed();
            return;
        }

        QString serverMsg = extractServerError(body);
        if (serverMsg.contains("too many", Qt::CaseInsensitive) || serverMsg.contains("limit", Qt::CaseInsensitive)) {
            setError(QStringLiteral("Лимит запросов на my.telegram.org. Подожди немного или введи API ID вручную"), true);
        } else if (serverMsg.contains("Invalid phone", Qt::CaseInsensitive)) {
            setError(QStringLiteral("Неверный номер телефона. Проверь код страны (+7...)"), false);
        } else if (!serverMsg.isEmpty()) {
            setError(QStringLiteral("Ответ my.telegram.org: ") + serverMsg, true);
        } else if (err != QNetworkReply::NoError) {
            setError(QStringLiteral("Нет связи с my.telegram.org: ") + errStr, true);
        } else {
            setError(QStringLiteral("Неожиданный ответ my.telegram.org (HTTP ") + QString::number(httpCode) + ")", true);
        }
    });
}

void MyTelegramAuth::verifyConfirmationCode(const QString& rawCode) {
    QString code = rawCode.trimmed();
    if (code.isEmpty() || m_randomHash.isEmpty()) {
        setError(QStringLiteral("Введи код подтверждения из чата Telegram"), false);
        return;
    }
    m_showPortalLink = false;
    m_step = "verifying";
    m_statusText = QStringLiteral("Проверяем код подтверждения");
    emit changed();

    qInfo() << "[web-auth] POST /auth/login";
    QNetworkRequest req(QUrl(QStringLiteral("https://my.telegram.org/auth/login")));
    prepareRequest(req, QStringLiteral("https://my.telegram.org/auth"), true);

    QUrlQuery q;
    q.addQueryItem("phone", m_phone);
    q.addQueryItem("random_hash", m_randomHash);
    q.addQueryItem("password", code);
    auto* reply = m_nam.post(req, q.toString(QUrl::FullyEncoded).toUtf8());
    trackReply(reply, 12000, QStringLiteral("Проверка кода зависла. Попробуй снова или введи API ID вручную"));

    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        m_watchdog.stop();
        if (m_activeReply == reply) m_activeReply = nullptr;
        int httpCode = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        QByteArray body = reply->readAll();
        auto err = reply->error();
        QString errStr = reply->errorString();
        reply->deleteLater();

        QString txt = QString::fromUtf8(body).trimmed();
        qInfo() << "[web-auth] login HTTP" << httpCode << "len=" << body.size();

        QString serverMsg = extractServerError(body);
        if (httpCode >= 400) {
            m_step = "code_sent";
            m_statusText = !serverMsg.isEmpty()
                ? (QStringLiteral("Не подошёл код: ") + serverMsg)
                : (QStringLiteral("Ошибка проверки кода (HTTP ") + QString::number(httpCode) + ")");
            emit changed();
            return;
        }
        if (err != QNetworkReply::NoError && txt.isEmpty()) {
            setError(QStringLiteral("Ошибка сети: ") + errStr, true);
            return;
        }
        if (txt.contains("Invalid", Qt::CaseInsensitive) || txt.contains("incorrect", Qt::CaseInsensitive)) {
            m_step = "code_sent";
            m_statusText = QStringLiteral("Неверный код подтверждения. Скопируй его целиком из сообщения Telegram");
            emit changed();
            return;
        }
        fetchAppsPage();
    });
}

void MyTelegramAuth::fetchAppsPage() {
    m_statusText = QStringLiteral("Читаем API ключи с my.telegram.org/apps");
    emit changed();

    qInfo() << "[web-auth] GET /apps";
    QNetworkRequest req(QUrl(QStringLiteral("https://my.telegram.org/apps")));
    prepareRequest(req, QStringLiteral("https://my.telegram.org/"), false);

    auto* reply = m_nam.get(req);
    trackReply(reply, 12000, QStringLiteral("Не удалось дождаться страницы my.telegram.org/apps"));

    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        m_watchdog.stop();
        if (m_activeReply == reply) m_activeReply = nullptr;
        int httpCode = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        QUrl finalUrl = reply->url();
        QByteArray body = reply->readAll();
        auto err = reply->error();
        QString errStr = reply->errorString();
        reply->deleteLater();

        qInfo() << "[web-auth] GET /apps HTTP" << httpCode << "finalUrl=" << finalUrl.toString() << "len=" << body.size();

        if (err != QNetworkReply::NoError && body.isEmpty()) {
            setError(QStringLiteral("Ошибка загрузки my.telegram.org/apps: ") + errStr, true);
            return;
        }
        if (finalUrl.path().startsWith("/auth")) {
            m_step = "code_sent";
            m_statusText = QStringLiteral("Сессия не подтвердилась — проверь код и попробуй ещё раз");
            emit changed();
            return;
        }

        QString html = QString::fromUtf8(body);
        int apiId = 0;
        QString apiHash;
        if (tryParseCredentials(html, apiId, apiHash)) {
            m_step = "done";
            m_statusText = QStringLiteral("API ключи получены. Подключаем Telegram");
            qInfo() << "[web-auth] credentials obtained, api_id=" << apiId;
            emit changed();
            emit credentialsObtained(apiId, apiHash, m_phone);
            return;
        }

        QString createHash = parseCreateHash(html);
        if (!createHash.isEmpty() && !m_createAttempted) {
            createAppWithHash(createHash);
            return;
        }

        qWarning() << "[web-auth] apps parse failed: has_create_form=" << html.contains("app_create_form")
                   << "has_data_copy=" << html.contains("data-copy")
                   << "create_attempted=" << m_createAttempted
                   << "html_len=" << html.size();
        setError(QStringLiteral("Не удалось прочитать api_id и api_hash автоматически. Открой my.telegram.org/apps и вставь их во вкладке API ID"), true);
    });
}

void MyTelegramAuth::createAppWithHash(const QString& hash) {
    m_createAttempted = true;
    m_step = "creating_app";
    m_statusText = QStringLiteral("Создаём приложение RevolverTG на my.telegram.org");
    emit changed();

    qInfo() << "[web-auth] POST /apps/create";
    QNetworkRequest req(QUrl(QStringLiteral("https://my.telegram.org/apps/create")));
    prepareRequest(req, QStringLiteral("https://my.telegram.org/apps"), true);

    QUrlQuery q;
    q.addQueryItem("hash", hash);
    q.addQueryItem("app_title", "RevolverTG");
    q.addQueryItem("app_shortname", "revolvertg");
    q.addQueryItem("app_url", "https://github.com/ivansedlyar0-star/TG_newMODE");
    q.addQueryItem("app_platform", "desktop");
    q.addQueryItem("app_desc", "Custom desktop Telegram client");

    auto* reply = m_nam.post(req, q.toString(QUrl::FullyEncoded).toUtf8());
    trackReply(reply, 12000, QStringLiteral("Создание приложения на my.telegram.org зависло"));

    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        m_watchdog.stop();
        if (m_activeReply == reply) m_activeReply = nullptr;
        int httpCode = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        QByteArray body = reply->readAll();
        reply->deleteLater();

        qInfo() << "[web-auth] /apps/create HTTP" << httpCode << "len=" << body.size();
        QString serverMsg = extractServerError(body);
        if (httpCode >= 400 || serverMsg.compare("ERROR", Qt::CaseInsensitive) == 0) {
            setError(
                !serverMsg.isEmpty() && serverMsg.compare("ERROR", Qt::CaseInsensitive) != 0
                    ? (QStringLiteral("my.telegram.org: ") + serverMsg)
                    : QStringLiteral("my.telegram.org отклонил автосоздание. Открой портал, создай приложение вручную и вставь API ID и Hash"),
                true
            );
            return;
        }
        fetchAppsPage();
    });
}

bool MyTelegramAuth::tryParseCredentials(const QString& html, int& outApiId, QString& outApiHash) {
    outApiId = 0;
    outApiHash.clear();

    // 1. Primary 2026 my.telegram.org/apps format: data-copy="..." attributes (spoiler-masked api_hash!)
    QRegularExpression dataCopyRx(R"re(data-copy=["']([^"']+)["'])re");
    QRegularExpression digitsOnly(R"re(^\d{5,12}$)re");
    QRegularExpression hex32Only(R"re(^[0-9a-fA-F]{32}$)re");
    auto it = dataCopyRx.globalMatch(html);
    while (it.hasNext()) {
        QString val = it.next().captured(1).trimmed();
        if (outApiId == 0 && digitsOnly.match(val).hasMatch()) {
            outApiId = val.toInt();
        } else if (outApiHash.isEmpty() && hex32Only.match(val).hasMatch()) {
            outApiHash = val.toLower();
        }
    }
    if (outApiId > 0 && outApiHash.size() == 32) return true;

    // 2. Fallback: classic my.telegram.org DOM patterns (with generous span for inline SVG/markup)
    QRegularExpression idPatterns[] = {
        QRegularExpression(R"re(app_api_id[\s\S]{0,600}?(\d{5,12}))re"),
        QRegularExpression(R"re(api_id[\s\S]{0,400}?<strong>\s*(\d{5,12})\s*</strong>)re"),
        QRegularExpression(R"re(api_id[\s\S]{0,400}?value=["'](\d{5,12})["'])re"),
        QRegularExpression(R"re(api_id["']?\s*[:=]\s*["']?(\d{5,12}))re"),
    };
    QRegularExpression hashPatterns[] = {
        QRegularExpression(R"re(app_api_hash[\s\S]{0,600}?([0-9a-fA-F]{32}))re"),
        QRegularExpression(R"re(api_hash[\s\S]{0,400}?([0-9a-fA-F]{32}))re"),
    };

    if (outApiId == 0) {
        for (const auto& rx : idPatterns) {
            auto m = rx.match(html);
            if (m.hasMatch()) {
                outApiId = m.captured(1).toInt();
                if (outApiId > 0) break;
            }
        }
    }
    if (outApiHash.isEmpty()) {
        for (const auto& rx : hashPatterns) {
            auto m = rx.match(html);
            if (m.hasMatch()) {
                outApiHash = m.captured(1).toLower();
                if (outApiHash.size() == 32) break;
            }
        }
    }
    return outApiId > 0 && outApiHash.size() == 32;
}

QString MyTelegramAuth::parseCreateHash(const QString& html) {
    // STRICTLY scope to #app_create_form or action="/apps/create" so we NEVER match /apps/save!
    QRegularExpression formRx(R"re(<form[^>]*(?:id=["']app_create_form["']|action=["'][^"']*\/apps\/create[^"']*["'])[^>]*>([\s\S]*?)<\/form>)re");
    auto fm = formRx.match(html);
    if (!fm.hasMatch()) return {};
    QString formBody = fm.captured(1);

    QRegularExpression rx1(R"re(<input[^>]*name=["']hash["'][^>]*value=["']([a-zA-Z0-9_-]{8,})["'])re");
    auto m1 = rx1.match(formBody);
    if (m1.hasMatch()) return m1.captured(1);

    QRegularExpression rx2(R"re(<input[^>]*value=["']([a-zA-Z0-9_-]{8,})["'][^>]*name=["']hash["'])re");
    auto m2 = rx2.match(formBody);
    if (m2.hasMatch()) return m2.captured(1);
    return {};
}
