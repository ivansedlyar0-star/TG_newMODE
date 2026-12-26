use crate::cache::MediaCache;
use crate::protocol::{Command, DialogDto, Event, FolderDto, MessageDto, UserProfileDto};
use crate::EventSink;
use base64::{engine::general_purpose::URL_SAFE_NO_PAD as B64URL, Engine};
use grammers_client::client::{LoginToken, PasswordToken};
use grammers_client::media::Media;
use grammers_client::message::InputMessage;
use grammers_client::peer::{Dialog, Peer};
use grammers_client::update::Update;
use grammers_client::{Client, SignInError};
use grammers_mtsender::{SenderPool, SenderPoolFatHandle, UpdatesConfiguration};
use grammers_session::storages::SqliteSession;
use grammers_session::types::PeerRef;
use grammers_session::updates::UpdatesLike;
use grammers_tl_types as tl;
use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::Arc;
use tokio::sync::{mpsc, Mutex};
use tokio::task::JoinHandle;

struct EngineState {
    client: Option<Client>,
    pool_handle: Option<SenderPoolFatHandle>,
    pool_task: Option<JoinHandle<()>>,
    updates_task: Option<JoinHandle<()>>,
    qr_task: Option<JoinHandle<()>>,
    api_id: i32,
    api_hash: String,
    login_token: Option<LoginToken>,
    password_token: Option<PasswordToken>,
    peers: Arc<Mutex<HashMap<i64, PeerRef>>>,
    peer_names: Arc<Mutex<HashMap<i64, String>>>,
}

fn emit_opt(sink: &Option<EventSink>, evt: Event) {
    if let Some(s) = sink {
        s.emit(evt);
    }
}

fn peer_id_i64(peer: &Peer) -> i64 {
    peer.id().bot_api_dialog_id_unchecked()
}

fn peer_bare_i64(peer: &Peer) -> i64 {
    peer.id().bare_id_unchecked()
}

fn peer_kind_str(peer: &Peer) -> &'static str {
    match peer {
        Peer::User(_) => "user",
        Peer::Group(_) => "group",
        Peer::Channel(_) => "channel",
        Peer::Community(_) => "group",
    }
}

fn peer_verified(peer: &Peer) -> bool {
    match peer {
        Peer::User(u) => u.verified(),
        Peer::Channel(c) => c.raw.verified,
        Peer::Group(_) | Peer::Community(_) => false,
    }
}

fn media_type_str(media: &Option<Media>) -> &'static str {
    match media {
        None => "",
        Some(Media::Photo(_)) => "photo",
        Some(Media::Sticker(_)) => "sticker",
        Some(Media::Document(doc)) => {
            let mime = doc.mime_type().unwrap_or("");
            if mime.starts_with("video/") {
                "video"
            } else if mime.starts_with("audio/") || mime.contains("ogg") {
                "voice"
            } else {
                "document"
            }
        }
        Some(_) => "document",
    }
}

fn media_ext(media: &Media) -> &'static str {
    match media {
        Media::Photo(_) => "jpg",
        Media::Sticker(_) => "webp",
        Media::Document(doc) => match doc.mime_type().unwrap_or("") {
            "image/png" => "png",
            "image/gif" => "gif",
            "image/webp" => "webp",
            "video/mp4" => "mp4",
            "video/webm" => "webm",
            "audio/ogg" => "ogg",
            _ => "bin",
        },
        _ => "bin",
    }
}

fn message_preview_text(msg: &grammers_client::message::Message) -> String {
    let t = msg.text();
    if !t.is_empty() {
        return t.replace('\n', " ").chars().take(120).collect();
    }
    match media_type_str(&msg.media()) {
        "photo" => "Фотография".to_string(),
        "video" => "Видео".to_string(),
        "sticker" => "Стикер".to_string(),
        "voice" => "Голосовое сообщение".to_string(),
        "document" => "Файл".to_string(),
        _ => "".to_string(),
    }
}

fn message_to_dto(
    msg: &grammers_client::message::Message,
    chat_id: i64,
    cache: &MediaCache,
) -> MessageDto {
    let sender_id = msg
        .sender_id()
        .map(|id| id.bot_api_dialog_id_unchecked())
        .unwrap_or(0);
    let sender_name = msg
        .sender()
        .and_then(|p| p.name())
        .unwrap_or("")
        .to_string();
    let media = msg.media();
    let mtype = media_type_str(&media).to_string();
    let media_path = if let Some(ref m) = media {
        let p = cache.msg_media_path(chat_id, msg.id(), media_ext(m));
        cache.existing_non_empty(&p).unwrap_or_default()
    } else {
        String::new()
    };
    let reply_to_id = match msg.reply_header() {
        Some(tl::enums::MessageReplyHeader::Header(h)) => h.reply_to_msg_id.unwrap_or(0),
        _ => 0,
    };

    MessageDto {
        id: msg.id(),
        chat_id,
        sender_id,
        sender_name,
        text: msg.text().to_string(),
        date: msg.date().as_second(),
        outgoing: msg.outgoing(),
        reply_to_id,
        reply_to_sender: String::new(),
        reply_to_preview: String::new(),
        media_type: mtype,
        media_path,
        pinned: msg.pinned(),
        edited: msg.edit_date().is_some(),
        views: msg.view_count().unwrap_or(0),
    }
}

