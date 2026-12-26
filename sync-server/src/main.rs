mod db;

use axum::{
    body::Bytes,
    extract::{
        ws::{Message, WebSocket, WebSocketUpgrade},
        DefaultBodyLimit, Multipart, Path, Query, State,
    },
    http::{header, HeaderMap, StatusCode},
    response::{IntoResponse, Response},
    routing::{get, post},
    Json, Router,
};
use base64::{engine::general_purpose::STANDARD as B64, Engine};
use chrono::Utc;
use db::{CommunityTheme, Database, UserCustomization};
use ed25519_dalek::{Signature, Verifier, VerifyingKey};
use futures_util::{SinkExt, StreamExt};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::{
    collections::HashSet,
    net::SocketAddr,
    path::PathBuf,
    sync::{
        atomic::{AtomicI64, Ordering},
        Arc,
    },
    time::Instant,
};
use tokio::sync::broadcast;
use tower_http::cors::{Any, CorsLayer};
use uuid::Uuid;

const MAX_MEDIA_BYTES: usize = 16 * 1024 * 1024; // 16 MB for animated GIF/WebM/MP4 banners

#[derive(Clone)]
struct AppState {
    db: Database,
    media_dir: PathBuf,
    tx: broadcast::Sender<String>,
    ws_clients: Arc<AtomicI64>,
    started_at: Instant,
}

#[derive(Deserialize)]
struct BatchRequest {
    ids: Vec<i64>,
}

#[derive(Deserialize)]
struct SignedProfileUpdate {
    pubkey_b64: String,
    timestamp: i64,
    signature_b64: String,
    profile_json: String, // exact UTF-8 string signed: "{tg_user_id}:{timestamp}:{profile_json}"
}

#[derive(Deserialize)]
struct SignedDelete {
    pubkey_b64: String,
    timestamp: i64,
    signature_b64: String,
}

#[derive(Deserialize)]
struct CommunityThemeUpload {
    author_tg_id: i64,
    author_name: String,
    name: String,
    #[serde(default)]
    description: String,
    #[serde(default = "default_layout")]
    layout_mode: String,
    #[serde(default)]
    preview_url: String,
    theme_json: serde_json::Value,
    pubkey_b64: String,
    timestamp: i64,
    signature_b64: String,
}

fn default_layout() -> String {
    "classic".to_string()
}

#[derive(Deserialize)]
struct ThemeQuery {
    limit: Option<i64>,
}

#[derive(Serialize)]
struct MediaUploadResponse {
    url: String,
    sha256: String,
    content_type: String,
    size: usize,
    is_animated: bool,
}

fn verify_ed25519(pubkey_b64: &str, signature_b64: &str, message: &[u8]) -> Result<(), &'static str> {
    let pk_bytes = B64.decode(pubkey_b64).map_err(|_| "invalid_pubkey_b64")?;
    let pk_arr: [u8; 32] = pk_bytes.try_into().map_err(|_| "invalid_pubkey_len")?;
    let vk = VerifyingKey::from_bytes(&pk_arr).map_err(|_| "invalid_pubkey")?;

    let sig_bytes = B64.decode(signature_b64).map_err(|_| "invalid_sig_b64")?;
    let sig_arr: [u8; 64] = sig_bytes.try_into().map_err(|_| "invalid_sig_len")?;
    let sig = Signature::from_bytes(&sig_arr);

    vk.verify(message, &sig).map_err(|_| "bad_signature")
}

fn sanitize_url(url: &str) -> String {
    let trimmed = url.trim();
    if trimmed.is_empty() {
        return String::new();
    }
    if trimmed.starts_with("/v1/media/")
        || trimmed.starts_with("https://")
        || trimmed.starts_with("http://")
        || trimmed.starts_with("qrc:/")
    {
        trimmed.chars().take(512).collect()
    } else {
        String::new()
    }
}

