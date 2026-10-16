# H3 Vivado Scripts

Run these commands from `vivado_sim_bundle/`.

```bash
vivado -mode batch -source script/create_project_h3.tcl
vivado -mode batch -source script/run_synth_h3.tcl
vivado -mode batch -source script/run_impl_h3.tcl
vivado -mode batch -source script/run_xsim_h3_pre_fpga.tcl
```

Inside Vivado Tcl Console, use the root launcher files:

```tcl
source source_create_project_h3.tcl
source source_run_synth_h3.tcl
source source_run_impl_h3.tcl
source source_run_xsim_h3.tcl
source source_all_h3.tcl
```

Copy from WSL to Windows D: drive:

```bash
bash script/copy_bundle_to_d.sh
```

Run on Windows after copying:

```bat
script\run_vivado_h3_windows.bat
```

Optional environment variables:

```bash
H3_PART=xc7z020clg400-1
H3_TOP=pynq_z2_h3_top
H3_XDC=constraints/pynq_z2_h3_100mhz.xdc
H3_PROJECT_NAME=h3_vivado
```

`src/` is design RTL only. `sim/tb/` is simulation-only.
The default board target is 100 MHz. `run_impl_h3.tcl` writes both timing
reports and `reports/h3_pynq_z2_100mhz.bit` after a successful route.
