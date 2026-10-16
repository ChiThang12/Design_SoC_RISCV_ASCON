# Historical candidate only -- intentionally refuses to run.
# RD=16/WR=32 failed from 512 B; RD=64/WR=32 failed from 2 KiB in Xcelium
# DMA stress. The baseline 64/128 FIFO topology has been restored and there
# is no valid Genus candidate here.
error "H3 DMA FIFO right-sizing candidate rejected by 1--8 KiB Xcelium stress; do not run Genus."
