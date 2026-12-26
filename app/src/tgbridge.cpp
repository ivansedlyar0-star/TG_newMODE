#include "tgbridge.h"
#include "tgcore.h"

#include <QClipboard>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMetaObject>
#include <QTimer>
#include <QUrl>

static void coreEventTrampoline(const char* json_event, void* user_data) {
    if (!json_event || !user_data) return;
    QByteArray copy(json_event);
    auto* self = static_cast<TgBridge*>(user_data);
    QMetaObject::invokeMethod(self, [self, copy]() {
        self->onRawCoreEvent(copy);
    }, Qt::QueuedConnection);
}

TgBridge::TgBridge(const QString& dataDir, ChatModel* chats, MessageModel* messages, QObject* parent)
    : QObject(parent)
    , m_dataDir(dataDir)
    , m_credsPath(QDir(dataDir).filePath("credentials.json"))
    , m_chats(chats)
    , m_messages(messages)
{
    QDir().mkpath(dataDir);
    loadCredentials();
    m_handle = tgcore_create(dataDir.toUtf8().constData(), &coreEventTrampoline, this);

    if (m_apiId > 0 && !m_apiHash.isEmpty()) {
        m_authState = "connecting";
        m_authMessage = QStringLiteral("Подключение к Telegram MTProto...");
    } else {
        m_authState = "need_api";
        m_authMessage = QStringLiteral("Укажите API ID и API Hash с my.telegram.org для входа в Telegram");
    }
}

TgBridge::~TgBridge() {
    if (m_handle) {
        tgcore_destroy(m_handle);
        m_handle = nullptr;
    }
}

void TgBridge::loadCredentials() {
    QByteArray envId = qgetenv("TG_API_ID");
    QByteArray envHash = qgetenv("TG_API_HASH");
    if (!envId.isEmpty() && !envHash.isEmpty()) {
        m_apiId = envId.toInt();
        m_apiHash = QString::fromUtf8(envHash).trimmed();
        return;
    }
    QFile f(m_credsPath);
    if (!f.exists() || !f.open(QIODevice::ReadOnly)) return;
    auto obj = QJsonDocument::fromJson(f.readAll()).object();
    m_apiId = obj["api_id"].toInt();
    m_apiHash = obj["api_hash"].toString().trimmed();
}

void TgBridge::saveApiCredentials(int apiId, const QString& apiHash) {
    QString trimmedHash = apiHash.trimmed();
    if (apiId <= 0 || trimmedHash.size() < 16) {
        m_authState = "need_api";
        m_authMessage = QStringLiteral("Укажи корректные API ID и API Hash");
        emit authChanged();
        return;
    }
    m_apiId = apiId;
    m_apiHash = trimmedHash;
    QJsonObject obj{{"api_id", m_apiId}, {"api_hash", m_apiHash}};
    QFile f(m_credsPath);
    if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        f.write(QJsonDocument(obj).toJson());
    }
    emit credentialsChanged();
    connectTelegram();
}

void TgBridge::saveApiCredentialsAndPhone(int apiId, const QString& apiHash, const QString& phone) {
    m_pendingAutoPhone = phone.trimmed();
    saveApiCredentials(apiId, apiHash);
}

void TgBridge::sendJsonCommand(const QJsonObject& obj) {
    if (!m_handle) return;
    QByteArray payload = QJsonDocument(obj).toJson(QJsonDocument::Compact);
    tgcore_send_command(m_handle, payload.constData());
}

void TgBridge::connectTelegram() {
    if (m_apiId <= 0 || m_apiHash.isEmpty()) {
        m_authState = "need_api";
        m_authMessage = QStringLiteral("Укажи api_id и api_hash с my.telegram.org");
        emit authChanged();
        return;
    }
    m_previewMode = false;
    m_authState = "connecting";
    m_authMessage = QStringLiteral("Подключаемся к серверам Telegram");
    emit modeChanged();
    emit authChanged();
    sendJsonCommand({{"cmd", "init"}, {"api_id", m_apiId}, {"api_hash", m_apiHash}});
}

void TgBridge::submitPhone(const QString& phone) {
    sendJsonCommand({{"cmd", "auth_phone"}, {"phone", phone.trimmed()}});
}

void TgBridge::submitCode(const QString& code) {
    sendJsonCommand({{"cmd", "auth_code"}, {"code", code.trimmed()}});
}

void TgBridge::submitPassword(const QString& password) {
    sendJsonCommand({{"cmd", "auth_password"}, {"password", password}});
}

