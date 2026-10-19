# H3 AON/reset/wake Stage-A integration

Date: 2026-10-16 (ICT)  
Status: **RTL integrated; server Xcelium PASS; no Genus requested**

## Scope

Stage A ports the AON reset and UART wake ownership into canonical
`h3_soc_top`, while all functional clocks remain forced on. It is intentionally
not a clock-gating or multi-clock candidate.

Implemented files:

- `h3_core/rtl/h3_aon_clock_reset_ctrl.v`
- `h3_core/rtl/h3_soc_top.v`
- `h3_asic/tests/tb_h3_aon_clock_reset_ctrl.v`
- `h3_asic/tests/tb_h3_soc_aon_wake_stagea.v`

## Contract now implemented

| Item | Stage-A behavior |
| --- | --- |
| AON reset | `aon_rst_n` is synchronously released from POR/external reset and is not asserted by software reset. |
| Fabric reset | `fabric_rst_n` retains the legacy two-cycle POR release and is additionally asserted for software reset. |
| Clocks | `clk_aon` and `clk_cpu` are explicit controller outputs but both equal `clk`; no ICG/domain clock is enabled. |
| UART wake | `uart_top` AON start-bit detector drives `uart_wake_req`; controller emits a one-cycle `uart_wake_ack`, allowing the detector's retained request to clear. |
| Trace | `h3_soc_top` exports wake request, acknowledge, pending, and AON-reset-released outputs. They are optional named ports, so existing named instantiations stay compatible. |

## Verification evidence

- `tb_h3_aon_clock_reset_ctrl`: PASS. It proves reset split, clock bypass and
  exactly-one wake acknowledgement.
- `tb_h3_soc_aon_wake_stagea`: PASS. It drives a UART falling edge through the
  real SoC integration and observes request → pending → acknowledge → retire.
- Existing full-SoC firmware KAT: PASS after the top integration.

Server Xcelium 23.09-s001 regression
`xrun_pre_cdc_20261016_221104` passes **17/17** groups, including the new
`h3_soc_aon_wake_stagea` integration test and the existing standalone
`clk_reset_ctrl_aon_icg` 68/68 test. Existing KAT, 250-MHz DMA, UART/context,
NIST boundary, DMA stress, CPU WFI, SRAM macro and v8 FIFO tests all remain
green. Summary:
`h3_asic/work/xrun_pre_cdc_20261016_221104/RUN_SUMMARY.txt`.

These are RTL simulations only. They do **not** prove asynchronous CDC, gate
enable timing, generated-clock constraints, scan test-enable behavior, or
power savings.

## Next order of work

1. Add an explicit CPU sleep/quiescent contract: no outstanding instruction,
   data, cache, AXI or snoop response before CPU ICG closes; timer/UART/ASCON
   wake stays live.
2. Add a Liberty-mapped CPU-only ICG with scan test enable and a generated
   clock SDC. This is a new Genus candidate and must be run by the user.
3. Only then introduce a distinct AON clock and CDC synchronizers/structural
   CDC/RDC checks. Do not claim CDC closure while `clk_aon == clk`.

## Power interpretation

Stage A has no expected dynamic-power reduction because it does not stop a
clock. Its value is risk reduction: it makes the wake/reset protocol
observable before a CPU-only ICG candidate. SRAM leakage remains a separate
macro/PD problem and cannot be solved by this controller.
