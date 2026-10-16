# FPGA Bring-up: Context-Latch Fix

Date: 2026-10-12
Target: PYNQ-Z2, `bringup_20`, 20 MHz system clock
Vivado: 2021.2
Build parallelism: 14 requested jobs; Vivado router internally used up to 8 CPUs

## RTL Change

`h3_core/rtl/ascon_axi_slave.v` now uses an explicit `reg_context_active_valid`
transaction latch. Once a direct or DMA operation starts, all ASCON-facing
register-bank muxes remain on the latched context until completion. This avoids
depending on the instantaneous `core_busy` level during the final data/tag/done
boundary.

## Verification

- Firmware build: PASS
- FPGA preflight: PASS
- UART packet simulation, including stream 0/context 0 and stream 2/context 1: PASS
- Synthesis: PASS, 0 errors
- Implementation and bitstream generation: PASS
- DRC: 0 errors, 38 warnings (known asynchronous-reset/PS7/DSP advisory items)
- Final timing: WNS +7.752 ns, TNS 0, WHS +0.029 ns, THS 0
- Power: vectorless estimate in `power_vectorless_impl.rpt`; not a board-current measurement

## Bitstream

Windows:

`D:\PRJ_SoC\fpga_soc_v2\h3_fpga\reports\fpga_bringup_20261012_20mhz_ctxlatch_14jobs\ecosecure_gateway_pynq_z2.bit`

Project:

`D:\PRJ_SoC\fpga_soc_v2\h3_fpga\vivado_project_bringup20_ctxlatch_14jobs\h3_ecosecure.xpr`

## Board Test Order

1. Set `SW0=0` for two seconds, then `SW0=1`.
2. Confirm `HELLO KAT PASS` at 115200 baud.
3. Run context 1 first:

```bat
py -3 h3_host\gateway_client.py --port COM6 --stream 3 --timeout 30
```

Expected ciphertext/tag:

`30934dcea85ce29f67d066d5a1f9b243`

`f06dc8c44663bfa36370037d5c185a71`

4. Reset again and verify context 0:

```bat
py -3 h3_host\gateway_client.py --port COM6 --stream 0 --timeout 5
```

Do not reuse the previous board result after a timeout; reset before the next
request so the transaction latch starts from a known state.
