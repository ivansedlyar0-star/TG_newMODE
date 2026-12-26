#include "chatmodel.h"

#include <QDateTime>
#include <algorithm>

ChatModel::ChatModel(QObject* parent) : QAbstractListModel(parent) {}

int ChatModel::rowCount(const QModelIndex& parent) const {
    if (parent.isValid()) return 0;
    return m_visible.size();
}

QVariant ChatModel::data(const QModelIndex& index, int role) const {
    if (!index.isValid() || index.row() < 0 || index.row() >= m_visible.size())
        return {};
    const ChatItem& c = m_all[m_visible[index.row()]];
    switch (role) {
    case IdRole: return c.id;
    case BareIdRole: return c.bareId;
    case TitleRole: return c.title;
    case UsernameRole: return c.username;
    case KindRole: return c.kind;
    case LastMessageRole: return c.lastMessage;
    case LastDateRole: return c.lastDate;
    case TimeTextRole: return formatTime(c.lastDate);
    case UnreadCountRole: return c.unreadCount;
    case ReadStatusRole:
        if (!c.lastOutgoing) return 0;
        return (c.lastMsgId > 0 && c.outboxReadMaxId >= c.lastMsgId) ? 2 : 1;
    case PinnedRole: return c.pinned;
    case MutedRole: return c.muted;
    case VerifiedRole: return c.verified;
    case IsModUserRole: return c.isModUser;
    case StatusEmojiRole: return c.statusEmoji;
    case StatusImageUrlRole: return c.statusImageUrl;
    case AvatarFramePresetRole: return c.avatarFramePreset;
    case AvatarFrameUrlRole: return c.avatarFrameUrl;
    case AvatarPathRole: return c.avatarPath;
    case AvatarColorRole: return c.avatarColor;
    case InitialsRole: return computeInitials(c.title);
    default: return {};
    }
}

QHash<int, QByteArray> ChatModel::roleNames() const {
    return {
        {IdRole, "chatId"},
        {BareIdRole, "bareId"},
        {TitleRole, "title"},
        {UsernameRole, "username"},
        {KindRole, "kind"},
        {LastMessageRole, "lastMessage"},
        {LastDateRole, "lastDate"},
        {TimeTextRole, "timeText"},
        {UnreadCountRole, "unreadCount"},
        {ReadStatusRole, "readStatus"},
        {PinnedRole, "pinned"},
        {MutedRole, "muted"},
        {VerifiedRole, "verified"},
        {IsModUserRole, "isModUser"},
        {StatusEmojiRole, "statusEmoji"},
        {StatusImageUrlRole, "statusImageUrl"},
        {AvatarFramePresetRole, "avatarFramePreset"},
        {AvatarFrameUrlRole, "avatarFrameUrl"},
        {AvatarPathRole, "avatarPath"},
        {AvatarColorRole, "avatarColor"},
        {InitialsRole, "initials"},
    };
}

QVariantList ChatModel::foldersVariant() const {
    QVariantList out;
    out.append(QVariantMap{{"id", 0}, {"title", QStringLiteral("Все")}});
    for (const auto& f : m_folders) {
        out.append(QVariantMap{{"id", f.id}, {"title", f.title}});
    }
    return out;
}

void ChatModel::setSearchQuery(const QString& q) {
    QString trimmed = q.trimmed();
    if (m_search == trimmed) return;
    m_search = trimmed;
    rebuildFilter();
    emit filterChanged();
}

void ChatModel::setActiveFolderId(int id) {
    if (m_activeFolderId == id) return;
    m_activeFolderId = id;
    rebuildFilter();
    emit filterChanged();
}