void TgBridge::startQrLogin() {
    sendJsonCommand({{"cmd", "auth_qr_start"}});
}

void TgBridge::cancelQrLogin() {
    sendJsonCommand({{"cmd", "auth_qr_cancel"}});
}

void TgBridge::logout() {
    m_previewMode = false;
    emit modeChanged();
    sendJsonCommand({{"cmd", "logout"}});
}

void TgBridge::enterPreviewMode() {
    m_previewMode = true;
    m_authState = "ready";
    m_authMessage = QStringLiteral("Демо-превью студии тем (без подключения к аккаунту)");
    seedPreviewData();
    emit modeChanged();
    emit authChanged();
    emit meChanged();
    emit dialogsReadyForSync(m_chats->allUserIds());
}

void TgBridge::exitPreviewMode() {
    m_previewMode = false;
    m_chats->setChats({});
    m_messages->setActiveChat(0);
    m_activeChatId = 0;
    m_authState = (m_apiId > 0 && !m_apiHash.isEmpty()) ? "need_phone" : "need_api";
    emit modeChanged();
    emit authChanged();
    emit activeChatChanged();
}

void TgBridge::openChat(qint64 chatId) {
    if (chatId == 0) return;
    m_activeChatId = chatId;
    m_messages->setActiveChat(chatId);
    m_chats->clearUnread(chatId);
    emit activeChatChanged();

    if (m_previewMode) {
        auto msgs = m_previewMessages.value(chatId);
        QString pinned = (chatId == 1001) ? QStringLiteral("+Маяковский") : QStringLiteral("https://github.com/ivansedlyar0-star/TG_newMODE");
        m_messages->setMessages(chatId, msgs, pinned, 1, false);
    } else {
        sendJsonCommand({{"cmd", "load_history"}, {"chat_id", chatId}, {"limit", 60}, {"offset_id", 0}});
        sendJsonCommand({{"cmd", "mark_read"}, {"chat_id", chatId}, {"max_id", 0}});
    }
}

void TgBridge::sendMessage(const QString& text, int replyToId) {
    QString trimmed = text.trimmed();
    if (trimmed.isEmpty() || m_activeChatId == 0) return;

    if (m_previewMode) {
        MessageItem m;
        m.id = ++m_nextPreviewMsgId;
        m.chatId = m_activeChatId;
        m.senderId = 7770001;
        m.senderName = m_me["display_name"].toString();
        m.text = trimmed;
        m.date = QDateTime::currentSecsSinceEpoch();
        m.outgoing = true;
        m.read = true;
        m.replyToId = replyToId;
        m_previewMessages[m_activeChatId].append(m);
        m_messages->appendMessage(m);
        m_chats->updateLastMessage(m_activeChatId, trimmed, m.date, m.id, true, false);
        return;
    }

    sendJsonCommand({{"cmd", "send_message"}, {"chat_id", m_activeChatId}, {"text", trimmed}, {"reply_to", replyToId}});
}

void TgBridge::deleteMessage(int msgId) {
    if (m_activeChatId == 0) return;
    if (m_previewMode) {
        m_messages->deleteMessages(m_activeChatId, {msgId});
        return;
    }
    QJsonArray arr;
    arr.append(msgId);
    sendJsonCommand({{"cmd", "delete_messages"}, {"chat_id", m_activeChatId}, {"msg_ids", arr}});
}

void TgBridge::editMessage(int msgId, const QString& newText) {
    if (m_activeChatId == 0 || newText.trimmed().isEmpty()) return;
    if (m_previewMode) {
        MessageItem m;
        m.id = msgId;
        m.chatId = m_activeChatId;
        m.text = newText.trimmed();
        m_messages->editMessage(m);
        return;
    }
    sendJsonCommand({{"cmd", "edit_message"}, {"chat_id", m_activeChatId}, {"msg_id", msgId}, {"text", newText.trimmed()}});
}

void TgBridge::openUserProfile(qint64 userId) {
    if (userId == 0) return;
    if (userId == m_me["id"].toLongLong()) {
        m_viewedProfile = m_me;
        emit viewedProfileChanged();
        return;
    }
    QVariantMap chat = m_chats->getById(userId);
    m_viewedProfile = {
        {"id", userId},
        {"display_name", chat["title"].toString()},
        {"username", chat["username"].toString()},
        {"bio", ""},
        {"status", QStringLiteral("в сети")},
        {"verified", chat["verified"].toBool()},
        {"is_self", false},
        {"avatar_path", chat["avatarPath"].toString()},
        {"avatar_color", chat["avatarColor"].toString()},
        {"initials", chat["initials"].toString()},
    };
    emit viewedProfileChanged();

    if (!m_previewMode && userId > 0) {
        sendJsonCommand({{"cmd", "get_user_profile"}, {"user_id", userId}});
    }
}

