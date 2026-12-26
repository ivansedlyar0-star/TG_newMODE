use rusqlite::{params, Connection, OptionalExtension};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::path::Path;
use std::sync::{Arc, Mutex};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UserCustomization {
    pub tg_user_id: i64,
    #[serde(default)]
    pub username: String,
    #[serde(default)]
    pub display_name: String,
    // Profile banner & background (replaces default Telegram blue!)
    #[serde(default)]
    pub banner_url: String,
    #[serde(default)]
    pub banner_is_animated: bool,
    #[serde(default)]
    pub profile_bg_url: String,
    #[serde(default)]
    pub profile_bg_color: String,
    #[serde(default)]
    pub profile_bg_gradient_end: String,
    #[serde(default = "default_opacity")]
    pub profile_bg_opacity: f64,
    #[serde(default = "default_blur")]
    pub profile_bg_blur: f64,
    // Typography & identity decorations
    #[serde(default)]
    pub name_color: String,
    #[serde(default)]
    pub status_emoji: String,
    #[serde(default)]
    pub status_image_url: String,
    #[serde(default)]
    pub avatar_ring_color: String,
    #[serde(default)]
    pub avatar_ring_style: String, // "none" | "solid" | "glow" | "spin"
    #[serde(default)]
    pub avatar_frame_preset: String, // "none" | "corners" | "orbit" | "cyber" | "aurora" | "halo" | "crystal"
    #[serde(default)]
    pub avatar_frame_url: String,
    #[serde(default)]
    pub bio_text: String,
    #[serde(default)]
    pub bio_font: String,
    #[serde(default)]
    pub bio_color: String,
    // Now playing / favorite track pill
    #[serde(default)]
    pub track_title: String,
    #[serde(default)]
    pub track_artist: String,
    #[serde(default)]
    pub track_url: String,
    // Custom pill badge (e.g. "баланс: 7.4 gram")
    #[serde(default)]
    pub custom_badge_text: String,
    #[serde(default)]
    pub custom_badge_color: String,
    // Full chat theme pack shared with other mod users
    #[serde(default)]
    pub theme_json: serde_json::Value,
    // Ownership & ordering
    #[serde(default)]
    pub pubkey_b64: String,
    #[serde(default)]
    pub verified: bool,
    #[serde(default)]
    pub updated_at: i64,
}

fn default_opacity() -> f64 {
    0.72
}

