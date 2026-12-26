#include "messagemodel.h"

#include <QDateTime>
#include <QSet>

MessageModel::MessageModel(QObject* parent) : QAbstractListModel(parent) {}

int MessageModel::rowCount(const QModelIndex& parent) const {
    if (parent.isValid()) return 0;
    return m_items.size();
}

QVariant MessageModel::data(const QModelIndex& index, int role) const {
    if (!index.isValid() || index.row() < 0 || index.row() >= m_items.size())
        return {};
    const auto& m = m_items[index.row()];
    switch (role) {
    case IdRole: return m.id;
    case ChatIdRole: return m.chatId;
    case SenderIdRole: return m.senderId;
    case SenderNameRole: return m.senderName;
    case TextRole: return m.text;
    case DateRole: return m.date;
    case TimeTextRole:
        return m.date > 0 ? QDateTime::fromSecsSinceEpoch(m.date).toString("HH:mm") : "";
    case OutgoingRole: return m.outgoing;
    case ReadRole: return m.read;
    case ReplyToIdRole: return m.replyToId;
    case ReplyToSenderRole: return m.replyToSender;
    case ReplyToPreviewRole: return m.replyToPreview;
    case MediaTypeRole: return m.mediaType;
    case MediaPathRole: return m.mediaPath;
    case PinnedRole: return m.pinned;
    case EditedRole: return m.edited;
    case ViewsRole: return m.views;
    default: return {};
    }
}

QHash<int, QByteArray> MessageModel::roleNames() const {
    return {
        {IdRole, "msgId"},
        {ChatIdRole, "chatId"},
        {SenderIdRole, "senderId"},
        {SenderNameRole, "senderName"},
        {TextRole, "text"},
        {DateRole, "date"},
        {TimeTextRole, "timeText"},
        {OutgoingRole, "outgoing"},
        {ReadRole, "read"},
        {ReplyToIdRole, "replyToId"},
        {ReplyToSenderRole, "replyToSender"},
        {ReplyToPreviewRole, "replyToPreview"},
        {MediaTypeRole, "mediaType"},
        {MediaPathRole, "mediaPath"},
        {PinnedRole, "pinned"},
        {EditedRole, "edited"},
        {ViewsRole, "views"},
    };
}

void MessageModel::setActiveChat(qint64 chatId) {
    if (m_activeChatId == chatId) return;
    m_activeChatId = chatId;
    beginResetModel();
    m_items.clear();
    m_idToRow.clear();
    endResetModel();
    m_pinnedText.clear();
    m_pinnedId = 0;
    emit chatChanged();
    emit pinnedChanged();
    emit countChanged();
}

void MessageModel::setMessages(qint64 chatId, QVector<MessageItem> msgs, const QString& pinnedText, int pinnedId, bool appendOlder) {
    if (chatId != m_activeChatId) return;
    if (!appendOlder) {
        beginResetModel();
        m_items = std::move(msgs);
        m_idToRow.clear();
        m_idToRow.reserve(m_items.size());
        for (int i = 0; i < m_items.size(); ++i) m_idToRow.insert(m_items[i].id, i);
        endResetModel();
        m_pinnedText = pinnedText;
        m_pinnedId = pinnedId;
        emit pinnedChanged();
        emit countChanged();
    } else if (!msgs.isEmpty()) {
        beginInsertRows(QModelIndex(), 0, msgs.size() - 1);
        msgs.append(m_items);
        m_items = std::move(msgs);
        m_idToRow.clear();
        for (int i = 0; i < m_items.size(); ++i) m_idToRow.insert(m_items[i].id, i);
        endInsertRows();
        emit countChanged();
    }
}

void MessageModel::appendMessage(const MessageItem& msg) {
    if (msg.chatId != m_activeChatId) return;
    if (m_idToRow.contains(msg.id)) {
        editMessage(msg);
        return;
    }
    int row = m_items.size();
    beginInsertRows(QModelIndex(), row, row);
    m_items.push_back(msg);
    m_idToRow.insert(msg.id, row);
    endInsertRows();
    emit countChanged();
}

void MessageModel::editMessage(const MessageItem& msg) {
    if (msg.chatId != m_activeChatId) return;
    auto it = m_idToRow.find(msg.id);
    if (it == m_idToRow.end()) return;
    int row = it.value();
    m_items[row].text = msg.text;
    m_items[row].edited = true;
    QModelIndex mi = index(row);
    emit dataChanged(mi, mi, {TextRole, EditedRole});
}

void MessageModel::deleteMessages(qint64 chatId, const QVector<int>& ids) {
    if (chatId != 0 && chatId != m_activeChatId) return;
    QSet<int> kill(ids.begin(), ids.end());
    QVector<MessageItem> kept;
    kept.reserve(m_items.size());
    for (auto& m : m_items) {
        if (!kill.contains(m.id)) kept.push_back(std::move(m));
    }
    if (kept.size() == m_items.size()) return;
    beginResetModel();
    m_items = std::move(kept);
    m_idToRow.clear();
    for (int i = 0; i < m_items.size(); ++i) m_idToRow.insert(m_items[i].id, i);
    endResetModel();
    emit countChanged();
}

void MessageModel::updateMediaPath(qint64 chatId, int msgId, const QString& path) {
    if (chatId != m_activeChatId) return;
    auto it = m_idToRow.find(msgId);
    if (it == m_idToRow.end()) return;
    int row = it.value();
    m_items[row].mediaPath = path;
    QModelIndex mi = index(row);
    emit dataChanged(mi, mi, {MediaPathRole});
}

void MessageModel::dismissPinned() {
    if (m_pinnedText.isEmpty() && m_pinnedId == 0) return;
    m_pinnedText.clear();
    m_pinnedId = 0;
    emit pinnedChanged();
}

void MessageModel::setPinned(int msgId, const QString& text) {
    m_pinnedId = msgId;
    m_pinnedText = text;
    emit pinnedChanged();
}
