#pragma once

#include "chatmodel.h"
#include "messagemodel.h"

#include <QObject>
#include <QVariantMap>

struct TgCoreHandle;

class TgBridge : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString authState READ authState NOTIFY authChanged)
    Q_PROPERTY(QString authMessage READ authMessage NOTIFY authChanged)
    Q_PROPERTY(QString authHint READ authHint NOTIFY authChanged)
    Q_PROPERTY(QString qrUrl READ qrUrl NOTIFY authChanged)
    Q_PROPERTY(bool previewMode READ previewMode NOTIFY modeChanged)
    Q_PROPERTY(bool coreAvailable READ coreAvailable CONSTANT)
    Q_PROPERTY(int apiId READ apiId NOTIFY credentialsChanged)
    Q_PROPERTY(QString apiHash READ apiHash NOTIFY credentialsChanged)
    Q_PROPERTY(QVariantMap me READ me NOTIFY meChanged)
    Q_PROPERTY(qint64 activeChatId READ activeChatId NOTIFY activeChatChanged)
    Q_PROPERTY(QVariantMap activeChat READ activeChat NOTIFY activeChatChanged)
    Q_PROPERTY(QVariantMap viewedProfile READ viewedProfile NOTIFY viewedProfileChanged)
    Q_PROPERTY(QString statusToast READ statusToast NOTIFY toastChanged)

public:
    explicit TgBridge(const QString& dataDir, ChatModel* chats, MessageModel* messages, QObject* parent = nullptr);
    ~TgBridge() override;

    QString authState() const { return m_authState; }
    QString authMessage() const { return m_authMessage; }
    QString authHint() const { return m_authHint; }
    QString qrUrl() const { return m_qrUrl; }
    bool previewMode() const { return m_previewMode; }
    bool coreAvailable() const { return m_handle != nullptr; }
    int apiId() const { return m_apiId; }
    QString apiHash() const { return m_apiHash; }
    QVariantMap me() const { return m_me; }
    qint64 activeChatId() const { return m_activeChatId; }
    QVariantMap activeChat() const { return m_chats ? m_chats->getById(m_activeChatId) : QVariantMap{}; }
    QVariantMap viewedProfile() const { return m_viewedProfile; }
    QString statusToast() const { return m_toast; }

    Q_INVOKABLE void saveApiCredentials(int apiId, const QString& apiHash);
    Q_INVOKABLE void saveApiCredentialsAndPhone(int apiId, const QString& apiHash, const QString& phone);
    Q_INVOKABLE void connectTelegram();
    Q_INVOKABLE void submitPhone(const QString& phone);
    Q_INVOKABLE void submitCode(const QString& code);
    Q_INVOKABLE void submitPassword(const QString& password);
    Q_INVOKABLE void startQrLogin();
    Q_INVOKABLE void cancelQrLogin();
    Q_INVOKABLE void logout();

    Q_INVOKABLE void enterPreviewMode();
    Q_INVOKABLE void exitPreviewMode();
    Q_INVOKABLE void loadBenchmarkDataset(int chatCount, int msgCount);

    Q_INVOKABLE void openChat(qint64 chatId);
    Q_INVOKABLE void sendMessage(const QString& text, int replyToId = 0);
    Q_INVOKABLE void deleteMessage(int msgId);
    Q_INVOKABLE void editMessage(int msgId, const QString& newText);
    Q_INVOKABLE void openUserProfile(qint64 userId);
    Q_INVOKABLE void requestAvatar(qint64 peerId);
    Q_INVOKABLE void requestMedia(qint64 chatId, int msgId);
    Q_INVOKABLE void searchRemote(const QString& query);
    Q_INVOKABLE void updateBio(const QString& bio);
    Q_INVOKABLE void copyText(const QString& text);
    Q_INVOKABLE void sendAttachment(const QString& filePathOrUrl);
    Q_INVOKABLE void pinMessage(int msgId, const QString& previewText);
    Q_INVOKABLE QVariantMap lastOutgoingInfo() const;

    Q_INVOKABLE QString devicePubkey() const;
    Q_INVOKABLE QString signPayload(const QString& payloadUtf8) const;
    Q_INVOKABLE void showToast(const QString& text);

    void onRawCoreEvent(const QByteArray& json);
    void populatePreviewProfiles(QHash<qint64, QVariantMap>& outProfiles) const;

signals:
    void authChanged();
    void modeChanged();
    void credentialsChanged();
    void meChanged();
    void activeChatChanged();
    void viewedProfileChanged();
    void toastChanged();
    void dialogsReadyForSync(QVariantList userIds);

private:
    void sendJsonCommand(const QJsonObject& obj);
    void loadCredentials();
    void seedPreviewData();

    QString m_dataDir;
    QString m_credsPath;
    ChatModel* m_chats = nullptr;
    MessageModel* m_messages = nullptr;
    TgCoreHandle* m_handle = nullptr;

    QString m_authState = "need_api";
    QString m_authMessage;
    QString m_authHint;
    QString m_qrUrl;
    bool m_previewMode = false;
    int m_apiId = 0;
    QString m_apiHash;
    QString m_pendingAutoPhone;
    QVariantMap m_me;
    qint64 m_activeChatId = 0;
    QVariantMap m_viewedProfile;
    QString m_toast;
    QHash<qint64, QVector<MessageItem>> m_previewMessages;
    int m_nextPreviewMsgId = 9000;
};
