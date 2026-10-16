# H3 RTL candidate: DMA FIFO right-sizing — 2026-10-14

## Hypothesis

The fixed-window Joules hierarchy identifies `u_ascon/u_dma` as the largest
non-memory logic hotspot: `66.424 mW` internal power and `31,444` cells. The
production SoC inherited `RD_FIFO_DEPTH=64` and `WR_FIFO_DEPTH=128`. The
first `RD=16, WR=32` attempt was rejected by stress simulation. The subsequent
`RD=64, WR=32` attempt also failed. Baseline `RD=64, WR=128` is restored.

## Intentional non-changes

- `AUTH_STAGE_BEATS` stays at `1024`; 8 KiB authenticated decrypt remains
  fail-closed and is not capacity-limited by this change.
- ASCON core/permutation, clock frequency, SRAM macros, clock-gating policy,
  AXI protocol and software-visible interfaces are unchanged.
- The rejected IMEM burst clock-enable experiment is removed before this
  candidate is built.

## Status

Both capacity-reduction candidates are rejected before Genus. No further
Genus or Joules run is permitted for either configuration.

## Rejected sub-candidate: RD=16, WR=32

The Xcelium stress run completed on 2026-10-14. It passed 128 B and 256 B but
failed at 512 B, 1 KiB, 2 KiB, 4 KiB and 8 KiB: the read engine entered an
error/incomplete state after draining the reduced read FIFO. It is rejected
without a Genus run. This directly demonstrates that the 64-beat RD FIFO is a
throughput/functional requirement for long DMA frames in the current pipeline.

## Rejected sub-candidate: RD=64, WR=32

This configuration passed 128 B, 256 B, 512 B and 1 KiB but failed at 2 KiB,
4 KiB and 8 KiB. The write-side DMA pipeline stopped before final tag/output
completion and eventually flagged a read-side error; 8 KiB also reached FIFO
overflow. It is rejected without Genus. The production WR depth of 128 is
therefore required by the current long-frame throughput pipeline.

## Implication

Capacity reduction is not a viable low-power technique unless the DMA
microarchitecture itself is redesigned to provide backpressure/recovery for
long frames. The next experiment must target measured switching/control
behavior, not buffer capacity.
