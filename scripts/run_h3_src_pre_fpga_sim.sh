#!/usr/bin/env bash
set -euo pipefail

# Self-contained pre-FPGA simulation gate for the H3 delivery tree.
# This script intentionally runs from paper2/paper2_2/ecosecure_gateway/src and uses the H3
# packaged RTL/testbenches instead of the root-level SoC tree.

H3_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC_DIR="${H3_DIR}/src"
OUT_DIR="${H3_DIR}/sim_outputs/h3_src_pre_fpga"
mkdir -p "${OUT_DIR}"

run_case() {
    local name="$1"
    shift
    echo "[H3-SRC] ${name}"
    (
        cd "${SRC_DIR}"
        "$@"
    ) 2>&1 | tee "${OUT_DIR}/${name}.log"
}

run_case soc_top_elab \
    bash -c 'iverilog -g2005 -I. -Iascon -s soc_top -o /tmp/h3_soc_top_elab.vvp soc_top.v'

run_case nist_core_no_ad \
    bash -c 'iverilog -g2005 -I. -Iascon -o /tmp/h3_nist_no_ad.vvp ascon/tb/tb_ascon_core_nist_smoke.v && vvp /tmp/h3_nist_no_ad.vvp'

run_case nist_core_ad16 \
    bash -c 'iverilog -g2005 -I. -Iascon -DNIST_AD16 -o /tmp/h3_nist_ad16.vvp ascon/tb/tb_ascon_core_nist_smoke.v && vvp /tmp/h3_nist_ad16.vvp'

run_case nist_core_boundary \
    bash -c 'python3 ascon/SW_check/generate_nist_boundary_vectors.py && iverilog -g2005 -I. -Iascon -o /tmp/h3_nist_boundary.vvp ascon/tb/tb_ascon_core_nist_boundary.v && vvp /tmp/h3_nist_boundary.vvp'

run_case axi_slave \
    bash -c 'iverilog -g2005 -I. -Iascon -o /tmp/h3_axi_slave.vvp ascon/interface/tb/tb_ascon_axi_slave.v && vvp /tmp/h3_axi_slave.vvp'

run_case dma_directed \
    bash -c 'iverilog -g2005 -I. -Iascon -o /tmp/h3_dma_directed.vvp ascon/dma/tb/tb_ascon_dma.v && vvp /tmp/h3_dma_directed.vvp'

run_case dma_ad_e2e \
    bash -c 'python3 ascon/SW_check/ascon_process_pic.py && iverilog -g2005 -I. -Iascon -o /tmp/h3_dma_ad_e2e.vvp ascon/tb_pic_encrypt.v && vvp /tmp/h3_dma_ad_e2e.vvp'

run_case dma_stress_128b_to_8k \
    bash -c 'iverilog -g2005 -I. -Iascon -o /tmp/h3_dma_stress.vvp ascon/tb/tb_ascon_dma_pipeline_tput.v && vvp /tmp/h3_dma_stress.vvp'

echo "[H3-SRC] PASS: logs written to ${OUT_DIR}"
