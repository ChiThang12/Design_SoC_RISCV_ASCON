# H3 250-MHz ID/EX payload-decouple v2 result

Date: 2026-10-15 ICT  
Genus run: `h3_250mhz_cpu_payload_v2_20261015_165916`  
Decision: reject for PD; functional PASS, nominal setup PASS, margin and power gates FAIL

## Genus result

- Period: `4.000 ns`; setup uncertainty: `0.100 ns`.
- WNS: `+0.6 ps` (`timing.rpt` rounds the worst path to about `+1 ps`).
- TNS / violating paths: `0 / 0`.
- Leaf / sequential / combinational instances: `92,098 / 28,733 / 63,365`.
- Cell area: `38,604,388.574 um2`.
- Transition / capacitance / fanout violations: `239 / 552 / 217`.
- Structure retained: 20 `MEM1_256X32`, 48 `MEM2_4096X32`, four
  `MEM2_512X32`, and 32 `TLATNCAX2` SRAM-port ICG cells.

The edit successfully removes branch/flush from the ID/EX operand endpoint,
but timing simply moves to a second CPU path:

```text
EX/MEM rd[3]
  -> forwarding select/data for rs1
  -> general ALU operand mux
  -> JALR base + immediate adder
  -> IFU target selection
  -> PC[31] D
```

Arrival is about `3.884 ns`; setup plus uncertainty leaves effectively zero
pre-layout margin. This run must not be used as the Innovus starting point.

## Joules result

Joules uses the matching Genus DB and the passing 250-MHz, 1-KiB DMA VCD
(`4.636 us`, 1,158 cycles, scope `/tb_h3_firmware_dma_packet/dut`).

| Metric | 250-MHz v1 | Payload v2 | Change |
| --- | ---: | ---: | ---: |
| Internal | 83.2301 mW | 83.2457 mW | +0.0187% |
| Switching | 3.75942 mW | 3.76468 mW | +0.140% |
| Dynamic | 86.98952 mW | 87.01038 mW | **+0.0240%** |
| Dynamic energy/transaction | 0.403283 uJ | 0.403380 uJ | **+0.0240%** |
| Dynamic energy/bit | 49.229 pJ/bit | 49.241 pJ/bit | +0.0240% |
| Total with placeholder SRAM leakage | 7.28703 W | 7.28705 W | negligible |

CPU0 dynamic rises about `0.36%`; ID/EX dynamic rises about `2.80%`. The edit
therefore fixes topology of the former path but provides neither timing margin
nor a power benefit.

## Next controlled candidate

For JALR, operand A is architecturally always forwarded `rs1`. Candidate v3
computes the JALR sum from the dedicated three-source forwarding path instead
of passing through the general eight-way ALU operand mux. It does not add a
pipeline stage or change architectural latency. Verilator and server Xcelium
at 250 MHz pass; DMA encrypt/decrypt/tamper remains exactly 1,158 cycles.

User-run command:

```csh
cd /home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705
source ~/.tool_setup.csh
genus -f h3_asic/scripts/run_genus_250mhz_jalr_fastpath_v3.tcl
```

Accept v3 only with WNS at least `+0.3 ns`, TNS zero, and unchanged function,
cycles and macro structure. If v3 cannot create that margin, freeze RTL at the
accepted 200-MHz revision for PD; further 250-MHz work then requires a CPU
microarchitecture/pipeline decision rather than more local mux edits.