void TgBridge::requestAvatar(qint64 peerId) {
    if (!m_previewMode && peerId != 0) {
        sendJsonCommand({{"cmd", "download_avatar"}, {"peer_id", peerId}});
    }
}

void TgBridge::requestMedia(qint64 chatId, int msgId) {
    if (!m_previewMode && chatId != 0 && msgId > 0) {
        sendJsonCommand({{"cmd", "download_media"}, {"chat_id", chatId}, {"msg_id", msgId}});
    }
}

void TgBridge::searchRemote(const QString& query) {
    if (!m_previewMode && query.trimmed().size() >= 3) {
        sendJsonCommand({{"cmd", "search_chats"}, {"query", query.trimmed()}});
    }
}

void TgBridge::updateBio(const QString& bio) {
    m_me["bio"] = bio;
    emit meChanged();
    if (!m_previewMode) {
        sendJsonCommand({{"cmd", "update_bio"}, {"bio", bio}});
    }
}

void TgBridge::copyText(const QString& text) {
    if (auto* cb = QGuiApplication::clipboard()) {
        cb->setText(text);
        showToast(QStringLiteral("Скопировано"));
    }
}

void TgBridge::sendAttachment(const QString& filePathOrUrl) {
    if (m_activeChatId == 0) return;
    QUrl u(filePathOrUrl);
    QString path = u.isLocalFile() ? u.toLocalFile() : filePathOrUrl;
    QFileInfo fi(path);
    if (!fi.exists()) {
        showToast(QStringLiteral("Файл не найден"));
        return;
    }
    QString lower = fi.fileName().toLower();
    QString mtype = (lower.endsWith(".png") || lower.endsWith(".jpg") || lower.endsWith(".jpeg") || lower.endsWith(".webp") || lower.endsWith(".gif"))
        ? "photo"
        : ((lower.endsWith(".mp4") || lower.endsWith(".webm")) ? "video" : "document");

    if (m_previewMode) {
        MessageItem m;
        m.id = ++m_nextPreviewMsgId;
        m.chatId = m_activeChatId;
        m.senderId = 7770001;
        m.senderName = m_me["display_name"].toString();
        m.text = (mtype == "photo") ? "" : fi.fileName();
        m.date = QDateTime::currentSecsSinceEpoch();
        m.outgoing = true;
        m.read = true;
        m.mediaType = mtype;
        m.mediaPath = path;
        m_previewMessages[m_activeChatId].append(m);
        m_messages->appendMessage(m);
        m_chats->updateLastMessage(m_activeChatId, (mtype == "photo") ? QStringLiteral("Фотография") : fi.fileName(), m.date, m.id, true, false);
        showToast(QStringLiteral("Вложение добавлено"));
    } else {
        showToast(QStringLiteral("Файл выбран: ") + fi.fileName());
    }
}

void TgBridge::pinMessage(int msgId, const QString& previewText) {
    if (m_activeChatId == 0) return;
    m_messages->setPinned(msgId, previewText);
    showToast(QStringLiteral("Сообщение закреплено"));
}

QVariantMap TgBridge::lastOutgoingInfo() const {
    if (!m_messages) return {};
    for (int i = m_messages->rowCount() - 1; i >= 0; --i) {
        QModelIndex idx = m_messages->index(i);
        if (m_messages->data(idx, MessageModel::OutgoingRole).toBool()) {
            return {
                {"id", m_messages->data(idx, MessageModel::IdRole).toInt()},
                {"text", m_messages->data(idx, MessageModel::TextRole).toString()},
            };
        }
    }
    return {};
}

QString TgBridge::devicePubkey() const {
    if (!m_handle) return "";
    char* s = tgcore_get_pubkey(m_handle);
    if (!s) return "";
    QString out = QString::fromUtf8(s);
    tgcore_free_string(s);
    return out;
}

QString TgBridge::signPayload(const QString& payloadUtf8) const {
    if (!m_handle) return "";
    char* s = tgcore_sign_payload(m_handle, payloadUtf8.toUtf8().constData());
    if (!s) return "";
    QString out = QString::fromUtf8(s);
    tgcore_free_string(s);
    return out;
}

