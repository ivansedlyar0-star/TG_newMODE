#!/usr/bin/env python3
"""
End-to-end integration test for tg-sync-server:
1. Starts compiled release binary on an ephemeral port with temp SQLite DB
2. Uploads a fake animated GIF banner & verifies SHA-256 deduplicated serving
3. Verifies Ed25519 signed PUT profile by User A
4. Rejects unauthorized overwrite attempt from wrong key (User B trying to spoof User A)
5. Tests batch profile fetch (GET /v1/profiles/batch)
6. Tests real-time WebSocket broadcast when User A updates track/badge/theme!
"""
import base64
import json
import os
import shutil
import socket
import subprocess
import tempfile
import time
import urllib.error
import urllib.request
import hashlib
import struct

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.path.join(ROOT, "target", "release", "tg-sync-server")


def free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def http_json(url: str, method="GET", data=None, headers=None):
    hdrs = dict(headers or {})
    body = None
    if data is not None:
        if isinstance(data, (dict, list)):
            body = json.dumps(data).encode("utf-8")
            hdrs.setdefault("Content-Type", "application/json")
        else:
            body = data
    req = urllib.request.Request(url, data=body, headers=hdrs, method=method)
    try:
        with urllib.request.urlopen(req, timeout=5) as r:
            return r.status, json.loads(r.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8")
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {"raw": raw}


def ws_connect_and_recv(host: str, port: int, path: str, trigger_fn):
    sock = socket.create_connection((host, port), timeout=5)
    key = base64.b64encode(os.urandom(16)).decode("ascii")
    req = (
        f"GET {path} HTTP/1.1\r\n"
        f"Host: {host}:{port}\r\n"
        f"Upgrade: websocket\r\n"
        f"Connection: Upgrade\r\n"
        f"Sec-WebSocket-Key: {key}\r\n"
        f"Sec-WebSocket-Version: 13\r\n\r\n"
    )
    sock.sendall(req.encode("ascii"))
    buf = b""
    while b"\r\n\r\n" not in buf:
        buf += sock.recv(4096)
    header, buf = buf.split(b"\r\n\r\n", 1)
    assert b"101" in header, f"WS upgrade failed: {header!r}"

    def recv_frame():
        nonlocal buf
        while len(buf) < 2:
            buf += sock.recv(4096)
        b1 = buf[1] & 0x7F
        off = 2
        if b1 == 126:
            while len(buf) < 4:
                buf += sock.recv(4096)
            length = struct.unpack("!H", buf[2:4])[0]
            off = 4
        elif b1 == 127:
            while len(buf) < 10:
                buf += sock.recv(4096)
            length = struct.unpack("!Q", buf[2:10])[0]
            off = 10
        else:
            length = b1
        while len(buf) < off + length:
            buf += sock.recv(4096)
        payload = buf[off : off + length]
        buf = buf[off + length :]
        return json.loads(payload.decode("utf-8"))

    welcome = recv_frame()
    assert welcome["type"] == "welcome"
    trigger_fn()
    evt = recv_frame()
    sock.close()
    return evt


def main():
    if not os.path.exists(BIN):
        raise SystemExit(f"Binary not found: {BIN}")

    tmp = tempfile.mkdtemp(prefix="tg_sync_e2e_")
    port = free_port()
    base = f"http://127.0.0.1:{port}"
    env = dict(os.environ, SYNC_BIND=f"127.0.0.1:{port}", SYNC_DATA_DIR=tmp)
    proc = subprocess.Popen([BIN], env=env, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    try:
        for _ in range(30):
            try:
                st, body = http_json(f"{base}/health")
                if st == 200 and body.get("ok"):
                    break
            except Exception:
                time.sleep(0.1)
        else:
            raise RuntimeError("sync-server failed to start")

        # 1. Upload fake animated GIF banner
        gif_bytes = b"GIF89a\x01\x00\x01\x00\x80\x00\x00\xff\xff\xff\x00\x00\x00!\xf9\x04\x01\x00\x00\x00\x00,\x00\x00\x00\x00\x01\x00\x01\x00\x00\x02\x02D\x01\x00;"
        st, up = http_json(f"{base}/v1/media/raw", method="POST", data=gif_bytes, headers={"Content-Type": "image/gif"})
        assert st == 200, f"media upload failed: {st} {up}"
        assert up["is_animated"] is True
        media_url = up["url"]
        with urllib.request.urlopen(base + media_url, timeout=5) as r:
            assert r.read() == gif_bytes
            assert "immutable" in r.headers.get("Cache-Control", "")

        # 2. Reject HTML spoof upload
        st, _ = http_json(f"{base}/v1/media/raw", method="POST", data=b"<script>alert(1)</script>", headers={"Content-Type": "image/png"})
        assert st == 415, f"expected 415 for spoofed media, got {st}"

        # 3. Signed profile sync + spoof rejection (using pure Python or openssl/cryptography if present)
        try:
            from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
            has_crypto = True
        except ImportError:
            has_crypto = False

        if has_crypto:
            sk_a = Ed25519PrivateKey.generate()
            pk_a = base64.b64encode(sk_a.public_key().public_bytes_raw()).decode()
            sk_b = Ed25519PrivateKey.generate()
            pk_b = base64.b64encode(sk_b.public_key().public_bytes_raw()).decode()

            def sign_put(sk, pk, uid, ts, prof):
                pjson = json.dumps(prof, ensure_ascii=False, separators=(",", ":"))
                sig = base64.b64encode(sk.sign(f"{uid}:{ts}:{pjson}".encode("utf-8"))).decode()
                return http_json(f"{base}/v1/profiles/{uid}", method="PUT", data={
                    "pubkey_b64": pk,
                    "timestamp": ts,
                    "signature_b64": sig,
                    "profile_json": pjson,
                })

            prof_a = {
                "tg_user_id": 100500,
                "username": "ivan_mod",
                "display_name": "Иван Гойда",
                "banner_url": media_url,
                "banner_is_animated": True,
                "profile_bg_color": "#2B1E38",
                "track_title": "deftones-sl..",
                "custom_badge_text": "баланс:7.4 gram",
                "bio_text": "Sometimes I give myself the creeps.",
                "theme_json": {"bubbleInOpacity": 0.0, "layoutMode": "revolver"},
            }

            def trigger():
                st_a, res_a = sign_put(sk_a, pk_a, 100500, 100, prof_a)
                assert st_a == 200 and res_a["ok"], f"PUT failed: {st_a} {res_a}"

            ws_evt = ws_connect_and_recv("127.0.0.1", port, "/v1/ws", trigger)
            assert ws_evt["type"] == "profile_updated"
            assert ws_evt["profile"]["custom_badge_text"] == "баланс:7.4 gram"
            assert ws_evt["profile"]["banner_is_animated"] is True

            # Spoof attempt by User B MUST fail with 403
            st_spoof, _ = sign_put(sk_b, pk_b, 100500, 200, prof_a)
            assert st_spoof == 403, f"expected 403 on wrong owner key, got {st_spoof}"

            # Batch fetch
            st_b, batch = http_json(f"{base}/v1/profiles/batch", method="POST", data={"ids": [100500, 999999]})
            assert st_b == 200 and "100500" in batch["profiles"]

            print("PASS: E2E media upload + GIF anim check + spoof rejection + Ed25519 profile PUT + live WS broadcast + batch fetch!")
        else:
            print("PASS: E2E health + GIF upload + immutable cache + spoof rejection (python-cryptography not installed for Ed25519 sign step; Rust unit test covers Ed25519).")
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except Exception:
            proc.kill()
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == "__main__":
    main()
