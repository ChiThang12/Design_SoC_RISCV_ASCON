# H3 CPU 250-MHz, power and CDC plan

Date: 2026-10-15 ICT  
Status: v1/v2 rejected; v3 removes CPU/JALR bottleneck but fails margin; DMA configuration-snapshot v4 awaits user-run Genus

## Evidence from the accepted 200-MHz run

The accepted `h3_200mhz_iter4_20261015_075246` run has setup WNS
`+208.6 ps` at a `5.000 ns` period. Its worst path starts at
`u_cpu0/mem_wb_reg/rd_out_reg[4]`, passes through WB forwarding, a 32-bit
unsigned comparison, branch decision and hazard/flush logic, and ends at
`u_cpu0/id_ex_reg/read_data2_out_reg[27]`. Arrival is about `4.638 ns` and the
required time after uncertainty/setup is about `4.900 ns`.

A direct `4.000 ns` constraint therefore begins with an estimated internal
shortfall near `0.79 ns`, before placement/CTS/route margin. A 250-MHz target
needs an RTL topology improvement; synthesis effort alone is not a robust fix.

During the active 1-KiB DMA window, Joules attributes about `4.817 mW` total
to CPU0, of which ID/EX is about `0.569 mW`. The absolute full-chip total is
not trustworthy because every supplied SRAM macro is assigned placeholder
`100 mW` leakage. CPU optimization must be judged using CPU/logic dynamic
power, energy per packet, and timing—not the reported 7.2-W macro-dominated
total.

## RTL candidate implemented now

`PIPELINE_REG_ID_EX.v` no longer writes zero to every payload field when a
pipeline entry is flushed. Flush clears only side-effecting control state:

- `regwrite`, `memread`, `memwrite`;
- `branch`, `jump`, prediction state;
- `alusrc` (also cleared for a deterministic bubble control word).

The data, register-index, opcode and ALU-control payload registers retain their
previous values. This is architecturally safe because the cleared controls
make the entry a bubble. It removes the branch/hazard/flush signal from the D
mux of wide payload banks, including the endpoint of the 200-MHz critical
path, and avoids unnecessary wide-bus switching on every flush.

Additional power changes avoid touching the branch comparator path:

- IF/ID flush inserts a NOP but holds the irrelevant 32-bit PC payload;
- EX/MEM holds its wide payload for bubbles and branch-only entries;
- MEM/WB holds unused payload for bubbles and load-result cycles;
- the four 32-bit activity counters in `h3_power_manager` are disabled by
  default instead of incrementing continuously. The existing counter-clear
  command automatically enables measurement, while a normal POWER_MODE write
  disables it again. No firmware protocol change is required.

In the accepted 200-MHz Joules hierarchy, `u_power_manager` consumed about
`0.209 mW` and the three main CPU pipeline-register blocks consumed about
`1.344 mW` total. These values identify the optimization targets, not the
expected saving: only a matching new Genus DB and Joules run can quantify it.

Verification completed before synthesis:

- whole-SoC Verilator lint/elaboration: PASS, no new fatal issue;
- server Xcelium at 5 ns: 1-KiB DMA encrypt/decrypt/tamper PASS;
- active transaction remains exactly `1,158` cycles.
- server Xcelium at 4 ns: the same regression PASS, still `1,158` cycles;
- projected cycle-derived throughput at 250 MHz: `1.76857 Gbit/s`;
- matched ECO and PERF packet-profile simulations: PASS;
- power-manager enable/disable accounting unit test: PASS;
- SoC-control POWER register-map/auto-enable unit test: PASS.

The 250-MHz activity artifact is
`h3_asic/work/xrun_250mhz_cpu_lowpower/h3_dma_active_1024_250mhz.power.vcd`.
The next Genus run uses `h3_soc_top_250mhz.sdc` and remains single-clock. Its
purpose is to reveal the new critical path and quantify the 4-ns gap. It is
not a multi-clock or CDC signoff result.

## Recommended clock architecture

### Recommended first product partition

Keep one 250-MHz **performance island** containing CPU, CPU0 D-cache, direct
IMEM fetch path, fabric, ASCON/DMA and their SRAM interfaces. Separate only:

| Domain | Initial frequency/policy | CDC boundary |
| --- | --- | --- |
| Performance | 250 MHz target; CPU may be ICG-gated on WFI after quiescence | none inside the high-throughput datapath |
| Peripheral | 100 or 125 MHz, or gated derivative | asynchronous AXI bridge for UART/control access; synchronized IRQs |
| AON | low-frequency or ungated reference | persistent request/ack wake handshakes |

This preserves ASCON/DMA and memory throughput and avoids a CDC transaction on
every instruction fetch. UART divisors and CLINT timebase must be derived from
their actual domain frequency rather than copied from the current 200-MHz
defaults.

