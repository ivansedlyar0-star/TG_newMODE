mod cache;
mod crypto;
mod protocol;
mod telegram;

use crypto::DeviceIdentity;
use protocol::{Command, Event};
use std::ffi::{CStr, CString};
use std::os::raw::{c_char, c_void};
use std::path::PathBuf;
use std::sync::Arc;
use tokio::sync::mpsc;

pub type TgCoreEventCb = extern "C" fn(json_event: *const c_char, user_data: *mut c_void);

#[derive(Clone)]
pub struct EventSink {
    cb: TgCoreEventCb,
    user_data: usize, // stored as usize for Send+Sync; caller guarantees lifetime until tgcore_destroy
}

impl EventSink {
    pub fn emit(&self, event: Event) {
        if let Ok(json) = serde_json::to_string(&event) {
            if let Ok(cstr) = CString::new(json) {
                (self.cb)(cstr.as_ptr(), self.user_data as *mut c_void);
            }
        }
    }
}

pub struct TgCoreHandle {
    tx: mpsc::UnboundedSender<Command>,
    identity: Arc<DeviceIdentity>,
    _worker: Option<std::thread::JoinHandle<()>>,
}

#[unsafe(no_mangle)]
pub extern "C" fn tgcore_version() -> i32 {
    1
}

#[unsafe(no_mangle)]
pub extern "C" fn tgcore_create(
    data_dir: *const c_char,
    cb: Option<TgCoreEventCb>,
    user_data: *mut c_void,
) -> *mut TgCoreHandle {
    if data_dir.is_null() {
        return std::ptr::null_mut();
    }
    let dir_str = unsafe { CStr::from_ptr(data_dir) }
        .to_string_lossy()
        .into_owned();
    let dir = PathBuf::from(dir_str);
    let _ = std::fs::create_dir_all(&dir);

    let identity = match DeviceIdentity::load_or_create(&dir) {
        Ok(id) => Arc::new(id),
        Err(_) => return std::ptr::null_mut(),
    };

    let (tx, rx) = mpsc::unbounded_channel::<Command>();
    let sink = cb.map(|f| EventSink {
        cb: f,
        user_data: user_data as usize,
    });

    let worker = std::thread::Builder::new()
        .name("tgcore-mtproto".to_string())
        .spawn(move || {
            let rt = tokio::runtime::Builder::new_multi_thread()
                .worker_threads(2)
                .enable_all()
                .build()
                .expect("tokio runtime");
            rt.block_on(async move {
                telegram::run_engine(dir, rx, sink).await;
            });
        })
        .ok();

    Box::into_raw(Box::new(TgCoreHandle {
        tx,
        identity,
        _worker: worker,
    }))
}

#[unsafe(no_mangle)]
pub extern "C" fn tgcore_destroy(handle: *mut TgCoreHandle) {
    if handle.is_null() {
        return;
    }
    let mut boxed = unsafe { Box::from_raw(handle) };
    // Closing sender stops run_engine loop gracefully
    drop(boxed.tx);
    if let Some(t) = boxed._worker.take() {
        let _ = t.join();
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn tgcore_send_command(handle: *mut TgCoreHandle, json_command: *const c_char) {
    if handle.is_null() || json_command.is_null() {
        return;
    }
    let h = unsafe { &*handle };
    let cmd_str = unsafe { CStr::from_ptr(json_command) }.to_string_lossy();
    if let Ok(cmd) = serde_json::from_str::<Command>(&cmd_str) {
        let _ = h.tx.send(cmd);
    }
}

#[unsafe(no_mangle)]
pub extern "C" fn tgcore_get_pubkey(handle: *mut TgCoreHandle) -> *mut c_char {
    if handle.is_null() {
        return std::ptr::null_mut();
    }
    let h = unsafe { &*handle };
    CString::new(h.identity.pubkey_b64())
        .map(CString::into_raw)
        .unwrap_or(std::ptr::null_mut())
}

#[unsafe(no_mangle)]
pub extern "C" fn tgcore_sign_payload(
    handle: *mut TgCoreHandle,
    message_utf8: *const c_char,
) -> *mut c_char {
    if handle.is_null() || message_utf8.is_null() {
        return std::ptr::null_mut();
    }
    let h = unsafe { &*handle };
    let msg = unsafe { CStr::from_ptr(message_utf8) }.to_bytes();
    let sig = h.identity.sign_b64(msg);
    CString::new(sig)
        .map(CString::into_raw)
        .unwrap_or(std::ptr::null_mut())
}

#[unsafe(no_mangle)]
pub extern "C" fn tgcore_free_string(s: *mut c_char) {
    if !s.is_null() {
        unsafe {
            let _ = CString::from_raw(s);
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_device_identity_sign_roundtrip() {
        let dir = std::env::temp_dir().join(format!("tgcore_id_test_{}", std::process::id()));
        let id = DeviceIdentity::load_or_create(&dir).unwrap();
        let id2 = DeviceIdentity::load_or_create(&dir).unwrap();
        assert_eq!(id.pubkey_b64(), id2.pubkey_b64());
        let sig = id.sign_b64(b"hello custom profile");
        assert!(!sig.is_empty());
        let _ = std::fs::remove_dir_all(dir);
    }
}
