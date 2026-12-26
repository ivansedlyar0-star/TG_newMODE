#ifndef TGCORE_H
#define TGCORE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct TgCoreHandle TgCoreHandle;

/**
 * Callback invoked from tgcore's background worker thread with a NUL-terminated
 * UTF-8 JSON event payload. Callers must copy the string if needed asynchronously.
 */
typedef void (*tgcore_event_cb)(const char* json_event, void* user_data);

/** Return API version of libtgcore. */
int32_t tgcore_version(void);

/**
 * Create a new MTProto core handle using `data_dir` for the encrypted/local
 * SQLite Telegram session, Ed25519 sync-server identity key, and media LRU cache.
 */
TgCoreHandle* tgcore_create(const char* data_dir, tgcore_event_cb cb, void* user_data);

/** Gracefully stop background tasks and free the handle. */
void tgcore_destroy(TgCoreHandle* handle);

/**
 * Dispatch an asynchronous JSON command to tgcore.
 * Commands:
 *   - { "cmd": "init", "api_id": 12345, "api_hash": "..." }
 *   - { "cmd": "auth_phone", "phone": "+7..." }
 *   - { "cmd": "auth_code", "code": "12345" }
 *   - { "cmd": "auth_signup", "first_name": "...", "last_name": "..." }
 *   - { "cmd": "auth_password", "password": "..." }
 *   - { "cmd": "auth_qr_start" }
 *   - { "cmd": "auth_qr_cancel" }
 *   - { "cmd": "logout" }
 *   - { "cmd": "load_dialogs", "limit": 200 }
 *   - { "cmd": "load_folders" }
 *   - { "cmd": "load_history", "chat_id": 123, "limit": 50, "offset_id": 0 }
 *   - { "cmd": "send_message", "chat_id": 123, "text": "...", "reply_to": 0 }
 *   - { "cmd": "edit_message", "chat_id": 123, "msg_id": 456, "text": "..." }
 *   - { "cmd": "delete_messages", "chat_id": 123, "msg_ids": [456] }
 *   - { "cmd": "mark_read", "chat_id": 123, "max_id": 456 }
 *   - { "cmd": "search_chats", "query": "..." }
 *   - { "cmd": "get_user_profile", "user_id": 123 }
 *   - { "cmd": "download_avatar", "peer_id": 123 }
 *   - { "cmd": "download_media", "chat_id": 123, "msg_id": 456 }
 *   - { "cmd": "update_bio", "bio": "..." }
 */
void tgcore_send_command(TgCoreHandle* handle, const char* json_command);

/**
 * Returns the local Ed25519 public key (base64) used to authenticate
 * customization sync updates without ever sharing the Telegram session.
 * Free returned string with tgcore_free_string().
 */
char* tgcore_get_pubkey(TgCoreHandle* handle);

/**
 * Sign arbitrary UTF-8 payload with the local Ed25519 key (base64 signature).
 * Free returned string with tgcore_free_string().
 */
char* tgcore_sign_payload(TgCoreHandle* handle, const char* message_utf8);

/** Free a string returned by tgcore_* functions. */
void tgcore_free_string(char* s);

#ifdef __cplusplus
}
#endif

#endif /* TGCORE_H */