fn dialog_to_dto(dialog: &Dialog, cache: &MediaCache) -> DialogDto {
    let peer = dialog.peer();
    let id = peer_id_i64(peer);
    let bare_id = peer_bare_i64(peer);
    let title = peer.name().unwrap_or("Unknown").to_string();
    let username = peer.username().unwrap_or("").to_string();
    let kind = peer_kind_str(peer).to_string();
    let verified = peer_verified(peer);

    let (unread_count, outbox_read_max_id, pinned, muted) = match &dialog.raw {
        tl::enums::Dialog::Dialog(d) => {
            let muted = match &d.notify_settings {
                tl::enums::PeerNotifySettings::Settings(s) => {
                    s.silent.unwrap_or(false) || s.mute_until.unwrap_or(0) > 0
                }
            };
            (d.unread_count, d.read_outbox_max_id, d.pinned, muted)
        }
        tl::enums::Dialog::Folder(_) | tl::enums::Dialog::Community(_) => (0, 0, false, false),
    };

    let (last_message, last_date, last_msg_id, last_outgoing) = match dialog.last_message.as_ref() {
        Some(m) => (
            message_preview_text(m),
            m.date().as_second(),
            m.id(),
            m.outgoing(),
        ),
        None => (String::new(), 0, 0, false),
    };

    let av_path = cache.avatar_path(id);
    let avatar_path = cache.existing_non_empty(&av_path).unwrap_or_default();

    DialogDto {
        id,
        bare_id,
        title,
        username,
        kind,
        last_message,
        last_date,
        last_msg_id,
        unread_count,
        outbox_read_max_id,
        last_outgoing,
        pinned,
        muted,
        verified,
        avatar_path,
    }
}

fn input_peer_to_bot_id(p: &tl::enums::InputPeer) -> Option<i64> {
    match p {
        tl::enums::InputPeer::User(u) => Some(u.user_id),
        tl::enums::InputPeer::Chat(c) => Some(-c.chat_id),
        tl::enums::InputPeer::Channel(c) => Some(-1_000_000_000_000 - c.channel_id),
        _ => None,
    }
}

fn format_user_profile(u: &grammers_client::peer::User, bio: String, cache: &MediaCache) -> UserProfileDto {
    let id = u.id().bot_api_dialog_id_unchecked();
    let av = cache.avatar_path(id);
    UserProfileDto {
        id,
        display_name: u.full_name(),
        username: u.username().unwrap_or("").to_string(),
        phone: u.phone().unwrap_or("").to_string(),
        bio,
        status: if u.is_bot() { "бот" } else { "в сети" }.to_string(),
        verified: u.verified(),
        is_self: u.is_self(),
        avatar_path: cache.existing_non_empty(&av).unwrap_or_default(),
    }
}

async fn emit_ready_and_start_updates(
    client: &Client,
    state: &mut EngineState,
    sink: &Option<EventSink>,
    cache: &Arc<MediaCache>,
    updates_rx: Option<tokio::sync::mpsc::Receiver<UpdatesLike>>,
) {
    let me = match client.get_me().await {
        Ok(u) => Some(format_user_profile(&u, String::new(), cache)),
        Err(_) => None,
    };
    emit_opt(
        sink,
        Event::AuthState {
            state: "ready".into(),
            message: "Авторизация выполнена".into(),
            me,
            hint: None,
            qr_url: None,
        },
    );

    if let Some(old) = state.updates_task.take() {
        old.abort();
    }
    if let Some(rx) = updates_rx {
        let cli = client.clone();
        let sink_c = sink.clone();
        let cache_c = cache.clone();
        state.updates_task = Some(tokio::spawn(async move {
            let cfg = UpdatesConfiguration {
                catch_up: false,
                ..Default::default()
            };
            let Ok(mut stream) = cli.stream_updates(rx, cfg).await else {
                return;
            };
            while let Ok(update) = stream.next().await {
                match update {
                    Update::NewMessage(msg) => {
                        let chat_id = msg.peer_id().bot_api_dialog_id_unchecked();
                        let dto = message_to_dto(&msg, chat_id, &cache_c);
                        emit_opt(&sink_c, Event::NewMessage { message: dto });
                    }
                    Update::MessageEdited(msg) => {
                        let chat_id = msg.peer_id().bot_api_dialog_id_unchecked();
                        let dto = message_to_dto(&msg, chat_id, &cache_c);
                        emit_opt(&sink_c, Event::MessageEdited { message: dto });
                    }
                    Update::MessageDeleted(del) => {
                        let chat_id = del
                            .channel_id()
                            .map(|cid| -1_000_000_000_000 - cid)
                            .unwrap_or(0);
                        emit_opt(
                            &sink_c,
                            Event::MessagesDeleted {
                                chat_id,
                                msg_ids: del.messages().to_vec(),
                            },
                        );
                    }
                    _ => {}
                }
            }
        }));
    }
}

