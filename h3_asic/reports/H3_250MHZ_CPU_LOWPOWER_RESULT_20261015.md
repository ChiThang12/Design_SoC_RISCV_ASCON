# H3 250-MHz CPU low-power result

Date: 2026-10-15 ICT  
Genus run: `h3_250mhz_cpu_lowpower_20261015_134935`  
Decision: functional and nominal setup PASS; timing-margin gate FAIL; power candidate is nearly energy-neutral at SoC level

## Reproducible inputs

- SDC period: `4.000 ns`, uncertainty `0.100 ns`.
- Genus: 23.10-p004_1, one CPU, low generic/map/opt effort.
- SRAM macros: enabled; global inferred clock gating: disabled.
- Joules: 23.10-p104_1 using the Liberty views embedded in the Genus DB.
- Activity: passing 1-KiB DMA encrypt/decrypt/tamper Xcelium VCD.
- Scope: `/tb_h3_firmware_dma_packet/dut`.
- Window: `1833342000--1837978000 ps` (`4.636 us`), one frame.
- Functional cycle count: `1,158`; cycle-derived throughput: `1.768566 Gbit/s`.

## Genus timing, area and structure

| Metric | Accepted 200 MHz | 250-MHz candidate | Assessment |
| --- | ---: | ---: | --- |
| Period | 5.000 ns | 4.000 ns | 25% shorter |
| WNS | +208.6 ps | **+6.4 ps** | nominal PASS, no useful PD margin |
| TNS / violating paths | 0 / 0 | 0 / 0 | PASS |
| Leaf instances | 91,655 | 92,101 | +446 |
| Sequential instances | 28,732 | 28,733 | +1 |
| Combinational instances | 62,923 | 63,368 | +445 |
| Cell area | 38,602,372.826 um2 | 38,604,431.666 um2 | +0.0053% |
| Max transition violations | 236 | 229 | improved, still open |
| Max capacitance violations | 552 | 552 | unchanged |
| Max fanout violations | 340 | 217 | improved, still open |

The mapped design retains 72 SRAM macros and 32 explicit SRAM-port ICG cells:
20 `MEM1_256X32`, 48 `MEM2_4096X32`, and four `MEM2_512X32`.

The worst path remains CPU control feedback:

```text
MEM/WB rd[4]
  -> forwarding select/data
  -> 32-bit unsigned ALU compare
  -> branch taken
  -> hazard flush_id_ex
  -> ID/EX read_data2[30] D
```

Arrival is about `3.840 ns`; setup plus uncertainty leaves only about `6 ps`.
Inspection of the RTL/netlist showed that the first flush-hold edit did not
fully remove this path: `flush` still selected between normal capture and the
stall-forwarding capture branch for the payload registers.

## Matched Joules comparison

Both rows use the same 1,158-cycle, 1-KiB transaction and matching netlist/VCD
pairs. Energy uses the actual trimmed VCD spans (`5.795 us` and `4.636 us`).

| Metric | 200 MHz | 250 MHz | Change |
| --- | ---: | ---: | ---: |
| Leakage | 7.20004 W | 7.20004 W | unchanged placeholder model |
| Internal | 66.5942 mW | 83.2301 mW | +24.98% |
| Switching | 3.08923 mW | 3.75942 mW | +21.69% |
| Dynamic | 69.68343 mW | 86.98952 mW | **+24.84%** |
| Total | 7.26973 W | 7.28703 W | +0.238% |
| Dynamic energy / transaction | 0.403815 uJ | 0.403283 uJ | **-0.132%** |
| Dynamic energy / bit | 49.294 pJ/bit | 49.229 pJ/bit | **-0.132%** |
| Cycle-derived throughput | 1.414853 Gbit/s | 1.768566 Gbit/s | **+25.0%** |
| Dynamic-only throughput/W | 20.304 | 20.331 Gbit/s/W | +0.132% |

The frequency increase therefore buys 25% more throughput, but dynamic power
scales by almost exactly 25%. It does not yet provide a meaningful full-chip
energy improvement. The 7.2-W leakage number remains a PDK placeholder and
must not be presented as silicon SRAM power.

Selected hierarchy shows where the RTL edits helped:

| Block | Dynamic-power change | Energy change over matched transaction |
| --- | ---: | ---: |
| CPU0 | +22.66% | -1.87% |
| ID/EX | +29.97% | **+3.98%** |
| EX/MEM | +8.96% | -12.83% |
| MEM/WB | +2.44% | -18.05% |
| IF/ID | +36.90% | **+9.52%** |
| Power manager | +10.30% | -11.76% |
| ASCON | +25.17% | +0.13% |
| DMA | +24.95% | -0.04% |

EX/MEM, MEM/WB and the disabled measurement counters improve transaction
energy. ID/EX and IF/ID regress, and ID/EX is also still the setup endpoint.
This makes ID/EX payload/control decoupling the next controlled edit.

## Next controlled candidate

`PIPELINE_REG_ID_EX.v` is revised so `flush` affects only side-effecting
control registers. Payload capture/forwarding is in a separate sequential
process and has no flush condition; a flushed payload is harmless because its
controls form a bubble. `instr_epoch` still does not advance for a flush.

The revision passes whole-SoC Verilator elaboration and server Xcelium at
250 MHz. DMA encrypt/decrypt/tamper remains PASS at exactly 1,158 cycles. Run:

```csh
cd /home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705
source ~/.tool_setup.csh
genus -f h3_asic/scripts/run_genus_250mhz_cpu_payload_decouple.tcl
```

Do not start physical design from the current +6-ps run. The v2 pre-layout
acceptance target remains WNS at least `+0.3 ns`, TNS zero, with no functional
or cycle regression.
