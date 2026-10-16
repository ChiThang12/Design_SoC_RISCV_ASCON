# Canonical H3 ASIC synthesis command

Run from the EcoSecure project root on the Cadence server:

```csh
csh
source ~/.tool_setup.csh
genus -f scripts/run_syn.tcl
```

For a live terminal transcript that is also saved:

```csh
mkdir -p h3_asic/work/console_logs
script -q -f h3_asic/work/console_logs/run_syn_`date +%Y%m%d_%H%M%S`.log \
  -c "genus -f scripts/run_syn.tcl"
```

`scripts/run_syn.tcl` is the sole canonical Genus entry point. It obtains the
project root from the Unix working directory, and constructs every HDL,
report, output, and SDC path with `file join`. It does not read an FPGA XDC:
ASIC timing is constrained only by `h3_asic/constraints/h3_soc_top.sdc`.

The default PDK location is:

```text
/home/thangdtc.23ce/synthesis_cnx_vku/LIBS
```

Set `H3_PDK_ROOT` only if that PDK is installed elsewhere. Run the focused
wrapper regression locally before upload:

```bash
h3_asic/scripts/run_asic_rtl_tests.sh
```

For an ASIC macro build, IMEM is blank after reset and is loaded by the
integrated UART boot controller. Send exactly 65,536 little-endian bytes at
115200 baud for the default 64 KiB IMEM, padding unused words with the RISC-V
NOP value `0x00000013`. CPU reset releases only after that transfer completes.