void TgBridge::showToast(const QString& text) {
    m_toast = text;
    emit toastChanged();
    QTimer::singleShot(3200, this, [this, text]() {
        if (m_toast == text) {
            m_toast.clear();
            emit toastChanged();
        }
    });
}

void TgBridge::onRawCoreEvent(const QByteArray& json) {
    auto doc = QJsonDocument::fromJson(json);
    if (!doc.isObject()) return;
    QJsonObject o = doc.object();
    QString ev = o["event"].toString();

    if (ev == "auth_state") {
        m_authState = o["state"].toString();
        m_authMessage = o["message"].toString();
        m_authHint = o["hint"].toString();
        m_qrUrl = o["qr_url"].toString();
        if (o["me"].isObject()) {
            m_me = o["me"].toObject().toVariantMap();
            emit meChanged();
        }
        emit authChanged();
        if (m_authState == "need_phone" && !m_pendingAutoPhone.isEmpty()) {
            QString ph = m_pendingAutoPhone;
            m_pendingAutoPhone.clear();
            submitPhone(ph);
        } else if (m_authState == "ready") {
            m_pendingAutoPhone.clear();
            sendJsonCommand({{"cmd", "load_dialogs"}, {"limit", 250}});
            sendJsonCommand({{"cmd", "load_folders"}});
        }
    } else if (ev == "dialogs_loaded") {
        QJsonArray arr = o["dialogs"].toArray();
        QVector<ChatItem> items;
        items.reserve(arr.size());
        for (const auto& v : arr) {
            QJsonObject d = v.toObject();
            ChatItem c;
            c.id = d["id"].toInteger();
            c.bareId = d["bare_id"].toInteger();
            c.title = d["title"].toString();
            c.username = d["username"].toString();
            c.kind = d["kind"].toString();
            c.lastMessage = d["last_message"].toString();
            c.lastDate = d["last_date"].toInteger();
            c.lastMsgId = d["last_msg_id"].toInt();
            c.unreadCount = d["unread_count"].toInt();
            c.outboxReadMaxId = d["outbox_read_max_id"].toInt();
            c.lastOutgoing = d["last_outgoing"].toBool();
            c.pinned = d["pinned"].toBool();
            c.muted = d["muted"].toBool();
            c.verified = d["verified"].toBool();
            c.avatarPath = d["avatar_path"].toString();
            items.push_back(std::move(c));
        }
        m_chats->setChats(std::move(items));
        emit dialogsReadyForSync(m_chats->allUserIds());
    } else if (ev == "folders_loaded") {
        QJsonArray arr = o["folders"].toArray();
        QVector<FolderItem> folders;
        for (const auto& v : arr) {
            QJsonObject f = v.toObject();
            FolderItem fi;
            fi.id = f["id"].toInt();
            fi.title = f["title"].toString();
            for (const auto& id : f["include_ids"].toArray()) fi.includeIds.insert(id.toInteger());
            for (const auto& id : f["exclude_ids"].toArray()) fi.excludeIds.insert(id.toInteger());
            fi.contacts = f["contacts"].toBool();
            fi.nonContacts = f["non_contacts"].toBool();
            fi.groups = f["groups"].toBool();
            fi.broadcasts = f["broadcasts"].toBool();
            fi.bots = f["bots"].toBool();
            folders.push_back(std::move(fi));
        }
        m_chats->setFolders(std::move(folders));
    } else if (ev == "history_loaded") {
        qint64 cid = o["chat_id"].toInteger();
        QVector<MessageItem> msgs;
        for (const auto& v : o["messages"].toArray()) {
            QJsonObject m = v.toObject();
            MessageItem mi;
            mi.id = m["id"].toInt();
            mi.chatId = cid;
            mi.senderId = m["sender_id"].toInteger();
            mi.senderName = m["sender_name"].toString();
            mi.text = m["text"].toString();
            mi.date = m["date"].toInteger();
            mi.outgoing = m["outgoing"].toBool();
            mi.replyToId = m["reply_to_id"].toInt();
            mi.replyToSender = m["reply_to_sender"].toString();
            mi.replyToPreview = m["reply_to_preview"].toString();
            mi.mediaType = m["media_type"].toString();
            mi.mediaPath = m["media_path"].toString();
            mi.pinned = m["pinned"].toBool();
            mi.edited = m["edited"].toBool();
            mi.views = m["views"].toInt();
            msgs.push_back(std::move(mi));
        }
        m_messages->setMessages(cid, std::move(msgs), o["pinned_text"].toString(), o["pinned_id"].toInt(), o["append_older"].toBool());
    } else if (ev == "new_message" || ev == "message_sent") {
        QJsonObject m = o["message"].toObject();
        MessageItem mi;
        mi.id = m["id"].toInt();
        mi.chatId = m["chat_id"].toInteger();
        mi.senderId = m["sender_id"].toInteger();
        mi.senderName = m["sender_name"].toString();
        mi.text = m["text"].toString();
        mi.date = m["date"].toInteger();
        mi.outgoing = m["outgoing"].toBool();
        mi.replyToId = m["reply_to_id"].toInt();
        mi.mediaType = m["media_type"].toString();
        mi.mediaPath = m["media_path"].toString();
        m_messages->appendMessage(mi);
        bool incUnread = (ev == "new_message" && !mi.outgoing && mi.chatId != m_activeChatId);
        m_chats->updateLastMessage(mi.chatId, mi.text.isEmpty() ? mi.mediaType : mi.text, mi.date, mi.id, mi.outgoing, incUnread);
    } else if (ev == "message_edited") {
        QJsonObject m = o["message"].toObject();
        MessageItem mi;
        mi.id = m["id"].toInt();
        mi.chatId = m["chat_id"].toInteger();
        mi.text = m["text"].toString();
        m_messages->editMessage(mi);
    } else if (ev == "messages_deleted") {
        qint64 cid = o["chat_id"].toInteger();
        QVector<int> ids;
        for (const auto& id : o["msg_ids"].toArray()) ids.push_back(id.toInt());
        m_messages->deleteMessages(cid, ids);
    } else if (ev == "avatar_ready") {
        m_chats->updateAvatar(o["peer_id"].toInteger(), o["path"].toString());
    } else if (ev == "media_ready") {
        m_messages->updateMediaPath(o["chat_id"].toInteger(), o["msg_id"].toInt(), o["path"].toString());
    } else if (ev == "user_profile_loaded") {
        m_viewedProfile = o["profile"].toObject().toVariantMap();
        emit viewedProfileChanged();
    } else if (ev == "error") {
        showToast(o["message"].toString());
    }
}

