#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
echo "==> Building Rust MTProto core (libtgcore.so) + tg-sync-server..."
cd "$ROOT"
cargo build --release --workspace
echo "==> Configuring & building Qt 6.12 desktop client (RevolverTG)..."
cmake -S "$ROOT/app" -B "$ROOT/build" -DCMAKE_BUILD_TYPE=Release -G Ninja
cmake --build "$ROOT/build" --parallel
echo "==> Build complete!"
echo "    Desktop app:  $ROOT/build/RevolverTG"
echo "    Sync server:  $ROOT/target/release/tg-sync-server"
echo "    Preview run:  $ROOT/build/RevolverTG --preview"
