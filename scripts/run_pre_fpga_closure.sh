#!/usr/bin/env bash
set -euo pipefail

# Reproducible simulation/lint gate for the delivery tree.  It deliberately
# reports only checked RTL evidence; FPGA implementation is a later stage.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
OUT_DIR="${ROOT_DIR}/paper2/paper2_2/ecosecure_gateway/sim_outputs/pre_fpga_closure"
mkdir -p "${OUT_DIR}"

run_case() {
    local name="$1"
    shift
    echo "[PRE-FPGA] ${name}"
    "$@" 2>&1 | tee "${OUT_DIR}/${name}.log"
}

cd "${ROOT_DIR}"

run_case axi_slave \
    bash -c 'iverilog -g2005 -I. -o /tmp/ascon_axi_slave.vvp ascon/interface/tb/tb_ascon_axi_slave.v && vvp /tmp/ascon_axi_slave.vvp'
run_case dma_directed \
    bash -c 'iverilog -g2005 -I. -o /tmp/ascon_dma.vvp ascon/dma/tb/tb_ascon_dma.v && vvp /tmp/ascon_dma.vvp'
run_case nist_core_no_ad \
    bash -c 'iverilog -g2005 -I. -o /tmp/ascon_nist_no_ad.vvp ascon/tb/tb_ascon_core_nist_smoke.v && vvp /tmp/ascon_nist_no_ad.vvp'
run_case nist_core_ad16 \
    bash -c 'iverilog -g2005 -I. -DNIST_AD16 -o /tmp/ascon_nist_ad16.vvp ascon/tb/tb_ascon_core_nist_smoke.v && vvp /tmp/ascon_nist_ad16.vvp'
run_case nist_core_boundary \
    bash -c 'python3 ascon/SW_check/generate_nist_boundary_vectors.py && iverilog -g2005 -I. -o /tmp/ascon_nist_boundary.vvp ascon/tb/tb_ascon_core_nist_boundary.v && vvp /tmp/ascon_nist_boundary.vvp'
run_case dma_ad_e2e \
    bash -c 'python3 ascon/SW_check/ascon_process_pic.py && iverilog -g2005 -I. -o /tmp/ascon_dma_ad_e2e.vvp ascon/tb_pic_encrypt.v && vvp /tmp/ascon_dma_ad_e2e.vvp'
run_case dma_stress_128b_to_8k \
    bash -c 'iverilog -g2005 -I. -o /tmp/ascon_dma_stress.vvp ascon/tb/tb_ascon_dma_pipeline_tput.v && vvp /tmp/ascon_dma_stress.vvp'
run_case h3_context_and_benchmark \
    bash paper2/paper2_2/ecosecure_gateway/scripts/run_h3_smartcity_sim.sh
run_case verilator_lint \
    bash ascon/scripts/check_rtl_manifest.sh

echo "[PRE-FPGA] PASS: logs written to ${OUT_DIR}"