void ChatModel::setChats(QVector<ChatItem> items) {
    m_all = std::move(items);
    for (auto& c : m_all) {
        if (c.avatarColor.isEmpty()) c.avatarColor = pickAvatarColor(c.id);
    }
    std::stable_sort(m_all.begin(), m_all.end(), [](const ChatItem& a, const ChatItem& b) {
        if (a.pinned != b.pinned) return a.pinned > b.pinned;
        return a.lastDate > b.lastDate;
    });
    m_allIndex.clear();
    m_allIndex.reserve(m_all.size());
    for (int i = 0; i < m_all.size(); ++i) {
        m_allIndex.insert(m_all[i].id, i);
    }
    rebuildFilter();
}

void ChatModel::setFolders(QVector<FolderItem> folders) {
    m_folders = std::move(folders);
    emit foldersChanged();
    rebuildFilter();
}

void ChatModel::updateLastMessage(qint64 chatId, const QString& text, qint64 date, int msgId, bool outgoing, bool incrementUnread) {
    auto it = m_allIndex.find(chatId);
    if (it == m_allIndex.end()) return;
    int idx = it.value();
    m_all[idx].lastMessage = text;
    m_all[idx].lastDate = date;
    m_all[idx].lastMsgId = msgId;
    m_all[idx].lastOutgoing = outgoing;
    if (incrementUnread) m_all[idx].unreadCount += 1;

    // Fast path: resort index order only
    std::stable_sort(m_all.begin(), m_all.end(), [](const ChatItem& a, const ChatItem& b) {
        if (a.pinned != b.pinned) return a.pinned > b.pinned;
        return a.lastDate > b.lastDate;
    });
    m_allIndex.clear();
    for (int i = 0; i < m_all.size(); ++i) m_allIndex.insert(m_all[i].id, i);
    rebuildFilter();
}

void ChatModel::updateAvatar(qint64 peerId, const QString& path) {
    auto it = m_allIndex.find(peerId);
    if (it == m_allIndex.end()) return;
    int idx = it.value();
    m_all[idx].avatarPath = path;
    int vis = m_visible.indexOf(idx);
    if (vis >= 0) {
        QModelIndex mi = index(vis);
        emit dataChanged(mi, mi, {AvatarPathRole});
    }
}

void ChatModel::markModUser(qint64 userId, const QString& statusEmoji, const QString& statusImageUrl, const QString& framePreset, const QString& frameUrl) {
    auto it = m_allIndex.find(userId);
    if (it == m_allIndex.end()) return;
    int idx = it.value();
    m_all[idx].isModUser = true;
    m_all[idx].statusEmoji = statusEmoji;
    m_all[idx].statusImageUrl = statusImageUrl;
    m_all[idx].avatarFramePreset = framePreset;
    m_all[idx].avatarFrameUrl = frameUrl;
    int vis = m_visible.indexOf(idx);
    if (vis >= 0) {
        QModelIndex mi = index(vis);
        emit dataChanged(mi, mi, {IsModUserRole, StatusEmojiRole, StatusImageUrlRole, AvatarFramePresetRole, AvatarFrameUrlRole});
    }
}

void ChatModel::clearUnread(qint64 chatId) {
    auto it = m_allIndex.find(chatId);
    if (it == m_allIndex.end()) return;
    int idx = it.value();
    if (m_all[idx].unreadCount == 0) return;
    m_all[idx].unreadCount = 0;
    int vis = m_visible.indexOf(idx);
    if (vis >= 0) {
        QModelIndex mi = index(vis);
        emit dataChanged(mi, mi, {UnreadCountRole});
    }
}

QVariantMap ChatModel::getById(qint64 chatId) const {
    auto it = m_allIndex.find(chatId);
    if (it == m_allIndex.end()) return {};
    const auto& c = m_all[it.value()];
    int readSt = !c.lastOutgoing ? 0 : ((c.lastMsgId > 0 && c.outboxReadMaxId >= c.lastMsgId) ? 2 : 1);
    return {
        {"chatId", c.id}, {"bareId", c.bareId}, {"title", c.title},
        {"username", c.username}, {"kind", c.kind}, {"avatarPath", c.avatarPath},
        {"avatarColor", c.avatarColor}, {"initials", computeInitials(c.title)},
        {"isModUser", c.isModUser}, {"statusEmoji", c.statusEmoji},
        {"statusImageUrl", c.statusImageUrl}, {"avatarFramePreset", c.avatarFramePreset},
        {"avatarFrameUrl", c.avatarFrameUrl}, {"verified", c.verified},
        {"lastMessage", c.lastMessage}, {"unreadCount", c.unreadCount},
        {"readStatus", readSt}, {"pinned", c.pinned}, {"timeText", formatTime(c.lastDate)},
    };
}

