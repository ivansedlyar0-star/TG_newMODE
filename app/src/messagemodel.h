#pragma once

#include <QAbstractListModel>
#include <QHash>
#include <QVector>

struct MessageItem {
    int id = 0;
    qint64 chatId = 0;
    qint64 senderId = 0;
    QString senderName;
    QString text;
    qint64 date = 0;
    bool outgoing = false;
    bool read = true;
    int replyToId = 0;
    QString replyToSender;
    QString replyToPreview;
    QString mediaType;
    QString mediaPath;
    bool pinned = false;
    bool edited = false;
    int views = 0;
};

class MessageModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
    Q_PROPERTY(qint64 activeChatId READ activeChatId NOTIFY chatChanged)
    Q_PROPERTY(QString pinnedText READ pinnedText NOTIFY pinnedChanged)
    Q_PROPERTY(int pinnedId READ pinnedId NOTIFY pinnedChanged)

public:
    enum Roles {
        IdRole = Qt::UserRole + 1,
        ChatIdRole,
        SenderIdRole,
        SenderNameRole,
        TextRole,
        DateRole,
        TimeTextRole,
        OutgoingRole,
        ReadRole,
        ReplyToIdRole,
        ReplyToSenderRole,
        ReplyToPreviewRole,
        MediaTypeRole,
        MediaPathRole,
        PinnedRole,
        EditedRole,
        ViewsRole,
    };

    explicit MessageModel(QObject* parent = nullptr);

    int rowCount(const QModelIndex& parent = QModelIndex()) const override;
    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    qint64 activeChatId() const { return m_activeChatId; }
    QString pinnedText() const { return m_pinnedText; }
    int pinnedId() const { return m_pinnedId; }

    void setActiveChat(qint64 chatId);
    void setMessages(qint64 chatId, QVector<MessageItem> msgs, const QString& pinnedText, int pinnedId, bool appendOlder);
    void appendMessage(const MessageItem& msg);
    void editMessage(const MessageItem& msg);
    void deleteMessages(qint64 chatId, const QVector<int>& ids);
    void updateMediaPath(qint64 chatId, int msgId, const QString& path);
    Q_INVOKABLE void dismissPinned();
    Q_INVOKABLE void setPinned(int msgId, const QString& text);

signals:
    void countChanged();
    void chatChanged();
    void pinnedChanged();

private:
    qint64 m_activeChatId = 0;
    QString m_pinnedText;
    int m_pinnedId = 0;
    QVector<MessageItem> m_items;
    QHash<int, int> m_idToRow;
};
