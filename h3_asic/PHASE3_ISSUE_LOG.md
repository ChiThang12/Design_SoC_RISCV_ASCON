# Phase 3 — Synthesis Issue Log

Date: 2026-10-13  
Applies to the inferred-memory exploratory run and subsequent clean Genus run.

| ID | Evidence | Classification | Disposition |
|---|---|---|---|
| SYN-000 | Initial Genus timing lint identified `/u_cpu0/lsu_req_fire` as a non-tristate multiple-driver net. | Fixed before clean rerun. | `riscv_cpu_core_v2.v` had an early initialized wire declaration and a later identical continuous assignment. The early declaration was removed; canonical RTL elaboration passed afterwards. The clean run must show zero multiple-driver findings. |
| SYN-001 | Genus CDFG2G-616 reports latches for `axi_wr_data_addr_r`, `axi_wr_data_r`, and `axi_wr_strb_r` in `inst_mem_axi_slave.v`. | Fixed before clean rerun. | Source header and write FSM establish the intended externally visible behavior: drain AXI write data and return `SLVERR`. The dead write-data registers/mux were removed, boot-sideband programming retained, and top elaboration plus Verilator lint completed without latch warnings. Clean Genus lint must confirm the 68 waveform-less latch enables are gone. |
| FUN-001 | Stale comments described writable instruction SRAM/JTAG while implemented behavior is read-only AXI IMEM with `SLVERR`. | Fixed documentation/dead-path cleanup. | Comments now state the correct read-only AXI behavior. AXI ports remain for protocol-compatible drain/`SLVERR`; supporting programmable AXI IMEM would be a future explicit feature, not implied behavior. |
| SYN-002 | Genus reports unreachable defaults and removes unused registers/ports. | Review item. | Compare each warning with lint and simulation intent during final Phase-3 review; do not waive warnings solely because synthesis continues. |
| SDC-001 | Exploratory `timing_lint.rpt` reports 68 sequential clock pins without waveform, all tied to inferred AXI-write latch enables. | Phase-2 closure blocker. | The clean run must eliminate them or provide a functional RTL/methodology disposition. Do not treat this SDC as lint-clean. |
| SDC-002 | Reset false-path has no current effect; `por_n` and `ext_rst_n` lack normal IO delay/drive constraints. | Expected baseline limitation. | Preserve the distinction between asynchronous-reset treatment and normal IO closure; document reset recovery/removal and pad assumptions before signoff. |
| MEM-001 | Large SRAM macro LEF/Liberty geometry mismatch and no byte mask. | Blocking for macro-mapped PPA only. | Inferred-memory baseline may continue. Macro-mapped synthesis/PnR is blocked by `MEMORY_MACRO_DECISION.md`. |

## Verification performed

```text
verilator --lint-only --top-module inst_mem_axi_slave -Wall -Wno-fatal \
  h3_core/rtl/inst_mem_axi_slave.v h3_core/rtl/inst_mem.v
```

The lint completed without a latch warning.  It did report unused AXI write
signals, which supports the functional inconsistency recorded as FUN-001.
