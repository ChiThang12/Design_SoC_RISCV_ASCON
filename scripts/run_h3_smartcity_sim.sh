#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
OUT_DIR="${ROOT_DIR}/paper2/paper2_2/ecosecure_gateway/sim_outputs"
mkdir -p "${OUT_DIR}"

run_case() {
  local name="$1"
  local hex="$2"
  local sig0="$3"
  local sig1="$4"
  local heartbeat_min="$5"
  local dc_req_min="$6"
  local trace_flag="${7:-}"
  local sim_out="/tmp/${name}.out"
  local log_file="${OUT_DIR}/${name}.log"

  echo "[H3-SIM] Elaborating ${name}"
  iverilog -g2005 -I"${ROOT_DIR}" \
    ${trace_flag} \
    -DTEST_HEX="\"${hex}\"" \
    -DSCENARIO_NAME="\"${name}\"" \
    -DEXPECT_SIG0="${sig0}" \
    -DEXPECT_SIG1="${sig1}" \
    -DHEARTBEAT_MIN="${heartbeat_min}" \
    -DDC_REQ_MIN="${dc_req_min}" \
    -DTIMEOUT_CYCLES=500000 \
    -o "${sim_out}" \
    "${ROOT_DIR}/tb_soc/tb_soc_dualcore_suite.v"

  echo "[H3-SIM] Running ${name}"
  vvp "${sim_out}" | tee "${log_file}"
  echo "[H3-SIM] Log saved to ${log_file}"
}

run_case \
  "test_dualcore_h3_context" \
  "gnu_toolchain/tests_dualcore/test_dualcore_h3_context.hex" \
  "32'h3C000001" \
  "32'h3C000002" \
  4 \
  12

run_case \
  "test_dualcore_h3_benchmark" \
  "gnu_toolchain/tests_dualcore/test_dualcore_h3_benchmark.hex" \
  "32'h3C00B001" \
  "32'h3C00B002" \
  6 \
  0 \
  "-DH3_BENCH_TRACE"

echo "[H3-SIM] Completed all H3 smart-city gateway simulation cases."