fn default_blur() -> f64 {
    24.0
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CommunityTheme {
    pub id: String,
    pub author_tg_id: i64,
    pub author_name: String,
    pub name: String,
    pub description: String,
    pub layout_mode: String,
    pub preview_url: String,
    pub theme_json: serde_json::Value,
    pub downloads: i64,
    pub created_at: i64,
}

#[derive(Clone)]
pub struct Database {
    conn: Arc<Mutex<Connection>>,
}

impl Database {
    pub fn open(path: &Path) -> Result<Self, rusqlite::Error> {
        let conn = Connection::open(path)?;
        conn.execute_batch(
            "PRAGMA journal_mode=WAL;
             PRAGMA synchronous=NORMAL;
             PRAGMA foreign_keys=ON;

             CREATE TABLE IF NOT EXISTS profiles (
                 tg_user_id INTEGER PRIMARY KEY,
                 pubkey_b64 TEXT NOT NULL,
                 verified INTEGER NOT NULL DEFAULT 0,
                 updated_at INTEGER NOT NULL,
                 payload_json TEXT NOT NULL
             );

             CREATE INDEX IF NOT EXISTS idx_profiles_updated ON profiles(updated_at DESC);

             CREATE TABLE IF NOT EXISTS challenges (
                 tg_user_id INTEGER PRIMARY KEY,
                 pubkey_b64 TEXT NOT NULL,
                 code TEXT NOT NULL,
                 expires_at INTEGER NOT NULL
             );

             CREATE TABLE IF NOT EXISTS community_themes (
                 id TEXT PRIMARY KEY,
                 author_tg_id INTEGER NOT NULL,
                 author_name TEXT NOT NULL,
                 name TEXT NOT NULL,
                 description TEXT NOT NULL DEFAULT '',
                 layout_mode TEXT NOT NULL DEFAULT 'classic',
                 preview_url TEXT NOT NULL DEFAULT '',
                 theme_json TEXT NOT NULL,
                 downloads INTEGER NOT NULL DEFAULT 0,
                 created_at INTEGER NOT NULL
             );

             CREATE TABLE IF NOT EXISTS media_meta (
                 filename TEXT PRIMARY KEY,
                 sha256 TEXT NOT NULL,
                 content_type TEXT NOT NULL,
                 size_bytes INTEGER NOT NULL,
                 created_at INTEGER NOT NULL
             );",
        )?;
        Ok(Self {
            conn: Arc::new(Mutex::new(conn)),
        })
    }

    pub fn count_profiles(&self) -> i64 {
        let conn = self.conn.lock().unwrap();
        conn.query_row("SELECT COUNT(*) FROM profiles", [], |r| r.get(0))
            .unwrap_or(0)
    }

    pub fn get_profile(&self, tg_user_id: i64) -> Option<UserCustomization> {
        let conn = self.conn.lock().unwrap();
        let row: Option<(String, String, i64, i64)> = conn
            .query_row(
                "SELECT payload_json, pubkey_b64, verified, updated_at FROM profiles WHERE tg_user_id = ?1",
                params![tg_user_id],
                |r| Ok((r.get(0)?, r.get(1)?, r.get(2)?, r.get(3)?)),
            )
            .optional()
            .ok()?;

        row.and_then(|(json, pubkey, verified, updated_at)| {
            let mut p: UserCustomization = serde_json::from_str(&json).ok()?;
            p.tg_user_id = tg_user_id;
            p.pubkey_b64 = pubkey;
            p.verified = verified != 0;
            p.updated_at = updated_at;
            Some(p)
        })
    }

    pub fn get_profiles_batch(&self, ids: &[i64]) -> HashMap<String, UserCustomization> {
        let mut out = HashMap::new();
        if ids.is_empty() {
            return out;
        }
        let conn = self.conn.lock().unwrap();
        let mut stmt = match conn.prepare(
            "SELECT payload_json, pubkey_b64, verified, updated_at FROM profiles WHERE tg_user_id = ?1",
        ) {
            Ok(s) => s,
            Err(_) => return out,
        };
        for &id in ids.iter().take(500) {
            if let Ok(Some((json, pubkey, verified, updated_at))) = stmt
                .query_row(params![id], |r| {
                    Ok((
                        r.get::<_, String>(0)?,
                        r.get::<_, String>(1)?,
                        r.get::<_, i64>(2)?,
                        r.get::<_, i64>(3)?,
                    ))
                })
                .optional()
            {
                if let Ok(mut p) = serde_json::from_str::<UserCustomization>(&json) {
                    p.tg_user_id = id;
                    p.pubkey_b64 = pubkey;
                    p.verified = verified != 0;
                    p.updated_at = updated_at;
                    out.insert(id.to_string(), p);
                }
            }
        }
        out
    }

    pub fn upsert_profile(
        &self,
        profile: &UserCustomization,
        pubkey_b64: &str,
        updated_at: i64,
    ) -> Result<(), &'static str> {
        let conn = self.conn.lock().unwrap();
        let existing: Option<(String, i64)> = conn
            .query_row(
                "SELECT pubkey_b64, updated_at FROM profiles WHERE tg_user_id = ?1",
                params![profile.tg_user_id],
                |r| Ok((r.get(0)?, r.get(1)?)),
            )
            .optional()
            .map_err(|_| "db_error")?;

        if let Some((owner_pk, last_ts)) = existing {
            if owner_pk != pubkey_b64 {
                return Err("forbidden_wrong_owner_key");
            }
            if updated_at < last_ts {
                return Err("stale_timestamp");
            }
        }

        let json = serde_json::to_string(profile).map_err(|_| "serialize_error")?;
        conn.execute(
            "INSERT INTO profiles (tg_user_id, pubkey_b64, verified, updated_at, payload_json)
             VALUES (?1, ?2, COALESCE((SELECT verified FROM profiles WHERE tg_user_id = ?1), 0), ?3, ?4)
             ON CONFLICT(tg_user_id) DO UPDATE SET
                 updated_at = excluded.updated_at,
                 payload_json = excluded.payload_json",
            params![profile.tg_user_id, pubkey_b64, updated_at, json],
        )
        .map_err(|_| "db_write_error")?;
        Ok(())
    }

    pub fn delete_profile(&self, tg_user_id: i64, pubkey_b64: &str) -> Result<bool, &'static str> {
        let conn = self.conn.lock().unwrap();
        let owner: Option<String> = conn
            .query_row(
                "SELECT pubkey_b64 FROM profiles WHERE tg_user_id = ?1",
                params![tg_user_id],
                |r| r.get(0),
            )
            .optional()
            .map_err(|_| "db_error")?;
        match owner {
            None => Ok(false),
            Some(pk) if pk != pubkey_b64 => Err("forbidden_wrong_owner_key"),
            Some(_) => {
                conn.execute("DELETE FROM profiles WHERE tg_user_id = ?1", params![tg_user_id])
                    .map_err(|_| "db_error")?;
                Ok(true)
            }
        }
    }

    pub fn record_media(&self, filename: &str, sha256: &str, content_type: &str, size: i64, ts: i64) {
        let conn = self.conn.lock().unwrap();
        let _ = conn.execute(
            "INSERT OR IGNORE INTO media_meta (filename, sha256, content_type, size_bytes, created_at)
             VALUES (?1, ?2, ?3, ?4, ?5)",
            params![filename, sha256, content_type, size, ts],
        );
    }

    pub fn get_media_content_type(&self, filename: &str) -> Option<String> {
        let conn = self.conn.lock().unwrap();
        conn.query_row(
            "SELECT content_type FROM media_meta WHERE filename = ?1",
            params![filename],
            |r| r.get(0),
        )
        .optional()
        .ok()
        .flatten()
    }

    pub fn list_community_themes(&self, limit: i64) -> Vec<CommunityTheme> {
        let conn = self.conn.lock().unwrap();
        let mut stmt = match conn.prepare(
            "SELECT id, author_tg_id, author_name, name, description, layout_mode, preview_url, theme_json, downloads, created_at
             FROM community_themes ORDER BY downloads DESC, created_at DESC LIMIT ?1",
        ) {
            Ok(s) => s,
            Err(_) => return vec![],
        };
        stmt.query_map(params![limit.clamp(1, 100)], |r| {
            let tj: String = r.get(7)?;
            Ok(CommunityTheme {
                id: r.get(0)?,
                author_tg_id: r.get(1)?,
                author_name: r.get(2)?,
                name: r.get(3)?,
                description: r.get(4)?,
                layout_mode: r.get(5)?,
                preview_url: r.get(6)?,
                theme_json: serde_json::from_str(&tj).unwrap_or(serde_json::json!({})),
                downloads: r.get(8)?,
                created_at: r.get(9)?,
            })
        })
        .map(|it| it.filter_map(Result::ok).collect())
        .unwrap_or_default()
    }

    pub fn insert_community_theme(&self, t: &CommunityTheme) -> Result<(), &'static str> {
        let conn = self.conn.lock().unwrap();
        let tj = serde_json::to_string(&t.theme_json).map_err(|_| "serialize_error")?;
        conn.execute(
            "INSERT INTO community_themes (id, author_tg_id, author_name, name, description, layout_mode, preview_url, theme_json, downloads, created_at)
             VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, 0, ?9)",
            params![t.id, t.author_tg_id, t.author_name, t.name, t.description, t.layout_mode, t.preview_url, tj, t.created_at],
        )
        .map_err(|_| "db_write_error")?;
        Ok(())
    }

    pub fn bump_theme_downloads(&self, id: &str) {
        let conn = self.conn.lock().unwrap();
        let _ = conn.execute(
            "UPDATE community_themes SET downloads = downloads + 1 WHERE id = ?1",
            params![id],
        );
    }
}