void TgBridge::seedPreviewData() {
    qint64 now = QDateTime::currentSecsSinceEpoch();
    m_me = {
        {"id", qint64(7770001)},
        {"display_name", QStringLiteral("Иван Гойда")},
        {"username", QStringLiteral("ivansedlyar")},
        {"bio", QStringLiteral("Sometimes I give myself the creeps.")},
        {"status", QStringLiteral("в сети")},
        {"verified", true},
        {"is_self", true},
        {"avatar_color", QStringLiteral("#5E81AC")},
        {"initials", QStringLiteral("ИГ")},
    };

    auto makeChat = [](qint64 id, const QString& title, const QString& user, const QString& kind,
                       const QString& lastMsg, qint64 date, int lastId, int unread, int readMax,
                       bool lastOut, bool pinned, bool muted, bool verified, bool isMod,
                       const QString& statusEmoji, const QString& framePreset, const QString& color) {
        ChatItem c;
        c.id = id;
        c.bareId = id;
        c.title = title;
        c.username = user;
        c.kind = kind;
        c.lastMessage = lastMsg;
        c.lastDate = date;
        c.lastMsgId = lastId;
        c.unreadCount = unread;
        c.outboxReadMaxId = readMax;
        c.lastOutgoing = lastOut;
        c.pinned = pinned;
        c.muted = muted;
        c.verified = verified;
        c.isModUser = isMod;
        c.statusEmoji = statusEmoji;
        c.avatarFramePreset = framePreset;
        c.avatarColor = color;
        return c;
    };

    QVector<ChatItem> chats = {
        makeChat(1002, QStringLiteral("Генерал Майонез"), "gen_mayo", "user",
                 QStringLiteral("https://github.com/ivansedlyar0-star/TG_newMODE"), now - 60, 12, 0, 12, true, true, false, false, true, "📌", "corners", "#7E93C2"),
        makeChat(1001, QStringLiteral("Ваня ❤️"), "vanya_dev", "user",
                 QStringLiteral("А за счёт чего скорость то?"), now - 120, 40, 2, 38, false, true, false, false, true, "⚡", "orbit", "#B48EAD"),
        makeChat(1003, QStringLiteral("Vlada"), "vlada_k", "user",
                 QStringLiteral("Пасиба большое"), now - 300, 18, 0, 18, true, false, false, false, true, "🌸", "aurora", "#BF616A"),
        makeChat(1004, QStringLiteral("Дима"), "dima_net", "user",
                 QStringLiteral("При переносе в серую зону аккаунт выключается"), now - 900, 25, 1, 25, true, false, false, false, false, "", "none", "#5E81AC"),
        makeChat(1005, QStringLiteral("Telegram"), "telegram", "channel",
                 QStringLiteral("Код для входа в Telegram: •••••"), now - 1800, 5, 0, 0, false, false, false, true, false, "", "none", "#2AABEE"),
        makeChat(1006, QStringLiteral("Interpol - ДРУЖИНА"), "interpol_chat", "group",
                 QStringLiteral("Крокодил с Рисунками: 🎉🔥"), now - 2400, 99, 1, 0, false, false, true, false, false, "", "none", "#4C566A"),
        makeChat(1007, QStringLiteral("Поступашки - Олимпиады"), "postupashki", "channel",
                 QStringLiteral("Камрады, появились баллы!"), now - 3600, 77, 0, 0, false, false, false, true, false, "", "none", "#88C0D0"),
        makeChat(1008, QStringLiteral("БВИ по мемам"), "bvi_memes", "channel",
                 QStringLiteral("Фотография"), now - 5400, 33, 0, 0, false, false, true, false, false, "", "none", "#D08770"),
        makeChat(1009, QStringLiteral("Лачуга Dev"), "lachuga_dev", "group",
                 QStringLiteral("Новый релиз Qt 6 + Rust MTProto!"), now - 7200, 14, 4, 0, false, false, false, false, true, "🦀", "cyber", "#A3BE8C"),
        makeChat(1010, QStringLiteral("Анонимные сообщения"), "anon_bot", "user",
                 QStringLiteral("У тебя новое анонимное сообщение"), now - 8900, 8, 0, 0, false, false, false, false, false, "", "none", "#00BCD4"),
    };
    m_chats->setChats(std::move(chats));

    FolderItem ww;
    ww.id = 2;
    ww.title = "WW";
    ww.includeIds = {1001, 1002, 1003, 1004, 1009};
    FolderItem channels;
    channels.id = 3;
    channels.title = QStringLiteral("Каналы");
    channels.broadcasts = true;
    m_chats->setFolders({ww, channels});

    // Conversation matching Reference 2 ("Sakura Glass" speed comparison)
    m_previewMessages[1001] = {
        {1, 1001, 1001, QStringLiteral("Ваня"), QStringLiteral("и он быстрее работает чем деф тг"), now - 400, false, true, 0, "", "", "", "", false, false, 0},
        {2, 1001, 1001, QStringLiteral("Ваня"), QStringLiteral("А у тебя дефолт тг лагает"), now - 390, false, true, 1, QStringLiteral("Ваня"), QStringLiteral("и он быстрее работает чем деф тг"), "", "", false, false, 0},
        {3, 1001, 1001, QStringLiteral("Ваня"), QStringLiteral("А за счёт чего скорость то"), now - 350, false, true, 1, QStringLiteral("Ваня"), QStringLiteral("и он быстрее работает чем деф тг"), "", "", false, false, 0},
        {4, 1001, 7770001, QStringLiteral("Иван Гойда"), QStringLiteral("да"), now - 320, true, true, 0, "", "", "", "", false, false, 0},
        {5, 1001, 7770001, QStringLiteral("Иван Гойда"), QStringLiteral("Qt 6 Scene Graph + Rust grammers MTProto, без Electron"), now - 310, true, true, 3, QStringLiteral("Ваня"), QStringLiteral("А за счёт чего скорость то"), "", "", false, false, 0},
        {6, 1001, 1001, QStringLiteral("Ваня"), QStringLiteral("Пон, не ну красава конечно"), now - 260, false, true, 5, QStringLiteral("Иван Гойда"), QStringLiteral("Qt 6 Scene Graph + Rust grammers..."), "", "", false, false, 0},
        {7, 1001, 1001, QStringLiteral("Ваня"), QStringLiteral("Добавь чтобы каждый юзер мода видел баннер и тему другого"), now - 200, false, true, 0, "", "", "", "", false, false, 0},
        {8, 1001, 7770001, QStringLiteral("Иван Гойда"), QStringLiteral("Уже работает через tg-sync-server и WebSocket"), now - 160, true, true, 7, QStringLiteral("Ваня"), QStringLiteral("Добавь чтобы каждый..."), "", "", false, false, 0},
        {9, 1001, 1001, QStringLiteral("Ваня"), QStringLiteral("И прозрачные баблы с револьвером"), now - 120, false, true, 0, "", "", "", "", false, false, 0},
        {10, 1001, 7770001, QStringLiteral("Иван Гойда"), QStringLiteral("сделано, можно открыть профиль или настройки"), now - 80, true, true, 0, "", "", "", "", false, false, 0},
    };

    m_previewMessages[1002] = {
        {20, 1002, 1002, QStringLiteral("Генерал Майонез"), QStringLiteral("Режим револьвера хорошо крутится колесом мыши"), now - 200, false, true, 0, "", "", "", "", false, false, 0},
        {21, 1002, 7770001, QStringLiteral("Иван Гойда"), QStringLiteral("https://github.com/ivansedlyar0-star/TG_newMODE"), now - 60, true, true, 0, "", "", "", "", false, false, 0},
    };
    m_previewMessages[1003] = {
        {30, 1003, 7770001, QStringLiteral("Иван Гойда"), QStringLiteral("Зацени прозрачность сообщений на 0% и новый баннер!"), now - 360, true, true, 0, "", "", "", "", false, false, 0},
        {31, 1003, 1003, QStringLiteral("Vlada"), QStringLiteral("Пасиба большое"), now - 300, false, true, 0, "", "", "", "", false, false, 0},
    };
    m_previewMessages[1004] = {
        {40, 1004, 7770001, QStringLiteral("Иван Гойда"), QStringLiteral("При переносе в серую зону аккаунт выключается"), now - 900, true, true, 0, "", "", "", "", false, false, 0},
    };

    openChat(1002);
}

