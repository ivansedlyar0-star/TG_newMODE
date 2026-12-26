use serde::{Deserialize, Serialize};

#[derive(Debug, Deserialize)]
#[serde(tag = "cmd", rename_all = "snake_case")]
pub enum Command {
    Init {
        api_id: i32,
        api_hash: String,
    },
    AuthPhone {
        phone: String,
    },
    AuthCode {
        code: String,
    },
    AuthPassword {
        password: String,
    },
    AuthQrStart,
    AuthQrCancel,
    Logout,
    LoadDialogs {
        #[serde(default = "default_dialog_limit")]
        limit: usize,
    },
    LoadFolders,
    LoadHistory {
        chat_id: i64,
        #[serde(default = "default_msg_limit")]
        limit: usize,
        #[serde(default)]
        offset_id: i32,
    },
    SendMessage {
        chat_id: i64,
        text: String,
        #[serde(default)]
        reply_to: i32,
    },
    EditMessage {
        chat_id: i64,
        msg_id: i32,
        text: String,
    },
    DeleteMessages {
        chat_id: i64,
        msg_ids: Vec<i32>,
    },
    MarkRead {
        chat_id: i64,
        #[allow(dead_code)]
        max_id: i32,
    },
    SearchChats {
        query: String,
    },
    GetUserProfile {
        user_id: i64,
    },
    DownloadAvatar {
        peer_id: i64,
    },
    DownloadMedia {
        chat_id: i64,
        msg_id: i32,
    },
    UpdateBio {
        bio: String,
    },
}

fn default_dialog_limit() -> usize {
    200
}

fn default_msg_limit() -> usize {
    60
}

#[derive(Debug, Clone, Serialize)]
pub struct DialogDto {
    pub id: i64,
    pub bare_id: i64,
    pub title: String,
    pub username: String,
    pub kind: String, // "user" | "group" | "channel"
    pub last_message: String,
    pub last_date: i64,
    pub last_msg_id: i32,
    pub unread_count: i32,
    pub outbox_read_max_id: i32,
    pub last_outgoing: bool,
    pub pinned: bool,
    pub muted: bool,
    pub verified: bool,
    pub avatar_path: String,
}

#[derive(Debug, Clone, Serialize)]
pub struct FolderDto {
    pub id: i32,
    pub title: String,
    pub include_ids: Vec<i64>,
    pub exclude_ids: Vec<i64>,
    pub contacts: bool,
    pub non_contacts: bool,
    pub groups: bool,
    pub broadcasts: bool,
    pub bots: bool,
}

#[derive(Debug, Clone, Serialize)]
pub struct MessageDto {
    pub id: i32,
    pub chat_id: i64,
    pub sender_id: i64,
    pub sender_name: String,
    pub text: String,
    pub date: i64,
    pub outgoing: bool,
    pub reply_to_id: i32,
    pub reply_to_sender: String,
    pub reply_to_preview: String,
    pub media_type: String, // "" | "photo" | "video" | "sticker" | "document" | "voice"
    pub media_path: String,
    pub pinned: bool,
    pub edited: bool,
    pub views: i32,
}

#[derive(Debug, Clone, Serialize)]
pub struct UserProfileDto {
    pub id: i64,
    pub display_name: String,
    pub username: String,
    pub phone: String,
    pub bio: String,
    pub status: String,
    pub verified: bool,
    pub is_self: bool,
    pub avatar_path: String,
}

#[derive(Debug, Clone, Serialize)]
#[serde(tag = "event", rename_all = "snake_case")]
pub enum Event {
    AuthState {
        state: String, // "need_api" | "need_phone" | "need_code" | "need_password" | "signup_required" | "qr_ready" | "ready" | "error"
        message: String,
        #[serde(skip_serializing_if = "Option::is_none")]
        me: Option<UserProfileDto>,
        #[serde(skip_serializing_if = "Option::is_none")]
        hint: Option<String>,
        #[serde(skip_serializing_if = "Option::is_none")]
        qr_url: Option<String>,
    },
    DialogsLoaded {
        dialogs: Vec<DialogDto>,
    },
    FoldersLoaded {
        folders: Vec<FolderDto>,
    },
    HistoryLoaded {
        chat_id: i64,
        messages: Vec<MessageDto>,
        pinned_text: String,
        pinned_id: i32,
        append_older: bool,
    },
    NewMessage {
        message: MessageDto,
    },
    MessageEdited {
        message: MessageDto,
    },
    MessagesDeleted {
        chat_id: i64,
        msg_ids: Vec<i32>,
    },
    MessageSent {
        chat_id: i64,
        message: MessageDto,
    },
    AvatarReady {
        peer_id: i64,
        path: String,
    },
    MediaReady {
        chat_id: i64,
        msg_id: i32,
        path: String,
    },
    UserProfileLoaded {
        profile: UserProfileDto,
    },
    SearchResults {
        query: String,
        dialogs: Vec<DialogDto>,
    },
    Error {
        context: String,
        message: String,
    },
}
