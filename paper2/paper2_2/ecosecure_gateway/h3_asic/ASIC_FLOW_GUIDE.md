# H3 ASIC Execution Guide

This is the working procedure for the ASIC branch. FPGA work is separate and
is not required for the ASIC baseline.

## 0. Source of truth

Use the canonical H3 RTL only:

```text
h3_core/filelists/h3_core_rtl.f
h3_core/rtl/h3_soc_top.v
top = h3_soc_top
```

Do not mix files from the old `src/`, `cpu/`, `ascon/`, or archived dual-core
trees unless a later experiment explicitly records that change.

## 1. Server setup

The currently identified server endpoint is:

```text
host: 222.255.130.105
user: thangdtc.23ce
```

Connect interactively:

```bash
ssh thangdtc.23ce@222.255.130.105
```

Do not place the SSH password in this repository, shell scripts, command
history, reports, or chat transcripts. Prefer an SSH key and an `~/.ssh/config`
entry. After login, load the Cadence module/environment required by the server
and confirm the tool versions with `which genus innovus voltus`.

## 2. Copy the project and configure technology inputs

Copy the `paper2_2/ecosecure_gateway` directory to a server work area. Then:

```bash
cd ecosecure_gateway
cp h3_asic/config/h3_asic.env.example h3_asic/config/h3_asic.env
${EDITOR:-vi} h3_asic/config/h3_asic.env
bash h3_asic/scripts/check_inputs.sh
```

The environment file must point to the process data supplied by the PDK owner:

- Liberty/database files for standard cells and required PVT corners.
- Technology LEF and standard-cell LEF.
- SRAM macro LEF, Liberty, and black-box Verilog, if applicable.
- QRC/extraction technology files.
- Voltage, temperature, process corner, and target clock.
- Cadence setup/module commands.

Foundry data must remain outside Git. Only paths and non-confidential run
metadata belong in this repository.

## 3. ASIC baseline gates

Do not optimize power before producing a reproducible baseline.

### Gate A: RTL simulation

Run the existing H3 regression before synthesis. Record the command, simulator
version, log, RTL revision, and pass count. Required behaviors include ASCON
KATs, context isolation, tampered decrypt, UART framing, DMA 1 KiB/8 KiB, and
ECO/PERF/WFI behavior.

### Gate B: Genus synthesis

Run:

```bash
genus -batch -files h3_asic/scripts/run_genus.tcl
```

Archive the synthesis netlist, SDC, area report, timing report, tool version,
library list, and git revision under a unique run directory. The initial SDC
is only a starting point and must be reviewed for the chosen ASIC interface.

### Gate C: Pre-layout timing

Check setup, hold, max transition, max capacitance, and unconstrained paths.
Fix constraints or RTL before interpreting power. A power result from an
unconstrained or timing-invalid design is not a final result.

### Gate D: Innovus implementation

Complete the technology-specific sequence:

```text
floorplan -> power grid -> placement -> placement optimization
-> CTS -> route -> post-route optimization -> SPEF extraction
```

Archive the final database, routed netlist, SDC, SPEF, timing reports, area,
DRC, and tool/provenance information.

## 4. Generate matched power workloads

Create two activity files from the same protocol schedule:

```text
ECO  = CPU executes WFI while RX FIFO is empty
PERF = CPU polls UART status continuously
```

Keep identical:

- clock and voltage;
- packet count, payload, nonce, and context sequence;
- idle gaps and observation window;
- reset and initialization sequence;
- RTL/netlist revision and PVT corner.

Use VCD/SAIF with a documented scope, for example `h3_soc_top`. Do not compare
ECO from one netlist against PERF from another netlist.

## 5. ASIC power measurement

Run Voltus or Joules using the post-route database and extracted parasitics.
The exact command is technology- and Cadence-version-specific, so complete
`h3_asic/scripts/run_power.tcl` using the server methodology.

Report separately for ECO and PERF:

```text
dynamic power
leakage power
total power
energy per packet
clock power, if available
memory power, if available
observation time and packet count
```

The preferred result is post-layout power with SPEF. Synthesis-only power is a
pre-layout estimate and must be labelled as such.

## 6. Optimization loop

For every optimization, create a new run ID and keep the previous baseline:

```text
baseline power
  -> identify dominant power source
  -> make one RTL/constraint/library change
  -> RTL regression
  -> Genus synthesis
  -> timing/area check
  -> Innovus and SPEF
  -> matched ECO/PERF power
  -> accept or reject
```

Accept a change only when functionality passes, setup/hold passes, area is
acceptable, and the matched power result improves. Never accept an optimization
from power alone.

## 7. Clock-gating experiments

The current H3 RTL has no explicit clock-gating implementation. Treat the
following as separate experiments:

1. CPU clock gating during WFI.
2. ASCON clock gating while the accelerator is idle.
3. DMA/FIFO clock gating while no transaction is active.
4. Operand isolation or datapath enable for high-toggle ASCON logic.

Use an integrated clock-gating cell from the technology library, or the
Cadence-approved RTL inference methodology. Do not create a raw `clk & enable`
clock in RTL. After each experiment, repeat simulation, synthesis, CTS, STA,
and power. Clock gating can reduce dynamic power but can add clock-tree area,
latency, CTS complexity, test/scan requirements, and wake-up timing paths.

## 8. Required final report

Use `reports/ASIC_POWER_REPORT_TEMPLATE.md` and include:

- baseline and optimized run IDs;
- RTL commit/hash;
- tool versions;
- library, PVT, voltage, frequency, and temperature;
- netlist stage and SPEF status;
- activity file and scope;
- area and timing;
- ECO/PERF dynamic, leakage, total power;
- energy per packet;
- optimization delta and regression evidence;
- known limitations.

Never merge FPGA Watt values into the ASIC power table.
