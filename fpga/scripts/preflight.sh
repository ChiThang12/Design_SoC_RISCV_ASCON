#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "${ROOT_DIR}"

test -f fpga/wrapper/top_pynq_z2.v
test -f fpga/constraints/pynq_z2.xdc
test -f fpga/scripts/create_project.tcl
test -f fpga/scripts/build.tcl
iverilog -g2005 -DFPGA_TARGET -I. -s top_pynq_z2 -o /tmp/top_pynq_z2.vvp \
    soc_top.v fpga/wrapper/top_pynq_z2.v
echo "[FPGA-PREFLIGHT] PASS"
