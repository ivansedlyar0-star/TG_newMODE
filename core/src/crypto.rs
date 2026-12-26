use base64::{engine::general_purpose::STANDARD as B64, Engine};
use ed25519_dalek::{Signer, SigningKey};
use rand::rngs::OsRng;
use std::fs;
use std::path::Path;

pub struct DeviceIdentity {
    signing_key: SigningKey,
    pubkey_b64: String,
}

impl DeviceIdentity {
    pub fn load_or_create(data_dir: &Path) -> Result<Self, std::io::Error> {
        fs::create_dir_all(data_dir)?;
        let key_path = data_dir.join("device_key.ed25519");
        let secret_bytes: [u8; 32] = if key_path.exists() {
            let raw = fs::read(&key_path)?;
            if raw.len() == 32 {
                let mut arr = [0u8; 32];
                arr.copy_from_slice(&raw);
                arr
            } else {
                let key = SigningKey::generate(&mut OsRng);
                let bytes = key.to_bytes();
                fs::write(&key_path, bytes)?;
                bytes
            }
        } else {
            let key = SigningKey::generate(&mut OsRng);
            let bytes = key.to_bytes();
            fs::write(&key_path, bytes)?;
            #[cfg(unix)]
            {
                use std::os::unix::fs::PermissionsExt;
                let _ = fs::set_permissions(&key_path, fs::Permissions::from_mode(0o600));
            }
            bytes
        };

        let signing_key = SigningKey::from_bytes(&secret_bytes);
        let pubkey_b64 = B64.encode(signing_key.verifying_key().to_bytes());
        Ok(Self {
            signing_key,
            pubkey_b64,
        })
    }

    pub fn pubkey_b64(&self) -> &str {
        &self.pubkey_b64
    }

    pub fn sign_b64(&self, message: &[u8]) -> String {
        let sig = self.signing_key.sign(message);
        B64.encode(sig.to_bytes())
    }
}