void TgBridge::populatePreviewProfiles(QHash<qint64, QVariantMap>& outProfiles) const {
    outProfiles.insert(1001, {
        {"tg_user_id", qint64(1001)},
        {"username", "vanya_dev"},
        {"display_name", QStringLiteral("Ваня ❤️")},
        {"banner_url", "qrc:/presets/sakura_bg.jpg"},
        {"banner_is_animated", false},
        {"profile_bg_color", "#2B1E38"},
        {"profile_bg_gradient_end", "#1B233B"},
        {"profile_bg_opacity", 0.78},
        {"profile_bg_blur", 26.0},
        {"name_color", "#FFE0F2"},
        {"status_emoji", "⚡"},
        {"avatar_ring_color", "#FF8BC2"},
        {"avatar_ring_style", "solid"},
        {"avatar_frame_preset", "orbit"},
        {"avatar_frame_url", ""},
        {"status_image_url", ""},
        {"bio_text", QStringLiteral("Любитель прозрачного стекла и 120 FPS.")},
        {"bio_font", "Inter"},
        {"bio_color", "#F2E9FF"},
        {"track_title", "cherry waves"},
        {"track_artist", "deftones"},
        {"custom_badge_text", QStringLiteral("баланс: 14.2 gram")},
        {"custom_badge_color", "#FF9FD1"},
        {"theme_json", QVariantMap{
            {"activePresetName", "Sakura Glass"},
            {"layoutMode", "classic"},
            {"wallpaperUrl", "qrc:/presets/sakura_bg.jpg"},
            {"wallpaperKind", "image"},
            {"wallpaperDim", 0.08},
            {"chatBackdropUrl", ""},
            {"chatBackdropOpacity", 0.0},
            {"panelColor", "#241E30"},
            {"panelOpacity", 0.66},
            {"bubbleInColor", "#241F33"},
            {"bubbleInOpacity", 0.42},
            {"bubbleOutColor", "#DFCCFF"},
            {"bubbleOutOpacity", 0.48},
            {"bubbleTextOutColor", "#FFFFFF"},
            {"accentColor", "#C9A8FF"},
        }},
    });
    outProfiles.insert(1002, {
        {"tg_user_id", qint64(1002)},
        {"username", "gen_mayo"},
        {"display_name", QStringLiteral("Генерал Майонез")},
        {"banner_url", "qrc:/presets/rei_bg.jpg"},
        {"banner_is_animated", false},
        {"profile_bg_color", "#303D58"},
        {"profile_bg_gradient_end", "#1D2436"},
        {"profile_bg_opacity", 0.80},
        {"profile_bg_blur", 24.0},
        {"name_color", "#E6EEFF"},
        {"status_emoji", "📌"},
        {"avatar_ring_color", "#8EA4FF"},
        {"avatar_ring_style", "solid"},
        {"avatar_frame_preset", "corners"},
        {"avatar_frame_url", ""},
        {"status_image_url", ""},
        {"bio_text", QStringLiteral("NERV // EVA-00 custom profile synced.")},
        {"bio_font", "monospace"},
        {"bio_color", "#D2DDF7"},
        {"track_title", "Fly Me to the Moon"},
        {"track_artist", "CLAIRE"},
        {"custom_badge_text", QStringLiteral("ранг: 00-S")},
        {"custom_badge_color", "#9EB4E6"},
        {"theme_json", QVariantMap{
            {"activePresetName", "Obsidian Aurora"},
            {"layoutMode", "revolver"},
            {"wallpaperUrl", ""},
            {"wallpaperKind", "shader"},
            {"shaderStyle", "aurora"},
            {"panelColor", "#11131E"},
            {"panelOpacity", 0.60},
            {"bubbleInOpacity", 0.35},
            {"bubbleOutOpacity", 0.30},
            {"accentColor", "#8EA4FF"},
        }},
    });
    outProfiles.insert(1003, {
        {"tg_user_id", qint64(1003)},
        {"username", "vlada_k"},
        {"display_name", QStringLiteral("Vlada")},
        {"banner_url", "qrc:/presets/bliss_banner.jpg"},
        {"banner_is_animated", false},
        {"profile_bg_color", "#3A4E43"},
        {"profile_bg_gradient_end", "#232F3B"},
        {"profile_bg_opacity", 0.78},
        {"profile_bg_blur", 20.0},
        {"name_color", "#FFFFFF"},
        {"status_emoji", "🌸"},
        {"avatar_ring_color", "#A3BE8C"},
        {"avatar_ring_style", "solid"},
        {"bio_text", QStringLiteral("Пасиба большое за мод!")},
        {"bio_font", "Georgia"},
        {"bio_color", "#EFFAF2"},
        {"track_title", "sextape"},
        {"track_artist", "deftones"},
        {"custom_badge_text", QStringLiteral("баланс: 3.1 gram")},
        {"custom_badge_color", "#B8DFC6"},
    });
}