pub async fn run_engine(
    data_dir: PathBuf,
    mut rx: mpsc::UnboundedReceiver<Command>,
    sink: Option<EventSink>,
) {
    let cache = Arc::new(MediaCache::new(&data_dir));
    cache.prune_if_needed();

    let mut state = EngineState {
        client: None,
        pool_handle: None,
        pool_task: None,
        updates_task: None,
        qr_task: None,
        api_id: 0,
        api_hash: String::new(),
        login_token: None,
        password_token: None,
        peers: Arc::new(Mutex::new(HashMap::new())),
        peer_names: Arc::new(Mutex::new(HashMap::new())),
    };

    let mut pending_updates_rx: Option<tokio::sync::mpsc::Receiver<UpdatesLike>> =
        None;

    while let Some(cmd) = rx.recv().await {
        match cmd {
            Command::Init { api_id, api_hash } => {
                if api_id <= 0 || api_hash.trim().is_empty() {
                    emit_opt(
                        &sink,
                        Event::AuthState {
                            state: "need_api".into(),
                            message: "Укажи api_id и api_hash с my.telegram.org".into(),
                            me: None,
                            hint: None,
                            qr_url: None,
                        },
                    );
                    continue;
                }
                if let Some(t) = state.qr_task.take() {
                    t.abort();
                }
                if let Some(t) = state.updates_task.take() {
                    t.abort();
                }
                if let Some(h) = state.pool_handle.take() {
                    h.quit();
                }
                if let Some(t) = state.pool_task.take() {
                    t.abort();
                }

                state.api_id = api_id;
                state.api_hash = api_hash.trim().to_string();

                let session_path = data_dir.join("telegram.session");
                let session = match SqliteSession::open(&session_path).await {
                    Ok(s) => Arc::new(s),
                    Err(e) => {
                        emit_opt(
                            &sink,
                            Event::AuthState {
                                state: "error".into(),
                                message: format!("Ошибка сессии SQLite: {e}"),
                                me: None,
                                hint: None,
                                qr_url: None,
                            },
                        );
                        continue;
                    }
                };

                let pool = SenderPool::new(session, api_id);
                let client = Client::new(pool.handle.clone());
                let handle = pool.handle.clone();
                let updates_rx = pool.updates;
                let runner = pool.runner;
                let pool_task = tokio::spawn(async move {
                    runner.run().await;
                });

                state.pool_handle = Some(handle);
                state.pool_task = Some(pool_task);
                state.client = Some(client.clone());

                match tokio::time::timeout(std::time::Duration::from_secs(15), client.is_authorized()).await {
                    Ok(Ok(true)) => {
                        emit_ready_and_start_updates(
                            &client,
                            &mut state,
                            &sink,
                            &cache,
                            Some(updates_rx),
                        )
                        .await;
                    }
                    Ok(Ok(false)) => {
                        pending_updates_rx = Some(updates_rx);
                        emit_opt(
                            &sink,
                            Event::AuthState {
                                state: "need_phone".into(),
                                message: "Введи номер телефона или войди по QR".into(),
                                me: None,
                                hint: None,
                                qr_url: None,
                            },
                        );
                    }
                    Ok(Err(e)) => {
                        pending_updates_rx = Some(updates_rx);
                        emit_opt(
                            &sink,
                            Event::AuthState {
                                state: "error".into(),
                                message: format!("Ошибка подключения к Telegram: {e}"),
                                me: None,
                                hint: None,
                                qr_url: None,
                            },
                        );
                    }
                    Err(_) => {
                        pending_updates_rx = Some(updates_rx);
                        emit_opt(
                            &sink,
                            Event::AuthState {
                                state: "error".into(),
                                message: "Telegram MTProto не ответил за 15 сек. Проверь VPN или сеть".into(),
                                me: None,
                                hint: None,
                                qr_url: None,
                            },
                        );
                    }
                }
            }

            Command::AuthPhone { phone } => {
                let Some(client) = state.client.clone() else {
                    emit_opt(
                        &sink,
                        Event::Error {
                            context: "auth_phone".into(),
                            message: "Сначала укажи api_id и api_hash".into(),
                        },
                    );
                    continue;
                };
                match tokio::time::timeout(
                    std::time::Duration::from_secs(15),
                    client.request_login_code(phone.trim(), &state.api_hash),
                )
                .await
                {
                    Ok(Ok(token)) => {
                        state.login_token = Some(token);
                        emit_opt(
                            &sink,
                            Event::AuthState {
                                state: "need_code".into(),
                                message: "Код отправлен в чат Telegram".into(),
                                me: None,
                                hint: None,
                                qr_url: None,
                            },
                        );
                    }
                    Ok(Err(e)) => emit_opt(
                        &sink,
                        Event::AuthState {
                            state: "need_phone".into(),
                            message: format!("Ошибка отправки кода: {e}"),
                            me: None,
                            hint: None,
                            qr_url: None,
                        },
                    ),
                    Err(_) => emit_opt(
                        &sink,
                        Event::AuthState {
                            state: "need_phone".into(),
                            message: "Запрос кода превысил 15 сек. Повтори или войди по QR".into(),
                            me: None,
                            hint: None,
                            qr_url: None,
                        },
                    ),
                }
            }

            Command::AuthCode { code } => {
                let (Some(client), Some(token)) = (state.client.clone(), state.login_token.take())
                else {
                    emit_opt(
                        &sink,
                        Event::Error {
                            context: "auth_code".into(),
                            message: "Нет активного запроса кода — запросите код снова".into(),
                        },
                    );
                    continue;
                };
                match client.sign_in(&token, code.trim()).await {
                    Ok(_) => {
                        let up_rx = pending_updates_rx.take();
                        emit_ready_and_start_updates(&client, &mut state, &sink, &cache, up_rx)
                            .await;
                    }
                    Err(SignInError::PasswordRequired(pw_token)) => {
                        let hint = pw_token.hint().map(|s| s.to_string());
                        state.password_token = Some(pw_token);
                        emit_opt(
                            &sink,
                            Event::AuthState {
                                state: "need_password".into(),
                                message: "Требуется облачный пароль (2FA)".into(),
                                me: None,
                                hint,
                                qr_url: None,
                            },
                        );
                    }
                    Err(SignInError::SignUpRequired) => {
                        emit_opt(
                            &sink,
                            Event::AuthState {
                                state: "signup_required".into(),
                                message: "Telegram разрешает регистрацию новых аккаунтов только в официальном мобильном приложении. Создайте аккаунт там, затем войдите здесь.".into(),
                                me: None,
                                hint: None,
                                qr_url: None,
                            },
                        );
                    }
                    Err(SignInError::InvalidCode) => {
                        state.login_token = Some(token);
                        emit_opt(
                            &sink,
                            Event::AuthState {
                                state: "need_code".into(),
                                message: "Неверный код подтверждения".into(),
                                me: None,
                                hint: None,
                                qr_url: None,
                            },
                        );
                    }
                    Err(SignInError::InvalidPassword(pw)) => {
                        state.password_token = Some(pw);
                        emit_opt(
                            &sink,
                            Event::AuthState {
                                state: "need_password".into(),
                                message: "Неверный пароль 2FA".into(),
                                me: None,
                                hint: None,
                                qr_url: None,
                            },
                        );
                    }
                    Err(SignInError::Other(e)) => emit_opt(
                        &sink,
                        Event::AuthState {
                            state: "need_phone".into(),
                            message: format!("Ошибка входа: {e}"),
                            me: None,
                            hint: None,
                            qr_url: None,
                        },
                    ),
                }
            }

            Command::AuthPassword { password } => {
                let (Some(client), Some(pw_token)) =
                    (state.client.clone(), state.password_token.take())
                else {
                    emit_opt(
                        &sink,
                        Event::Error {
                            context: "auth_password".into(),
                            message: "Нет активного запроса 2FA".into(),
                        },
                    );
                    continue;
                };
                match client.check_password(pw_token, password.as_bytes()).await {
                    Ok(_) => {
                        let up_rx = pending_updates_rx.take();
                        emit_ready_and_start_updates(&client, &mut state, &sink, &cache, up_rx)
                            .await;
                    }
                    Err(SignInError::InvalidPassword(next_pw)) => {
                        let hint = next_pw.hint().map(|s| s.to_string());
                        state.password_token = Some(next_pw);
                        emit_opt(
                            &sink,
                            Event::AuthState {
                                state: "need_password".into(),
                                message: "Неверный пароль, попробуйте ещё раз".into(),
                                me: None,
                                hint,
                                qr_url: None,
                            },
                        );
                    }
                    Err(e) => emit_opt(
                        &sink,
                        Event::AuthState {
                            state: "need_password".into(),
                            message: format!("Ошибка 2FA: {e}"),
                            me: None,
                            hint: None,
                            qr_url: None,
                        },
                    ),
                }
            }

            Command::AuthQrStart => {
                let Some(client) = state.client.clone() else {
                    continue;
                };
                if let Some(t) = state.qr_task.take() {
                    t.abort();
                }
                let api_id = state.api_id;
                let api_hash = state.api_hash.clone();
                let sink_c = sink.clone();
                let cache_c = cache.clone();
                let up_rx_opt = pending_updates_rx.take();

                state.qr_task = Some(tokio::spawn(async move {
                    let req = tl::functions::auth::ExportLoginToken {
                        api_id,
                        api_hash,
                        except_ids: vec![],
                    };
                    loop {
                        match client.invoke(&req).await {
                            Ok(tl::enums::auth::LoginToken::Token(tok)) => {
                                let encoded = B64URL.encode(&tok.token);
                                let url = format!("tg://login?token={encoded}");
                                emit_opt(
                                    &sink_c,
                                    Event::AuthState {
                                        state: "qr_ready".into(),
                                        message: "Отсканируйте QR в Telegram: Настройки → Устройства → Подключить".into(),
                                        me: None,
                                        hint: None,
                                        qr_url: Some(url),
                                    },
                                );
                                tokio::time::sleep(std::time::Duration::from_secs(3)).await;
                            }
                            Ok(tl::enums::auth::LoginToken::MigrateTo(m)) => {
                                let imp = tl::functions::auth::ImportLoginToken {
                                    token: m.token,
                                };
                                match client.invoke_in_dc(m.dc_id, &imp).await {
                                    Ok(tl::enums::auth::LoginToken::Success(_)) => {
                                        let me = client
                                            .get_me()
                                            .await
                                            .ok()
                                            .map(|u| format_user_profile(&u, String::new(), &cache_c));
                                        emit_opt(
                                            &sink_c,
                                            Event::AuthState {
                                                state: "ready".into(),
                                                message: "QR вход выполнен".into(),
                                                me,
                                                hint: None,
                                                qr_url: None,
                                            },
                                        );
                                        drop(up_rx_opt);
                                        break;
                                    }
                                    _ => {
                                        tokio::time::sleep(std::time::Duration::from_secs(2)).await;
                                    }
                                }
                            }
                            Ok(tl::enums::auth::LoginToken::Success(_)) => {
                                let me = client
                                    .get_me()
                                    .await
                                    .ok()
                                    .map(|u| format_user_profile(&u, String::new(), &cache_c));
                                emit_opt(
                                    &sink_c,
                                    Event::AuthState {
                                        state: "ready".into(),
                                        message: "QR вход выполнен".into(),
                                        me,
                                        hint: None,
                                        qr_url: None,
                                    },
                                );
                                drop(up_rx_opt);
                                break;
                            }
                            Err(e) => {
                                let msg = e.to_string();
                                if msg.contains("SESSION_PASSWORD_NEEDED") {
                                    emit_opt(
                                        &sink_c,
                                        Event::AuthState {
                                            state: "need_password".into(),
                                            message: "Аккаунт защищён облачным паролем (2FA)".into(),
                                            me: None,
                                            hint: None,
                                            qr_url: None,
                                        },
                                    );
                                    break;
                                }
                                emit_opt(
                                    &sink_c,
                                    Event::AuthState {
                                        state: "need_phone".into(),
                                        message: format!("QR ошибка: {msg}"),
                                        me: None,
                                        hint: None,
                                        qr_url: None,
                                    },
                                );
                                break;
                            }
                        }
                    }
                }));
            }

            Command::AuthQrCancel => {
                if let Some(t) = state.qr_task.take() {
                    t.abort();
                }
            }

            Command::Logout => {
                if let Some(client) = state.client.take() {
                    let _ = client.sign_out().await;
                }
                if let Some(t) = state.updates_task.take() {
                    t.abort();
                }
                let _ = std::fs::remove_file(data_dir.join("telegram.session"));
                emit_opt(
                    &sink,
                    Event::AuthState {
                        state: "need_phone".into(),
                        message: "Вы вышли из аккаунта".into(),
                        me: None,
                        hint: None,
                        qr_url: None,
                    },
                );
            }

            Command::LoadDialogs { limit } => {
                let Some(client) = state.client.clone() else {
                    continue;
                };
                let peers_map = state.peers.clone();
                let names_map = state.peer_names.clone();
                let sink_c = sink.clone();
                let cache_c = cache.clone();
                tokio::spawn(async move {
                    let mut iter = client.iter_dialogs();
                    let mut out = Vec::with_capacity(limit.min(200));
                    let mut local_peers = Vec::new();
                    let mut local_names = Vec::new();
                    while out.len() < limit {
                        match iter.next().await {
                            Ok(Some(dialog)) => {
                                let dto = dialog_to_dto(&dialog, &cache_c);
                                local_peers.push((dto.id, dialog.peer_ref()));
                                local_names.push((dto.id, dto.title.clone()));
                                out.push(dto);
                            }
                            Ok(None) => break,
                            Err(e) => {
                                emit_opt(
                                    &sink_c,
                                    Event::Error {
                                        context: "load_dialogs".into(),
                                        message: e.to_string(),
                                    },
                                );
                                break;
                            }
                        }
                    }
                    {
                        let mut pm = peers_map.lock().await;
                        let mut nm = names_map.lock().await;
                        for (id, pr) in local_peers {
                            pm.insert(id, pr);
                        }
                        for (id, name) in local_names {
                            nm.insert(id, name);
                        }
                    }
                    emit_opt(&sink_c, Event::DialogsLoaded { dialogs: out });
                });
            }

            Command::LoadFolders => {
                let Some(client) = state.client.clone() else {
                    continue;
                };
                let sink_c = sink.clone();
                tokio::spawn(async move {
                    let req = tl::functions::messages::GetDialogFilters {};
                    match client.invoke(&req).await {
                        Ok(tl::enums::messages::DialogFilters::Filters(fs)) => {
                            let mut folders = Vec::new();
                            for f in fs.filters {
                                if let tl::enums::DialogFilter::Filter(df) = f {
                                    let include_ids = df
                                        .include_peers
                                        .iter()
                                        .filter_map(input_peer_to_bot_id)
                                        .chain(df.pinned_peers.iter().filter_map(input_peer_to_bot_id))
                                        .collect();
                                    let exclude_ids = df
                                        .exclude_peers
                                        .iter()
                                        .filter_map(input_peer_to_bot_id)
                                        .collect();
                                    let title = match df.title {
                                        tl::enums::TextWithEntities::Entities(t) => t.text,
                                    };
                                    folders.push(FolderDto {
                                        id: df.id,
                                        title,
                                        include_ids,
                                        exclude_ids,
                                        contacts: df.contacts,
                                        non_contacts: df.non_contacts,
                                        groups: df.groups,
                                        broadcasts: df.broadcasts,
                                        bots: df.bots,
                                    });
                                }
                            }
                            emit_opt(&sink_c, Event::FoldersLoaded { folders });
                        }
                        Err(e) => emit_opt(
                            &sink_c,
                            Event::Error {
                                context: "load_folders".into(),
                                message: e.to_string(),
                            },
                        ),
                    }
                });
            }

            Command::LoadHistory {
                chat_id,
                limit,
                offset_id,
            } => {
                let Some(client) = state.client.clone() else {
                    continue;
                };
                let peer_ref_opt = state.peers.lock().await.get(&chat_id).copied();
                let Some(peer_ref) = peer_ref_opt else {
                    continue;
                };
                let sink_c = sink.clone();
                let cache_c = cache.clone();
                tokio::spawn(async move {
                    let mut iter = client.iter_messages(peer_ref).limit(limit);
                    if offset_id > 0 {
                        iter = iter.offset_id(offset_id);
                    }
                    let mut msgs = Vec::with_capacity(limit.min(80));
                    while let Ok(Some(m)) = iter.next().await {
                        msgs.push(message_to_dto(&m, chat_id, &cache_c));
                    }
                    // Populate reply previews from loaded batch
                    let lookup: HashMap<i32, (String, String)> = msgs
                        .iter()
                        .map(|m| {
                            (
                                m.id,
                                (
                                    m.sender_name.clone(),
                                    m.text.chars().take(60).collect::<String>(),
                                ),
                            )
                        })
                        .collect();
                    for m in &mut msgs {
                        if m.reply_to_id > 0 {
                            if let Some((sn, sp)) = lookup.get(&m.reply_to_id) {
                                m.reply_to_sender = sn.clone();
                                m.reply_to_preview = sp.clone();
                            }
                        }
                    }
                    msgs.reverse();

                    let (pinned_text, pinned_id) = if offset_id == 0 {
                        match client.get_pinned_message(peer_ref).await {
                            Ok(Some(pm)) => (message_preview_text(&pm), pm.id()),
                            _ => (String::new(), 0),
                        }
                    } else {
                        (String::new(), 0)
                    };

                    emit_opt(
                        &sink_c,
                        Event::HistoryLoaded {
                            chat_id,
                            messages: msgs,
                            pinned_text,
                            pinned_id,
                            append_older: offset_id > 0,
                        },
                    );
                });
            }

            Command::SendMessage {
                chat_id,
                text,
                reply_to,
            } => {
                let Some(client) = state.client.clone() else {
                    continue;
                };
                let peer_ref_opt = state.peers.lock().await.get(&chat_id).copied();
                let Some(peer_ref) = peer_ref_opt else {
                    continue;
                };
                let sink_c = sink.clone();
                let cache_c = cache.clone();
                tokio::spawn(async move {
                    let mut input = InputMessage::new().text(text);
                    if reply_to > 0 {
                        input = input.reply_to(Some(reply_to));
                    }
                    match client.send_message(peer_ref, input).await {
                        Ok(sent) => {
                            let dto = message_to_dto(&sent, chat_id, &cache_c);
                            emit_opt(&sink_c, Event::MessageSent { chat_id, message: dto });
                        }
                        Err(e) => emit_opt(
                            &sink_c,
                            Event::Error {
                                context: "send_message".into(),
                                message: e.to_string(),
                            },
                        ),
                    }
                });
            }

            Command::EditMessage {
                chat_id,
                msg_id,
                text,
            } => {
                let Some(client) = state.client.clone() else {
                    continue;
                };
                let peer_ref_opt = state.peers.lock().await.get(&chat_id).copied();
                let Some(peer_ref) = peer_ref_opt else {
                    continue;
                };
                let sink_c = sink.clone();
                tokio::spawn(async move {
                    if let Err(e) = client
                        .edit_message(peer_ref, msg_id, InputMessage::new().text(text))
                        .await
                    {
                        emit_opt(
                            &sink_c,
                            Event::Error {
                                context: "edit_message".into(),
                                message: e.to_string(),
                            },
                        );
                    }
                });
            }

            Command::DeleteMessages { chat_id, msg_ids } => {
                let Some(client) = state.client.clone() else {
                    continue;
                };
                let peer_ref_opt = state.peers.lock().await.get(&chat_id).copied();
                let Some(peer_ref) = peer_ref_opt else {
                    continue;
                };
                let sink_c = sink.clone();
                tokio::spawn(async move {
                    if client.delete_messages(peer_ref, &msg_ids).await.is_ok() {
                        emit_opt(&sink_c, Event::MessagesDeleted { chat_id, msg_ids });
                    }
                });
            }

            Command::MarkRead { chat_id, .. } => {
                let Some(client) = state.client.clone() else {
                    continue;
                };
                let peer_ref_opt = state.peers.lock().await.get(&chat_id).copied();
                let Some(peer_ref) = peer_ref_opt else {
                    continue;
                };
                tokio::spawn(async move {
                    let _ = client.mark_as_read(peer_ref).await;
                });
            }

            Command::SearchChats { query } => {
                let Some(client) = state.client.clone() else {
                    continue;
                };
                let sink_c = sink.clone();
                let cache_c = cache.clone();
                let peers_map = state.peers.clone();
                tokio::spawn(async move {
                    let q = query.trim().to_string();
                    if q.is_empty() {
                        return;
                    }
                    let req = tl::functions::contacts::Search {
                        q: q.clone(),
                        limit: 20,
                        bots: false,
                        broadcasts: false,
                    };
                    if let Ok(tl::enums::contacts::Found::Found(found)) = client.invoke(&req).await {
                        let mut out = Vec::new();
                        let mut pm = peers_map.lock().await;
                        for u in found.users {
                            if let tl::enums::User::User(usr) = u {
                                let name = format!(
                                    "{} {}",
                                    usr.first_name.clone().unwrap_or_default(),
                                    usr.last_name.clone().unwrap_or_default()
                                )
                                .trim()
                                .to_string();
                                let av = cache_c.avatar_path(usr.id);
                                if let (Some(hash), Some(pid)) = (usr.access_hash, grammers_session::types::PeerId::user(usr.id)) {
                                    pm.insert(
                                        usr.id,
                                        PeerRef {
                                            id: pid,
                                            auth: grammers_session::types::PeerAuth::from_hash(hash),
                                        },
                                    );
                                }
                                out.push(DialogDto {
                                    id: usr.id,
                                    bare_id: usr.id,
                                    title: name,
                                    username: usr.username.unwrap_or_default(),
                                    kind: "user".into(),
                                    last_message: String::new(),
                                    last_date: 0,
                                    last_msg_id: 0,
                                    unread_count: 0,
                                    outbox_read_max_id: 0,
                                    last_outgoing: false,
                                    pinned: false,
                                    muted: false,
                                    verified: usr.verified,
                                    avatar_path: cache_c.existing_non_empty(&av).unwrap_or_default(),
                                });
                            }
                        }
                        emit_opt(
                            &sink_c,
                            Event::SearchResults {
                                query: q,
                                dialogs: out,
                            },
                        );
                    }
                });
            }

            Command::GetUserProfile { user_id } => {
                let Some(client) = state.client.clone() else {
                    continue;
                };
                let peer_ref_opt = state.peers.lock().await.get(&user_id).copied();
                let Some(peer_ref) = peer_ref_opt else {
                    continue;
                };
                let sink_c = sink.clone();
                let cache_c = cache.clone();
                tokio::spawn(async move {
                    if let Ok(Peer::User(u)) = client.resolve_peer(peer_ref).await {
                        let input_user = tl::enums::InputUser::User(tl::types::InputUser {
                            user_id: u.id().bare_id_unchecked(),
                            access_hash: peer_ref.auth.hash(),
                        });
                        let bio = match client
                            .invoke(&tl::functions::users::GetFullUser { id: input_user })
                            .await
                        {
                            Ok(tl::enums::users::UserFull::Full(f)) => match f.full_user {
                                tl::enums::UserFull::Full(fu) => fu.about.unwrap_or_default(),
                            },
                            _ => String::new(),
                        };
                        emit_opt(
                            &sink_c,
                            Event::UserProfileLoaded {
                                profile: format_user_profile(&u, bio, &cache_c),
                            },
                        );
                    }
                });
            }

            Command::DownloadAvatar { peer_id } => {
                let Some(client) = state.client.clone() else {
                    continue;
                };
                let path = cache.avatar_path(peer_id);
                if let Some(existing) = cache.existing_non_empty(&path) {
                    emit_opt(
                        &sink,
                        Event::AvatarReady {
                            peer_id,
                            path: existing,
                        },
                    );
                    continue;
                }
                let peer_ref_opt = state.peers.lock().await.get(&peer_id).copied();
                let Some(peer_ref) = peer_ref_opt else {
                    continue;
                };
                let sink_c = sink.clone();
                tokio::spawn(async move {
                    let mut iter = client.iter_profile_photos(peer_ref);
                    if let Ok(Some(photo)) = iter.next().await {
                        if client.download_media(&photo, &path).await.is_ok() {
                            emit_opt(
                                &sink_c,
                                Event::AvatarReady {
                                    peer_id,
                                    path: path.to_string_lossy().into_owned(),
                                },
                            );
                        }
                    }
                });
            }

            Command::DownloadMedia { chat_id, msg_id } => {
                let Some(client) = state.client.clone() else {
                    continue;
                };
                let peer_ref_opt = state.peers.lock().await.get(&chat_id).copied();
                let Some(peer_ref) = peer_ref_opt else {
                    continue;
                };
                let sink_c = sink.clone();
                let cache_c = cache.clone();
                tokio::spawn(async move {
                    if let Ok(msgs) = client.get_messages_by_id(peer_ref, &[msg_id]).await {
                        if let Some(Some(msg)) = msgs.into_iter().next() {
                            if let Some(media) = msg.media() {
                                let p = cache_c.msg_media_path(chat_id, msg_id, media_ext(&media));
                                if cache_c.existing_non_empty(&p).is_none() {
                                    if client.download_media(&media, &p).await.is_err() {
                                        return;
                                    }
                                    cache_c.prune_if_needed();
                                }
                                emit_opt(
                                    &sink_c,
                                    Event::MediaReady {
                                        chat_id,
                                        msg_id,
                                        path: p.to_string_lossy().into_owned(),
                                    },
                                );
                            }
                        }
                    }
                });
            }

            Command::UpdateBio { bio } => {
                let Some(client) = state.client.clone() else {
                    continue;
                };
                let req = tl::functions::account::UpdateProfile {
                    first_name: None,
                    last_name: None,
                    about: Some(bio),
                };
                let _ = client.invoke(&req).await;
            }
        }
    }

    if let Some(t) = state.qr_task.take() {
        t.abort();
    }
    if let Some(t) = state.updates_task.take() {
        t.abort();
    }
    if let Some(h) = state.pool_handle.take() {
        h.quit();
    }
    if let Some(t) = state.pool_task.take() {
        let _ = tokio::time::timeout(std::time::Duration::from_secs(2), t).await;
    }
}
