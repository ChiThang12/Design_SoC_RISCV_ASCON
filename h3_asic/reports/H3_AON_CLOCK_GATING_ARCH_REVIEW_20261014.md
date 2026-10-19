# H3 AON and clock-gating architecture review

Date: 2026-10-14, updated 2026-10-16 (ICT)

Status: **Stage-A AON/reset/wake integration released; ICG/CDC still open**

## Current H3 reality

The ASIC top `h3_core/rtl/h3_soc_top.v` is currently a single-clock design.
CPU, caches, crossbar, ASCON/DMA, SRAM wrappers, CLINT, UART and the power
monitor all receive top-level `clk`.

`uart_top` contains an AON start-bit detector. Stage A now connects it to
`h3_aon_clock_reset_ctrl`: `aon_rst_n` is independent from software reset,
`uart_wake_req` is acknowledged once, and request/ack/pending state is exposed
at `h3_soc_top` for trace. Both `clk_aon` and `clk_cpu` are still deliberately
equal to the top-level clock, so this is a same-clock handshake integration,
not asynchronous CDC closure or a gated peripheral clock.

The older repository-level `clk_reset_ctrl` implements useful concepts:

- `clk_aon=clk_in` and an AON reset independent of soft/JTAG reset;
- core/peripheral clock requests with idle hold counters;
- UART/GPIO/timer wake requests and a test-enable bypass;
- separate synchronized fabric, CPU, peripheral and AON resets.

It cannot be copied directly into H3.  The older top has different bus and
peripheral topology, and its `clk_buf` manually builds a latch plus clock AND
under `SYNTHESIS` while using a raw combinational clock AND in simulation.
The H3 ASIC flow must use a verified GPDK45 ICG mapping and generated-clock/
clock-gating constraints instead.

## Recommended H3 partition

| Domain | Initial members | Clock policy | Reason |
| --- | --- | --- | --- |
| AON/control | reset synchronizers, wake-pending, UART start detector, clock controller, minimum timer wake logic | never gated | Must detect and retain wake while other domains stop |
| CPU | CPU pipeline/register file; add private caches only after snoop analysis | gate on accepted WFI + quiescent CPU bus | Safest large clock load; ASCON/DMA can continue independently |
| Crypto/DMA | ASCON core, DMA engines, auth-stage control | gate only when core/DMA/AXI are idle | Preserves accelerator throughput and completion IRQ |
| Peripheral | UART main datapath/FIFOs/register interface | gate after TX/RX/AXI idle; wake from AON start detector | Avoid losing the first RX start bit |
| Fabric/memory | crossbar, IMEM/DMEM/cache SRAM interfaces, CLINT initially | keep running in first implementation | Avoid outstanding AXI/snoop loss and preserve timer wake |

Do not place CPU and ASCON/DMA behind one coarse gate.  Firmware may execute
WFI while an offloaded crypto/DMA operation is still active.  A shared gate
would either stop the accelerator or keep the entire CPU clock tree running.

## Wake and gate protocol

1. A domain may request sleep only after all request/response channels and
   internal pending work are empty.
2. The AON controller latches wake sources; wake must remain asserted until
   the target clock is running and the target domain returns an acknowledgement.
3. ICG test enable must force clocks on for scan/test.  It must not be hidden as
   a permanent internal constant in the final DFT architecture.
4. AON reset is driven only by POR/external reset.  Functional domain resets
   are synchronized to their own running clocks.
5. UART external RX is synchronized and edge-detected in AON.  The pending bit
   is cleared only after the UART clock has restarted and accepted wake.
6. CLINT/timer wake remains in AON/fabric for the first version; otherwise a
   gated CPU cannot wake on machine timer interrupt.

## Implementation stages

### Stage A — AON integration with all clocks forced on

Port the reset/AON/wake structure into H3 but bypass every gate.  Prove reset,
boot, UART packets, KAT, DMA, tamper fail-closed and WFI wake behavior.  This
separates functional integration risk from clock-gating risk.

**Status: accepted for same-clock reset/wake integration.** Server Xcelium
`xrun_pre_cdc_20261016_221104` passes 17/17 groups. See
[`H3_AON_STAGEA_INTEGRATION_20261016.md`](H3_AON_STAGEA_INTEGRATION_20261016.md).

### Stage B — CPU-only coarse ICG

Gate only the CPU pipeline after WFI and a CPU-bus-quiescent handshake.  Keep
caches, fabric, ASCON/DMA, CLINT and UART running.  This is the recommended
first measured low-power candidate.

### Stage C — Crypto/DMA idle gate

Add a separate gate using `!ascon_busy`, DMA idle and no outstanding AXI/snoop
transaction.  Measure wake/start latency but do not alter active-cycle ASCON
throughput.

### Stage D — Peripheral gate

Gate the UART main clock only after TX idle, RX FIFO policy and AXI idle are
proven.  Keep the UART start detector in AON and use a persistent wake request/
acknowledgement handshake.

### Stage E — Fine-grain inferred ICG

After coarse domains and constraints are stable, enable Genus inference for
register groups with explicit enables.  Use Liberty-tagged ICG cells; do not
write `clk & enable` in functional RTL.

## ASIC/SDC requirements before Genus

- identify the exact GPDK45 ICG cell and pins, including test enable;
- model generated/gated clocks or confirm tool-propagated ICG clock arcs;
- add clock-gating setup/hold checks and case analysis for functional/test mode;
- define asynchronous inputs and reset recovery/removal treatment;
- run CDC/RDC review for every AON-to-domain and domain-to-AON signal;
- preserve the 100 MHz functional target and compare WNS/TNS and enable paths;
- run post-synthesis functional simulation before Joules.

## Power expectation

Current fixed-window Joules is dominated by about `10.000068 W` SRAM leakage
(`93.06%` of total).  Clock gating targets dynamic clock/register power and
will not remove that leakage.  Report dynamic power, idle energy, energy per
secure packet and throughput/W separately from total power.  SRAM leakage
needs a valid low-leakage/sleep macro or a later power-gated domain with UPF;
the present SRAM macros expose no sleep/retention pins.

## Current decision gate

Do not run the draft global inferred-ICG candidate yet.  First agree whether
Stage B uses CPU pipeline only or CPU plus private caches, and define the exact
CPU-bus-quiescent and wake-ack signals.  The recommended choice is CPU pipeline
only for the first implementation.