fn sanitize_profile(mut p: UserCustomization, tg_user_id: i64, pubkey: &str, ts: i64) -> UserCustomization {
    p.tg_user_id = tg_user_id;
    p.username = p.username.chars().take(64).collect();
    p.display_name = p.display_name.chars().take(128).collect();
    p.banner_url = sanitize_url(&p.banner_url);
    p.profile_bg_url = sanitize_url(&p.profile_bg_url);
    p.profile_bg_color = p.profile_bg_color.chars().take(32).collect();
    p.profile_bg_gradient_end = p.profile_bg_gradient_end.chars().take(32).collect();
    p.profile_bg_opacity = p.profile_bg_opacity.clamp(0.0, 1.0);
    p.profile_bg_blur = p.profile_bg_blur.clamp(0.0, 64.0);
    p.name_color = p.name_color.chars().take(32).collect();
    p.status_emoji = p.status_emoji.chars().take(16).collect();
    p.status_image_url = sanitize_url(&p.status_image_url);
    p.avatar_ring_color = p.avatar_ring_color.chars().take(32).collect();
    p.avatar_ring_style = match p.avatar_ring_style.as_str() {
        "solid" | "glow" | "spin" => p.avatar_ring_style,
        _ => "none".to_string(),
    };
    p.avatar_frame_preset = match p.avatar_frame_preset.as_str() {
        "corners" | "orbit" | "cyber" | "aurora" | "halo" | "crystal" => p.avatar_frame_preset,
        _ => "none".to_string(),
    };
    p.avatar_frame_url = sanitize_url(&p.avatar_frame_url);
    p.bio_text = p.bio_text.chars().take(320).collect();
    p.bio_font = p.bio_font.chars().take(64).collect();
    p.bio_color = p.bio_color.chars().take(32).collect();
    p.track_title = p.track_title.chars().take(96).collect();
    p.track_artist = p.track_artist.chars().take(96).collect();
    p.track_url = sanitize_url(&p.track_url);
    p.custom_badge_text = p.custom_badge_text.chars().take(64).collect();
    p.custom_badge_color = p.custom_badge_color.chars().take(32).collect();
    p.pubkey_b64 = pubkey.to_string();
    p.updated_at = ts;
    p
}

fn extension_for_media(content_type: &str, data: &[u8]) -> Option<(&'static str, &'static str, bool)> {
    // Check magic bytes too so clients can't spoof dangerous extensions
    if data.len() >= 8 && &data[0..8] == b"\x89PNG\r\n\x1a\n" {
        return Some(("png", "image/png", false));
    }
    if data.len() >= 3 && data[0] == 0xFF && data[1] == 0xD8 && data[2] == 0xFF {
        return Some(("jpg", "image/jpeg", false));
    }
    if data.len() >= 6 && (&data[0..6] == b"GIF87a" || &data[0..6] == b"GIF89a") {
        return Some(("gif", "image/gif", true));
    }
    if data.len() >= 12 && &data[0..4] == b"RIFF" && &data[8..12] == b"WEBP" {
        let is_anim = content_type.contains("webp") && data.windows(4).any(|w| w == b"ANIM");
        return Some(("webp", "image/webp", is_anim));
    }
    if data.len() >= 12 && &data[4..8] == b"ftyp" {
        return Some(("mp4", "video/mp4", true));
    }
    if data.len() >= 4 && data[0..4] == [0x1A, 0x45, 0xDF, 0xA3] {
        return Some(("webm", "video/webm", true));
    }
    None
}

async fn health(State(state): State<AppState>) -> impl IntoResponse {
    Json(serde_json::json!({
        "ok": true,
        "service": "tg-sync-server",
        "version": env!("CARGO_PKG_VERSION"),
        "profiles": state.db.count_profiles(),
        "ws_clients": state.ws_clients.load(Ordering::Relaxed),
        "uptime_sec": state.started_at.elapsed().as_secs(),
    }))
}

async fn get_profile(State(state): State<AppState>, Path(tg_user_id): Path<i64>) -> Response {
    match state.db.get_profile(tg_user_id) {
        Some(p) => (StatusCode::OK, Json(p)).into_response(),
        None => (
            StatusCode::NOT_FOUND,
            Json(serde_json::json!({ "error": "profile_not_found" })),
        )
            .into_response(),
    }
}

async fn batch_profiles(
    State(state): State<AppState>,
    Json(req): Json<BatchRequest>,
) -> impl IntoResponse {
    let profiles = state.db.get_profiles_batch(&req.ids);
    Json(serde_json::json!({ "profiles": profiles }))
}

