# H3 Demo Evidence Status

## Verified In Simulation

| Capability | Evidence |
| --- | --- |
| Boot proof | Firmware emits `HELLO KAT PASS`; fixed NIST KAT passes. |
| UART secure packet | CPU parses framed UART requests and returns NIST ciphertext/tag with CRC. |
| Context isolation | Stream 0 uses context 0; stream 2 uses context 1 and verifies against the second key. |
| Fail-closed decrypt | Tampered tag returns `TAG_FAIL` and zero payload length. |
| ECO/PERF control | UART `POWER_MODE` command changes `POWER_CTRL[0]`; `METRICS` returns active/idle/busy/wake counters and `COUNTER_CLEAR` preserves mode. |
| Lossless WFI wake | A dedicated UART RX-FIFO level wakes CPU WFI without entering the interrupt trap path; directed CPU and end-to-end UART tests pass. |
| Observability | `busy`, `done`, `tag_fail`, and `context_id` reach the PYNQ physical top. |
| DMA RTL | `tb_ascon_dma` passes 76 checks, including context latch and authenticated decrypt behavior. |
| NIST boundary regression | `tb_ascon_core_nist_boundary` passes 74 checks across 0/1/15/16/17/32-byte AD and message boundaries, including tampering. |
| DMA large-payload stress | `tb_ascon_dma_pipeline_tput` passes 128 B through 8 KiB; 1 KiB is 2.844 Gbps and 8 KiB is 2.990 Gbps at the 100 MHz simulated clock. |
| Firmware DMA long frame | `tb_h3_firmware_dma_packet` passes 1 KiB (Icarus) and 8 KiB (Verilator) encrypt, valid decrypt, and tampered fail-closed traffic. |
| Board bundle | PYNQ top elaborates with the RTL filelist, firmware image, XDC, and simulation-only primitive stubs. |

## Board-Proven

| Capability | Evidence |
| --- | --- |
| Firmware boot and fixed ASCON KAT | PYNQ-Z2 printed `HELLO KAT PASS` using `bringup_20`; timing signoff is WNS `+7.836 ns`, WHS `+0.021 ns`. |
| Secure UART control plane | The accepted 20 MHz UART-poll image passed repeated encrypt/decrypt, two contexts, tampered fail-closed decrypt, CRC, and power-control commands on PYNQ-Z2. |

## Not Yet Board-Proven

- Vivado synthesis/implementation at 100 MHz, including WNS and utilization.
- Vivado power report using workload-derived activity.
- The current FIFO-level WFI source built into and verified on PYNQ-Z2. The
  accepted board image predates this source and intentionally polls UART.
- PMOD waveform observation for the current WFI image.
- Firmware-driven multi-block DMA and 1 KiB/8 KiB host verification. The
  long-frame UART/DMA scoreboard passes only in simulation; it is not yet a
  board-demo feature.
- External current measurement and resulting energy-per-packet values.

These are required before making FPGA timing, power, throughput, or measured
energy claims. The existing DMA result is RTL evidence only.
