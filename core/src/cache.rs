use std::fs;
use std::path::{Path, PathBuf};
use std::time::SystemTime;

const DEFAULT_MAX_CACHE_BYTES: u64 = 128 * 1024 * 1024; // 128 MB bounded cache

pub struct MediaCache {
    dir: PathBuf,
    max_bytes: u64,
}

impl MediaCache {
    pub fn new(data_dir: &Path) -> Self {
        let dir = data_dir.join("media_cache");
        let _ = fs::create_dir_all(&dir);
        Self {
            dir,
            max_bytes: DEFAULT_MAX_CACHE_BYTES,
        }
    }

    pub fn avatar_path(&self, peer_id: i64) -> PathBuf {
        self.dir.join(format!("avatar_{}.jpg", peer_id))
    }

    pub fn msg_media_path(&self, chat_id: i64, msg_id: i32, ext: &str) -> PathBuf {
        self.dir.join(format!("msg_{}_{}.{}", chat_id, msg_id, ext))
    }

    pub fn existing_non_empty(&self, path: &Path) -> Option<String> {
        let meta = fs::metadata(path).ok()?;
        if meta.len() > 0 {
            Some(path.to_string_lossy().into_owned())
        } else {
            None
        }
    }

    /// Prune oldest files if total cache size exceeds max_bytes.
    pub fn prune_if_needed(&self) {
        let Ok(entries) = fs::read_dir(&self.dir) else {
            return;
        };
        let mut files: Vec<(PathBuf, u64, SystemTime)> = Vec::new();
        let mut total: u64 = 0;
        for entry in entries.flatten() {
            if let Ok(meta) = entry.metadata() {
                if meta.is_file() {
                    let sz = meta.len();
                    total += sz;
                    let mtime = meta.modified().unwrap_or(SystemTime::UNIX_EPOCH);
                    files.push((entry.path(), sz, mtime));
                }
            }
        }
        if total <= self.max_bytes {
            return;
        }
        files.sort_by_key(|f| f.2);
        let target = (self.max_bytes * 3) / 4;
        for (path, sz, _) in files {
            if total <= target {
                break;
            }
            if fs::remove_file(&path).is_ok() {
                total = total.saturating_sub(sz);
            }
        }
    }
}
