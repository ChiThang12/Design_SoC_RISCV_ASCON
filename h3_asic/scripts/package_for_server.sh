#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STAMP="$(date +%Y%m%d_%H%M%S)"
PARENT="${1:-$ROOT/h3_asic_transfer}"
PKG="$PARENT/ecosecure_gateway_h3_asic_$STAMP"
mkdir -p "$PKG"
rsync -a --delete --exclude 'h3_asic/work/' --exclude 'h3_asic_transfer/' --exclude 'sim_outputs/' --exclude '*.vvp' --exclude '*.pyc' --exclude '__pycache__/' "$ROOT/" "$PKG/"
rm -f "$PKG/h3_asic/config/h3_asic.env"
cp "$PKG/h3_asic/config/h3_asic.env.example" "$PKG/h3_asic/config/h3_asic.env"
(cd "$PARENT" && tar -czf "$(basename "$PKG").tar.gz" "$(basename "$PKG")")
(cd "$PKG" && find . -type f -print0 | sort -z | xargs -0 sha256sum) > "$PKG/SHA256SUMS"
echo "[PASS] package: $PKG"
echo "[PASS] archive: $PARENT/$(basename "$PKG").tar.gz"
echo "[NEXT] Server: tar -xzf $(basename "$PKG").tar.gz"
echo "[NEXT] Server: edit h3_asic/config/h3_asic.env with PDK paths"
echo "[NEXT] Server: source h3_asic/config/h3_asic.env"
echo "[NEXT] Server: bash h3_asic/scripts/check_inputs.sh"
echo "[NEXT] Server: genus -f h3_asic/scripts/run_genus.tcl"