async fn put_profile(
    State(state): State<AppState>,
    Path(tg_user_id): Path<i64>,
    Json(req): Json<SignedProfileUpdate>,
) -> Response {
    if req.profile_json.len() > 64 * 1024 {
        return (
            StatusCode::PAYLOAD_TOO_LARGE,
            Json(serde_json::json!({ "error": "profile_too_large" })),
        )
            .into_response();
    }

    let signed_msg = format!("{}:{}:{}", tg_user_id, req.timestamp, req.profile_json);
    if let Err(e) = verify_ed25519(&req.pubkey_b64, &req.signature_b64, signed_msg.as_bytes()) {
        return (
            StatusCode::UNAUTHORIZED,
            Json(serde_json::json!({ "error": e })),
        )
            .into_response();
    }

    let parsed: UserCustomization = match serde_json::from_str(&req.profile_json) {
        Ok(p) => p,
        Err(_) => {
            return (
                StatusCode::BAD_REQUEST,
                Json(serde_json::json!({ "error": "invalid_profile_json" })),
            )
                .into_response();
        }
    };

    let clean = sanitize_profile(parsed, tg_user_id, &req.pubkey_b64, req.timestamp);
    match state.db.upsert_profile(&clean, &req.pubkey_b64, req.timestamp) {
        Ok(()) => {
            let stored = state.db.get_profile(tg_user_id).unwrap_or(clean);
            let event = serde_json::json!({
                "type": "profile_updated",
                "profile": stored,
            })
            .to_string();
            let _ = state.tx.send(event);
            (StatusCode::OK, Json(serde_json::json!({ "ok": true, "profile": stored }))).into_response()
        }
        Err("forbidden_wrong_owner_key") => (
            StatusCode::FORBIDDEN,
            Json(serde_json::json!({ "error": "forbidden_wrong_owner_key" })),
        )
            .into_response(),
        Err("stale_timestamp") => (
            StatusCode::CONFLICT,
            Json(serde_json::json!({ "error": "stale_timestamp" })),
        )
            .into_response(),
        Err(e) => (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(serde_json::json!({ "error": e })),
        )
            .into_response(),
    }
}

async fn delete_profile(
    State(state): State<AppState>,
    Path(tg_user_id): Path<i64>,
    Json(req): Json<SignedDelete>,
) -> Response {
    let signed_msg = format!("DELETE:{}:{}", tg_user_id, req.timestamp);
    if let Err(e) = verify_ed25519(&req.pubkey_b64, &req.signature_b64, signed_msg.as_bytes()) {
        return (
            StatusCode::UNAUTHORIZED,
            Json(serde_json::json!({ "error": e })),
        )
            .into_response();
    }
    match state.db.delete_profile(tg_user_id, &req.pubkey_b64) {
        Ok(deleted) => {
            if deleted {
                let _ = state.tx.send(
                    serde_json::json!({ "type": "profile_deleted", "tg_user_id": tg_user_id })
                        .to_string(),
                );
            }
            (StatusCode::OK, Json(serde_json::json!({ "ok": true, "deleted": deleted }))).into_response()
        }
        Err(e) => (
            StatusCode::FORBIDDEN,
            Json(serde_json::json!({ "error": e })),
        )
            .into_response(),
    }
}

async fn save_media_bytes(state: &AppState, content_type_hint: &str, data: &[u8]) -> Response {
    if data.is_empty() {
        return (
            StatusCode::BAD_REQUEST,
            Json(serde_json::json!({ "error": "empty_media" })),
        )
            .into_response();
    }
    if data.len() > MAX_MEDIA_BYTES {
        return (
            StatusCode::PAYLOAD_TOO_LARGE,
            Json(serde_json::json!({ "error": "media_exceeds_16mb" })),
        )
            .into_response();
    }
    let Some((ext, real_ct, is_animated)) = extension_for_media(content_type_hint, data) else {
        return (
            StatusCode::UNSUPPORTED_MEDIA_TYPE,
            Json(serde_json::json!({ "error": "unsupported_media_format" })),
        )
            .into_response();
    };

    let sha256 = hex::encode(Sha256::digest(data));
    let filename = format!("{}.{}", sha256, ext);
    let path = state.media_dir.join(&filename);
    if !path.exists() {
        if tokio::fs::write(&path, data).await.is_err() {
            return (
                StatusCode::INTERNAL_SERVER_ERROR,
                Json(serde_json::json!({ "error": "disk_write_failed" })),
            )
                .into_response();
        }
    }
    state
        .db
        .record_media(&filename, &sha256, real_ct, data.len() as i64, Utc::now().timestamp());

    (
        StatusCode::OK,
        Json(MediaUploadResponse {
            url: format!("/v1/media/{}", filename),
            sha256,
            content_type: real_ct.to_string(),
            size: data.len(),
            is_animated,
        }),
    )
        .into_response()
}

