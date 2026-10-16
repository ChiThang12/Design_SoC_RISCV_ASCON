#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
OUT_DIR="${ROOT_DIR}/paper2/paper2_2/ecosecure_gateway/sim_outputs/soc_cpu_direct"
mkdir -p "${OUT_DIR}"

run_case() {
    local name="$1"
    local source="${ROOT_DIR}/gnu_toolchain/tests/${name}.c"
    local image="${ROOT_DIR}/gnu_toolchain/tests/${name}.hex"
    local simulation="/tmp/${name}.vvp"

    (
        cd "${ROOT_DIR}/gnu_toolchain"
        bash compile_c_to_hex.sh -i "tests/${name}.c" -o "tests/${name}.hex" -O 0 -m 2048
    )
    iverilog -g2005 -DSTOP_ON_UART_RESULT \
        -DIMEM_INIT_FILE="\"${image}\"" \
        -o "${simulation}" "${ROOT_DIR}/run_soc_ascon.v"
    stdbuf -oL vvp "${simulation}" > "${OUT_DIR}/${name}.log"
    rg -q '\*\*\* PASS #1 \*\*\*' "${OUT_DIR}/${name}.log"
}

run_boundary_case() {
    local name="$1"
    local length="$2"
    local source
    local image
    local simulation
    shift 2
    source="gnu_toolchain/tests/generated_cpu_direct/${name}.c"
    image="gnu_toolchain/tests/generated_cpu_direct/${name}.hex"
    simulation="/tmp/${name}.vvp"

    python3 "${ROOT_DIR}/ascon/SW_check/generate_cpu_direct_single_fw.py" \
        "${length}" --uart-div 15 --output "${ROOT_DIR}/${source}" "$@"
    (
        cd "${ROOT_DIR}/gnu_toolchain"
        bash compile_c_to_hex.sh -i "tests/generated_cpu_direct/${name}.c" \
            -o "tests/generated_cpu_direct/${name}.hex" -O 0 -m 2048
    )
    iverilog -g2005 -DSTOP_ON_UART_RESULT -DBAUD_DIV=16 \
        -DIMEM_INIT_FILE="\"${ROOT_DIR}/${image}\"" \
        -o "${simulation}" "${ROOT_DIR}/run_soc_ascon.v"
    timeout 120s stdbuf -oL vvp "${simulation}" > "${OUT_DIR}/${name}.log"
    rg -q '\*\*\* PASS #1 \*\*\*' "${OUT_DIR}/${name}.log"
}

run_case test_ascon_cpu8_noad
run_case test_ascon_cpu8_ad
run_case test_ascon_zeroize

for length in $(seq -w 1 16); do
    run_boundary_case "test_ascon_cpu_direct_len${length}" "$((10#${length}))"
done
for length in $(seq -w 1 16); do
    run_boundary_case "test_ascon_cpu_direct_dec_len${length}" "$((10#${length}))" --decrypt
    run_boundary_case "test_ascon_cpu_direct_dec_tamper_len${length}" "$((10#${length}))" --decrypt --tamper-tag
done

echo "[SOC-CPU-DIRECT] PASS: logs written to ${OUT_DIR}"
