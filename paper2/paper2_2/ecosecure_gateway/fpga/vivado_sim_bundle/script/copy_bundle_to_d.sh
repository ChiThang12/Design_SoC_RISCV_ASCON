#!/usr/bin/env bash
set -euo pipefail

# Copy this Vivado simulation bundle from WSL into the Windows D: project tree.
#
# Usage from WSL:
#   bash script/copy_bundle_to_d.sh
#
# Optional:
#   H3_D_ROOT="/mnt/d/PRJ_SoC/fpga_soc_v2"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BUNDLE_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

DEST_DIR="${H3_D_ROOT:-/mnt/d/PRJ_SoC/fpga_soc_v2}"

mkdir -p "$(dirname "$DEST_DIR")"

if command -v rsync >/dev/null 2>&1; then
  rsync -a --delete \
    --exclude 'vivado_work/' \
    --exclude 'xsim_work/' \
    --exclude 'reports/' \
    "$BUNDLE_DIR/" "$DEST_DIR/"
else
  rm -rf "$DEST_DIR"
  cp -a "$BUNDLE_DIR" "$DEST_DIR"
fi

printf '[H3] Copied bundle to: %s\n' "$DEST_DIR"