async fn upload_media(
    State(state): State<AppState>,
    headers: HeaderMap,
    mut multipart: Multipart,
) -> Response {
    let ct_hint = headers
        .get(header::CONTENT_TYPE)
        .and_then(|v| v.to_str().ok())
        .unwrap_or("");
    while let Ok(Some(field)) = multipart.next_field().await {
        if field.name() == Some("file") || field.content_type().is_some() {
            let field_ct = field.content_type().unwrap_or(ct_hint).to_string();
            let bytes = match field.bytes().await {
                Ok(b) => b,
                Err(_) => {
                    return (
                        StatusCode::BAD_REQUEST,
                        Json(serde_json::json!({ "error": "invalid_multipart_bytes" })),
                    )
                        .into_response();
                }
            };
            return save_media_bytes(&state, &field_ct, &bytes).await;
        }
    }
    (
        StatusCode::BAD_REQUEST,
        Json(serde_json::json!({ "error": "missing_file_field" })),
    )
        .into_response()
}

async fn upload_media_raw(
    State(state): State<AppState>,
    headers: HeaderMap,
    body: Bytes,
) -> Response {
    let ct = headers
        .get(header::CONTENT_TYPE)
        .and_then(|v| v.to_str().ok())
        .unwrap_or("");
    save_media_bytes(&state, ct, &body).await
}

async fn serve_media(State(state): State<AppState>, Path(filename): Path<String>) -> Response {
    // Strictly prevent path traversal
    if filename.contains('/')
        || filename.contains('\\')
        || filename.contains("..")
        || !filename
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || c == '.')
    {
        return StatusCode::BAD_REQUEST.into_response();
    }
    let path = state.media_dir.join(&filename);
    match tokio::fs::read(&path).await {
        Ok(bytes) => {
            let ct = state
                .db
                .get_media_content_type(&filename)
                .unwrap_or_else(|| "application/octet-stream".to_string());
            (
                StatusCode::OK,
                [
                    (header::CONTENT_TYPE, ct),
                    (
                        header::CACHE_CONTROL,
                        "public, max-age=31536000, immutable".to_string(),
                    ),
                ],
                bytes,
            )
                .into_response()
        }
        Err(_) => StatusCode::NOT_FOUND.into_response(),
    }
}

async fn list_themes(
    State(state): State<AppState>,
    Query(q): Query<ThemeQuery>,
) -> impl IntoResponse {
    let themes = state.db.list_community_themes(q.limit.unwrap_or(50));
    Json(serde_json::json!({ "themes": themes }))
}

async fn publish_theme(
    State(state): State<AppState>,
    Json(req): Json<CommunityThemeUpload>,
) -> Response {
    let msg = format!("THEME:{}:{}:{}", req.author_tg_id, req.timestamp, req.name);
    if let Err(e) = verify_ed25519(&req.pubkey_b64, &req.signature_b64, msg.as_bytes()) {
        return (
            StatusCode::UNAUTHORIZED,
            Json(serde_json::json!({ "error": e })),
        )
            .into_response();
    }
    let t = CommunityTheme {
        id: Uuid::new_v4().to_string(),
        author_tg_id: req.author_tg_id,
        author_name: req.author_name.chars().take(64).collect(),
        name: req.name.chars().take(64).collect(),
        description: req.description.chars().take(240).collect(),
        layout_mode: if req.layout_mode == "revolver" {
            "revolver".into()
        } else {
            "classic".into()
        },
        preview_url: sanitize_url(&req.preview_url),
        theme_json: req.theme_json,
        downloads: 0,
        created_at: Utc::now().timestamp(),
    };
    match state.db.insert_community_theme(&t) {
        Ok(()) => (StatusCode::CREATED, Json(t)).into_response(),
        Err(e) => (
            StatusCode::INTERNAL_SERVER_ERROR,
            Json(serde_json::json!({ "error": e })),
        )
            .into_response(),
    }
}

async fn download_theme_count(State(state): State<AppState>, Path(id): Path<String>) -> impl IntoResponse {
    state.db.bump_theme_downloads(&id);
    Json(serde_json::json!({ "ok": true }))
}

