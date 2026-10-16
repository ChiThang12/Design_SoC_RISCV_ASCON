OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
    IMEM (rx) : ORIGIN = 0x00000000, LENGTH = 64K
    DMEM (rw) : ORIGIN = 0x10000000, LENGTH = 64K
}

SECTIONS
{
    . = ORIGIN(IMEM);

    .text : {
        KEEP(*(.init))
        *(.text .text.*)
    } > IMEM

    .rodata : { *(.rodata .rodata.*) } > IMEM

    .data : { *(.data .data.*) } > IMEM

    .bss (NOLOAD) : {
        . = ALIGN(4);
        __bss_start = .;
        *(.bss .bss.* COMMON)
        __bss_end = .;
    } > IMEM

    /* DMA is a separate AXI master. Keep its buffers in the SoC DMEM window,
       never in instruction BRAM. Phase 2B uses these symbols for 1/8 KiB
       packet staging while the default 1--16 B protocol remains unchanged. */
    .dma_buffers (NOLOAD) : ALIGN(16) {
        __dma_buffers_start = .;
        KEEP(*(.dma_buffers .dma_buffers.*))
        __dma_buffers_end = .;
    } > DMEM

    /* The CPU load/store path addresses data through DMEM.  Keeping the
       stack in IMEM lets small tests appear to work but corrupts or loses
       automatic storage during long-running firmware loops.  Reserve stack
       from the high end of DMEM, above the DMA source/destination buffers. */
    _stack_top = ORIGIN(DMEM) + LENGTH(DMEM);
    ASSERT(__dma_buffers_end <= _stack_top,
           "DMA buffers overlap the firmware stack")
}