void TgBridge::loadBenchmarkDataset(int chatCount, int msgCount) {
    m_previewMode = true;
    m_authState = "ready";
    qint64 now = QDateTime::currentSecsSinceEpoch();
    QVector<ChatItem> items;
    items.reserve(chatCount);
    for (int i = 0; i < chatCount; ++i) {
        ChatItem c;
        c.id = 50000 + i;
        c.bareId = c.id;
        c.title = QString("Benchmark Chat #%1").arg(i);
        c.username = QString("user_%1").arg(i);
        c.kind = (i % 5 == 0) ? "channel" : ((i % 3 == 0) ? "group" : "user");
        c.lastMessage = QStringLiteral("Проверка оптимизации рендеринга и памяти #%1").arg(i);
        c.lastDate = now - i * 10;
        c.lastMsgId = i + 1;
        c.unreadCount = (i % 7 == 0) ? (i % 19) : 0;
        c.lastOutgoing = (i % 2 == 0);
        c.outboxReadMaxId = i + 1;
        c.pinned = (i < 5);
        items.push_back(std::move(c));
    }
    m_chats->setChats(std::move(items));

    qint64 cid = 50000;
    m_activeChatId = cid;
    m_messages->setActiveChat(cid);
    QVector<MessageItem> msgs;
    msgs.reserve(msgCount);
    for (int i = 0; i < msgCount; ++i) {
        MessageItem m;
        m.id = i + 1;
        m.chatId = cid;
        m.senderId = (i % 2 == 0) ? 7770001 : cid;
        m.senderName = (i % 2 == 0) ? QStringLiteral("Иван Гойда") : QStringLiteral("Benchmark");
        m.text = QStringLiteral("Сообщение #%1 — прозрачные GPU баблы и плавный 60+ FPS скролл!").arg(i);
        m.date = now - (msgCount - i) * 5;
        m.outgoing = (i % 2 == 0);
        m.read = true;
        msgs.push_back(std::move(m));
    }
    m_messages->setMessages(cid, std::move(msgs), QStringLiteral("Benchmark pinned bar"), 1, false);
    emit modeChanged();
    emit authChanged();
    emit activeChatChanged();
}
