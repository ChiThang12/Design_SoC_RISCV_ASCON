# H3 Joules deep DMA profile — 2026-10-14

## Measurement

- Database: `h3_syn_20261013_202839` baseline macro-mapped Genus DB.
- Activity: passing `h3_power_eco_fixed50k.vcd`, fixed 50,000 cycles.
- Scope: `/tb_h3_firmware_uart_packet/dut` mapped to `/h3_soc_top`.
- Method: Joules average power; hierarchy rooted at
  `/h3_soc_top/u_ascon/u_dma`, all levels.

## Key result

The apparent DMA logic hotspot is overwhelmingly the authenticated-decrypt
staging SRAM, not the read/write engines or control FSM.

| Instance | Leakage | Internal | Switching | Interpretation |
|---|---:|---:|---:|---|
| `u_dma` | 0.400015 W | 66.424 mW | 0.043 uW | DMA aggregate |
| `u_ctrl_fsm/u_auth_stage_sram` | 0.400000 W | 61.693 mW | 0.001 uW | Four `MEM2_1024X32` macros; dominant DMA contribution |
| `u_wr_fifo` | 0.008 mW | 2.480 mW | 0.021 uW | Required for long-frame drain behavior |
| `u_rd_fifo` | 0.004 mW | 1.243 mW | 0.006 uW | Required for long-frame read behavior |
| `u_wr_engine` | 0.0005 mW | 0.167 mW | 0.00002 uW | Too small for first RTL target |
| `u_rd_engine` | 0.0007 mW | 0.144 mW | 0.009 uW | Too small for first RTL target |

The two FIFO-reduction experiments are therefore correctly rejected: together
they account for only ~3.72 mW internal power, and lower capacities break the
1--8 KiB sustained-transfer contract.

## Engineering conclusion

`h3_auth_stage_sram` receives a continuously toggling `clk` input even when
authenticated-decrypt staging is unused. Its CE pins already gate read/write
transactions, so ordinary FSM enable cleanup cannot recover the measured
61.7 mW macro internal component. The relevant next options are:

1. **PD/power-intent route:** confirm whether the SRAM macro supports a sleep,
   shutdown, retention or clock-control mode in Liberty/LEF, then create a
   dedicated low-power domain with valid isolation/UPF and timing constraints.
2. **Architecture route:** replace always-present fail-closed staging with a
   memory architecture that preserves 8 KiB authenticated decrypt while
   allowing inactive-bank gating. This requires a new functional proof and is
   not a small control-FSM edit.

Do not manually AND/gate the macro clock in RTL under the current
`clock-gating: off` flow: that would create an unconstrained generated clock
and does not establish a signoff-valid low-power implementation.

## Artifacts

- `h3_asic/scripts/run_joules_dma_deep.tcl`
- `h3_asic/scripts/run_joules_dma_deep.csh`
- Server output:
  `h3_asic/work/runs/h3_syn_20261013_202839/joules_dma_deep/h3_power_eco_fixed50k/`
