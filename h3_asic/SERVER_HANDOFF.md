# ASIC Server Handoff Checklist

This file is for a later session or another engineer taking over the ASIC
flow. It deliberately contains no credentials.

## Connection

```text
SSH host: 222.255.130.105
SSH user: thangdtc.23ce
```

Use an SSH key or enter the password interactively. Never commit credentials.

## Information still required from the server

- `genus`, `innovus`, and `voltus` or `joules` versions.
- PDK/process name and supported corners.
- Standard-cell Liberty/database files.
- Technology and standard-cell LEF.
- SRAM macro views, if used.
- QRC/extraction setup.
- Working Cadence initialization file or module command.
- Existing Genus/Innovus/Voltus reference Tcl.
- Target voltage, frequency, temperature, and clock uncertainty.
- Whether the server supports gate-level VCD/SAIF annotation directly.

## First commands after receiving the information

```bash
cd ecosecure_gateway
cp h3_asic/config/h3_asic.env.example h3_asic/config/h3_asic.env
${EDITOR:-vi} h3_asic/config/h3_asic.env
bash h3_asic/scripts/check_inputs.sh
genus -batch -files h3_asic/scripts/run_genus.tcl
```

Do not start clock-gating optimization until the baseline synthesis and timing
reports are archived.
