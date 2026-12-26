#pragma once

#include <QAbstractListModel>
#include <QHash>
#include <QSet>
#include <QVariantList>
#include <QVector>

struct ChatItem {
    qint64 id = 0;
    qint64 bareId = 0;
    QString title;
    QString username;
    QString kind; // "user" | "group" | "channel"
    QString lastMessage;
    qint64 lastDate = 0;
    int lastMsgId = 0;
    int unreadCount = 0;
    int outboxReadMaxId = 0;
    bool lastOutgoing = false;
    bool pinned = false;
    bool muted = false;
    bool verified = false;
    bool isModUser = false;
    QString statusEmoji;
    QString statusImageUrl;
    QString avatarFramePreset;
    QString avatarFrameUrl;
    QString avatarPath;
    QString avatarColor;
};

struct FolderItem {
    int id = 0;
    QString title;
    QSet<qint64> includeIds;
    QSet<qint64> excludeIds;
    bool contacts = false;
    bool nonContacts = false;
    bool groups = false;
    bool broadcasts = false;
    bool bots = false;
};

class ChatModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
    Q_PROPERTY(int totalCount READ totalCount NOTIFY countChanged)
    Q_PROPERTY(QString searchQuery READ searchQuery WRITE setSearchQuery NOTIFY filterChanged)
    Q_PROPERTY(int activeFolderId READ activeFolderId WRITE setActiveFolderId NOTIFY filterChanged)
    Q_PROPERTY(QVariantList folders READ foldersVariant NOTIFY foldersChanged)

public:
    enum Roles {
        IdRole = Qt::UserRole + 1,
        BareIdRole,
        TitleRole,
        UsernameRole,
        KindRole,
        LastMessageRole,
        LastDateRole,
        TimeTextRole,
        UnreadCountRole,
        ReadStatusRole, // 0 none, 1 sent, 2 read
        PinnedRole,
        MutedRole,
        VerifiedRole,
        IsModUserRole,
        StatusEmojiRole,
        StatusImageUrlRole,
        AvatarFramePresetRole,
        AvatarFrameUrlRole,
        AvatarPathRole,
        AvatarColorRole,
        InitialsRole,
    };

    explicit ChatModel(QObject* parent = nullptr);

    int rowCount(const QModelIndex& parent = QModelIndex()) const override;
    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int totalCount() const { return m_all.size(); }
    QString searchQuery() const { return m_search; }
    int activeFolderId() const { return m_activeFolderId; }
    QVariantList foldersVariant() const;

    void setSearchQuery(const QString& q);
    void setActiveFolderId(int id);

    void setChats(QVector<ChatItem> items);
    void setFolders(QVector<FolderItem> folders);
    void updateLastMessage(qint64 chatId, const QString& text, qint64 date, int msgId, bool outgoing, bool incrementUnread);
    void updateAvatar(qint64 peerId, const QString& path);
    void markModUser(qint64 userId, const QString& statusEmoji, const QString& statusImageUrl = "", const QString& framePreset = "", const QString& frameUrl = "");
    void clearUnread(qint64 chatId);

    Q_INVOKABLE QVariantMap getById(qint64 chatId) const;
    Q_INVOKABLE QVariantMap getAt(int visibleRow) const;
    Q_INVOKABLE QVariantList allUserIds() const;
    Q_INVOKABLE void createCustomFolder(const QString& title);

signals:
    void countChanged();
    void filterChanged();
    void foldersChanged();

private:
    void rebuildFilter();
    bool matchesFolder(const ChatItem& item, const FolderItem& folder) const;
    static QString formatTime(qint64 unixTs);
    static QString computeInitials(const QString& title);
    static QString pickAvatarColor(qint64 id);

    QVector<ChatItem> m_all;
    QHash<qint64, int> m_allIndex;
    QVector<int> m_visible; // indices into m_all
    QVector<FolderItem> m_folders;
    QString m_search;
    int m_activeFolderId = 0; // 0 = "Все"
};