QVariantMap ChatModel::getAt(int visibleRow) const {
    if (visibleRow < 0 || visibleRow >= m_visible.size()) return {};
    return getById(m_all[m_visible[visibleRow]].id);
}

QVariantList ChatModel::allUserIds() const {
    QVariantList ids;
    for (const auto& c : m_all) {
        if (c.kind == "user") ids.append(c.id);
    }
    return ids;
}

void ChatModel::createCustomFolder(const QString& title) {
    QString t = title.trimmed();
    if (t.isEmpty()) return;
    int nextId = 100 + m_folders.size();
    FolderItem f;
    f.id = nextId;
    f.title = t;
    f.contacts = true;
    f.nonContacts = true;
    f.groups = true;
    m_folders.append(f);
    emit foldersChanged();
}

void ChatModel::rebuildFilter() {
    const FolderItem* activeFolder = nullptr;
    if (m_activeFolderId != 0) {
        for (const auto& f : m_folders) {
            if (f.id == m_activeFolderId) {
                activeFolder = &f;
                break;
            }
        }
    }

    QString needle = m_search.toLower();
    QVector<int> nextVisible;
    nextVisible.reserve(m_all.size());
    for (int i = 0; i < m_all.size(); ++i) {
        const auto& c = m_all[i];
        if (activeFolder && !matchesFolder(c, *activeFolder)) continue;
        if (!needle.isEmpty()) {
            if (!c.title.toLower().contains(needle) &&
                !c.username.toLower().contains(needle) &&
                !c.lastMessage.toLower().contains(needle)) {
                continue;
            }
        }
        nextVisible.push_back(i);
    }

    beginResetModel();
    m_visible = std::move(nextVisible);
    endResetModel();
    emit countChanged();
}

bool ChatModel::matchesFolder(const ChatItem& item, const FolderItem& folder) const {
    if (folder.excludeIds.contains(item.id)) return false;
    if (folder.includeIds.contains(item.id)) return true;
    if (item.kind == "user" && (folder.contacts || folder.nonContacts || folder.bots)) return true;
    if (item.kind == "group" && folder.groups) return true;
    if (item.kind == "channel" && folder.broadcasts) return true;
    return false;
}

QString ChatModel::formatTime(qint64 unixTs) {
    if (unixTs <= 0) return "";
    QDateTime dt = QDateTime::fromSecsSinceEpoch(unixTs);
    if (dt.date() == QDate::currentDate()) return dt.toString("HH:mm");
    if (dt.date().daysTo(QDate::currentDate()) < 7) return dt.toString("ddd");
    return dt.toString("dd.MM");
}

QString ChatModel::computeInitials(const QString& title) {
    QStringList parts = title.trimmed().split(' ', Qt::SkipEmptyParts);
    if (parts.isEmpty()) return "?";
    if (parts.size() == 1) return parts[0].left(1).toUpper();
    return (parts[0].left(1) + parts[1].left(1)).toUpper();
}

QString ChatModel::pickAvatarColor(qint64 id) {
    static const char* palette[] = {
        "#5E81AC", "#B48EAD", "#88C0D0", "#BF616A",
        "#A3BE8C", "#D08770", "#7E93C2", "#C084FC"
    };
    size_t idx = static_cast<size_t>(std::abs(id)) % 8;
    return QString::fromLatin1(palette[idx]);
}
