#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

iverilog -g2005 -I. -s ascon_ip_top -o /tmp/ascon_ip_manifest.vvp -c ascon/rtl_manifest.f
verilator --lint-only -Wall -Wno-fatal -I. -f ascon/rtl_manifest.f
echo "[ASCON-MANIFEST] PASS"