async fn ws_handler(ws: WebSocketUpgrade, State(state): State<AppState>) -> impl IntoResponse {
    ws.on_upgrade(move |socket| handle_ws(socket, state))
}

async fn handle_ws(socket: WebSocket, state: AppState) {
    state.ws_clients.fetch_add(1, Ordering::Relaxed);
    let (mut sender, mut receiver) = socket.split();
    let mut rx = state.tx.subscribe();
    let mut filter: Option<HashSet<i64>> = None;

    let _ = sender
        .send(Message::Text(
            serde_json::json!({ "type": "welcome", "version": env!("CARGO_PKG_VERSION") })
                .to_string()
                .into(),
        ))
        .await;

    loop {
        tokio::select! {
            evt = rx.recv() => {
                let Ok(text) = evt else { break; };
                if let Some(ref ids) = filter {
                    if let Ok(v) = serde_json::from_str::<serde_json::Value>(&text) {
                        let uid = v.pointer("/profile/tg_user_id").and_then(|x| x.as_i64())
                            .or_else(|| v.get("tg_user_id").and_then(|x| x.as_i64()));
                        if let Some(id) = uid {
                            if !ids.contains(&id) {
                                continue;
                            }
                        }
                    }
                }
                if sender.send(Message::Text(text.into())).await.is_err() {
                    break;
                }
            }
            msg = receiver.next() => {
                match msg {
                    Some(Ok(Message::Text(t))) => {
                        if let Ok(v) = serde_json::from_str::<serde_json::Value>(&t) {
                            match v.get("type").and_then(|x| x.as_str()) {
                                Some("subscribe") => {
                                    if let Some(arr) = v.get("ids").and_then(|x| x.as_array()) {
                                        if arr.is_empty() {
                                            filter = None;
                                        } else {
                                            filter = Some(arr.iter().filter_map(|x| x.as_i64()).collect());
                                        }
                                    }
                                }
                                Some("ping") => {
                                    let _ = sender.send(Message::Text(r#"{"type":"pong"}"#.into())).await;
                                }
                                _ => {}
                            }
                        }
                    }
                    Some(Ok(Message::Ping(p))) => {
                        let _ = sender.send(Message::Pong(p)).await;
                    }
                    Some(Ok(Message::Close(_))) | None | Some(Err(_)) => break,
                    _ => {}
                }
            }
        }
    }

    state.ws_clients.fetch_sub(1, Ordering::Relaxed);
}

fn build_router(state: AppState) -> Router {
    let cors = CorsLayer::new()
        .allow_origin(Any)
        .allow_methods(Any)
        .allow_headers(Any);
    Router::new()
        .route("/health", get(health))
        .route("/v1/profiles/{id}", get(get_profile).put(put_profile).delete(delete_profile))
        .route("/v1/profiles/batch", post(batch_profiles))
        .route("/v1/media", post(upload_media))
        .route("/v1/media/raw", post(upload_media_raw))
        .route("/v1/media/{filename}", get(serve_media))
        .route("/v1/themes/community", get(list_themes).post(publish_theme))
        .route("/v1/themes/community/{id}/use", post(download_theme_count))
        .route("/v1/ws", get(ws_handler))
        .layer(DefaultBodyLimit::max(MAX_MEDIA_BYTES + 1024 * 1024))
        .layer(cors)
        .with_state(state)
}

#[tokio::main]
async fn main() {
    tracing_subscriber::fmt()
        .with_env_filter(
            tracing_subscriber::EnvFilter::try_from_default_env()
                .unwrap_or_else(|_| "info".into()),
        )
        .init();

    let data_dir = PathBuf::from(
        std::env::var("SYNC_DATA_DIR").unwrap_or_else(|_| "./sync_data".to_string()),
    );
    let media_dir = data_dir.join("media");
    std::fs::create_dir_all(&media_dir).expect("create media_dir");

    let db = Database::open(&data_dir.join("sync.db")).expect("open sqlite db");
    let (tx, _) = broadcast::channel(1024);

    let state = AppState {
        db,
        media_dir,
        tx,
        ws_clients: Arc::new(AtomicI64::new(0)),
        started_at: Instant::now(),
    };

    let bind_addr: SocketAddr = std::env::var("SYNC_BIND")
        .unwrap_or_else(|_| "127.0.0.1:8787".to_string())
        .parse()
        .expect("invalid SYNC_BIND address");

    let listener = tokio::net::TcpListener::bind(bind_addr)
        .await
        .expect("bind sync-server");
    tracing::info!("tg-sync-server listening on http://{}", bind_addr);
    axum::serve(listener, build_router(state)).await.expect("serve");
}

#[cfg(test)]
mod tests {
    use super::*;
    use ed25519_dalek::{Signer, SigningKey};
    use tokio::net::TcpListener;

    #[test]
    fn test_ed25519_and_magic_bytes() {
        let sk = SigningKey::from_bytes(&[7u8; 32]);
        let pk_b64 = B64.encode(sk.verifying_key().to_bytes());
        let msg = b"12345:100:{\"bio_text\":\"hello\"}";
        let sig_b64 = B64.encode(sk.sign(msg).to_bytes());
        assert!(verify_ed25519(&pk_b64, &sig_b64, msg).is_ok());
        assert!(verify_ed25519(&pk_b64, &sig_b64, b"tampered").is_err());

        let png = b"\x89PNG\r\n\x1a\nfake";
        assert_eq!(extension_for_media("image/png", png), Some(("png", "image/png", false)));
        let gif = b"GIF89a\x01\x00";
        assert_eq!(extension_for_media("image/gif", gif), Some(("gif", "image/gif", true)));
        assert_eq!(extension_for_media("text/html", b"<html>"), None);
    }

    #[tokio::test]
    async fn test_db_ownership_enforcement() {
        let tmp = std::env::temp_dir().join(format!("tg_sync_test_{}.db", Uuid::new_v4()));
        let db = Database::open(&tmp).unwrap();
        let p = UserCustomization {
            tg_user_id: 42,
            username: "ivan".into(),
            display_name: "Иван".into(),
            banner_url: "/v1/media/abc.gif".into(),
            banner_is_animated: true,
            profile_bg_url: "".into(),
            profile_bg_color: "#1b1c2e".into(),
            profile_bg_gradient_end: "#2f2240".into(),
            profile_bg_opacity: 0.8,
            profile_bg_blur: 20.0,
            name_color: "#ffffff".into(),
            status_emoji: "🥀".into(),
            status_image_url: "".into(),
            avatar_ring_color: "#ff85c0".into(),
            avatar_ring_style: "spin".into(),
            avatar_frame_preset: "orbit".into(),
            avatar_frame_url: "".into(),
            bio_text: "Sometimes I give myself the creeps.".into(),
            bio_font: "serif".into(),
            bio_color: "#f0f2ff".into(),
            track_title: "Be Quiet and Drive".into(),
            track_artist: "deftones".into(),
            track_url: "".into(),
            custom_badge_text: "баланс: 7.4 gram".into(),
            custom_badge_color: "#8b92a8".into(),
            theme_json: serde_json::json!({ "bubbleOpacity": 0.0 }),
            pubkey_b64: "pk1".into(),
            verified: false,
            updated_at: 10,
        };
        assert!(db.upsert_profile(&p, "pk1", 10).is_ok());
        assert_eq!(db.upsert_profile(&p, "pk2", 11), Err("forbidden_wrong_owner_key"));
        assert_eq!(db.upsert_profile(&p, "pk1", 5), Err("stale_timestamp"));
        assert_eq!(db.get_profile(42).unwrap().custom_badge_text, "баланс: 7.4 gram");
        let _ = std::fs::remove_file(tmp);
    }

    #[tokio::test]
    async fn test_live_router_bind() {
        let tmp = std::env::temp_dir().join(format!("tg_sync_srv_{}", Uuid::new_v4()));
        std::fs::create_dir_all(tmp.join("media")).unwrap();
        let db = Database::open(&tmp.join("sync.db")).unwrap();
        let (tx, _) = broadcast::channel(32);
        let state = AppState {
            db,
            media_dir: tmp.join("media"),
            tx,
            ws_clients: Arc::new(AtomicI64::new(0)),
            started_at: Instant::now(),
        };
        let listener = TcpListener::bind("127.0.0.1:0").await.unwrap();
        let addr = listener.local_addr().unwrap();
        tokio::spawn(async move {
            let _ = axum::serve(listener, build_router(state)).await;
        });
        assert!(addr.port() > 0);
        let _ = std::fs::remove_dir_all(tmp);
    }
}