### Why CPU-only 250 MHz is not the first choice

The canonical configuration has `USE_ICACHE=0`; CPU0 fetches directly from
IMEM. If only the CPU pipeline runs at 250 MHz while IMEM/cache/fabric remain
at 200 MHz, both instruction fetch and data requests cross domains. The
request/response latency can erase the frequency gain and adds CDC risk.

If a CPU-only clock domain is mandatory, put **CPU + private L1 caches** in the
250-MHz domain. Enable and validate an I-cache, then cross complete AXI
channels to the 200-MHz fabric with asynchronous FIFOs. The D-cache snoop
protocol from DMA/fabric also needs a transactional async bridge. This option
costs more SRAM/area and is a later architecture experiment, not a small RTL
patch.

## CDC rules for the eventual multi-clock version

- Single-bit level signals (IRQ/status): destination-domain 2-FF synchronizer.
- Pulses/events: toggle synchronizer or request/ack handshake; never a plain
  2-FF pulse synchronizer when the pulse may be shorter than the destination
  period.
- Multi-bit configuration/status: handshake with stable payload, or async FIFO.
- AXI request/response channels: protocol-aware asynchronous bridge with
  independent channel FIFOs; never synchronize each bus bit independently.
- Reset: asynchronous assertion and synchronous deassertion separately in
  every domain; run RDC checks as well as CDC checks.
- Clock gating: use library ICG cells and a test-enable bypass. A gated
  derivative is timed as a generated clock, while enable/wake handshakes still
  require explicit verification.

## Decision sequence after the 250-MHz Genus run

The first run, `h3_250mhz_cpu_lowpower_20261015_134935`, produced WNS
`+6.4 ps`, TNS `0`. Joules measured `86.98952 mW` dynamic and `0.403283 uJ`
dynamic energy for the 1-KiB transaction. Throughput rises 25% relative to
200 MHz, but energy improves only 0.132%. The run therefore passes nominal
setup but fails the required `+0.3 ns` pre-layout margin.

The worst path still ends at ID/EX operand payload because `flush` remained
implicit in the normal-versus-stall forwarding update. Candidate v2 separates
control and payload sequential processes so payload D inputs do not depend on
flush. Xcelium at 250 MHz passes with the unchanged 1,158 cycles. See
`H3_250MHZ_CPU_LOWPOWER_RESULT_20261015.md`.

Payload v2 was then synthesized and screened. WNS is only `+0.6 ps`; the
former flush path disappears, but the worst path moves to EX/MEM destination
forwarding, JALR base-plus-immediate, and IFU PC. Joules dynamic energy is
`0.403380 uJ`, 0.024% worse than v1. V2 is rejected. Candidate v3 bypasses the
general ALU operand mux for JALR and uses the already-correct dedicated rs1
forwarding value. See `H3_250MHZ_CPU_PAYLOAD_V2_RESULT_20261015.md`.

V3 produces WNS `+13.7 ps` and moves the critical path out of CPU into DMA:
context-selected `ad_len` feeds beat rounding/comparison and
`rd_blocks_sent`. Candidate v4 snapshots the derived AD geometry at
`dma_start`; 250-MHz DMA and matched ECO/PERF Xcelium profiles pass. See
`H3_250MHZ_JALR_V3_RESULT_20261015.md`.

1. If WNS is non-negative with useful margin (target at least `+0.3 ns`
   pre-layout), retain the RTL and proceed to physical feedback.
2. If the new worst path is still branch comparison, split branch condition
   generation from the general ALU and optimize forwarding select/data in one
   isolated candidate; do not add a stage until IPC impact is measured.
3. If the worst path moves to ASCON four-round logic, evaluate three rounds per
   cycle or a register boundary, then compare cycles/packet and energy/bit.
4. If the path is fanout/routing dominated, repair it with placement, cloning,
   buffering and physical grouping before changing microarchitecture.
5. Generate matching 250-MHz Xcelium activity and run Joules only after a
   matching Genus database exists.
6. Introduce AON/peripheral CDC as a separate candidate so timing and power
   changes remain attributable.

## Acceptance metrics

- pre-layout setup: WNS >= `+0.3 ns`, TNS `0` at 4 ns;
- post-route setup/hold: WNS/TNS clean at all valid max/min views;
- functional: KAT, boundary vectors, DMA encrypt/decrypt/tamper unchanged;
- throughput: payload bits / active cycles / actual clock frequency;
- power: CPU/logic dynamic, energy/packet and throughput/W with SRAM leakage
  reported separately;
- CDC/RDC: zero unconstrained crossings and no independently synchronized
  multi-bit buses.
