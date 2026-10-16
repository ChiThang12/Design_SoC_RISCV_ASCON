`timescale 1ns/1ps

// ============================================================================
// soc_hs.v  —  Streamlined Dual-Core ASCON SoC Testbench / Physical Wrapper
// ============================================================================

`include "soc_top.v"

module soc_hs #(
    parameter SIM_MODE       = 1,
    parameter IMEM_INIT_FILE = "memory/program.hex",
    parameter ENABLE_CPU1    = 1
)(
    input  wire clk_in,
    input  wire por_n,
    input  wire ext_rst_n,
    output wire uart_tx,
    input  wire uart_rx,

    // JTAG pads (tied-off stubs for testbench compatibility)
    input  wire tck,
    input  wire tms,
    input  wire tdi,
    output wire tdo,

    // Peripheral stubs
    output wire spi_sck,
    output wire spi_mosi,
    input  wire spi_miso,
    output wire [3:0] spi_cs_n,
    inout  wire [31:0] gpio,
    output wire wdt_rst_req
);

    soc_top #(
        .SIM_MODE(SIM_MODE),
        .IMEM_INIT_FILE(IMEM_INIT_FILE),
        .ENABLE_CPU1(ENABLE_CPU1)
    ) u_soc_top (
        .clk        (clk_in),
        .por_n      (por_n),
        .ext_rst_n  (ext_rst_n),
        .uart_tx    (uart_tx),
        .uart_rx    (uart_rx)
    );

    assign tdo        = 1'b0;
    assign spi_sck    = 1'b0;
    assign spi_mosi   = 1'b0;
    assign spi_cs_n   = 4'hF;
    assign wdt_rst_req= 1'b0;
    assign gpio       = 32'hzzzz_zzzz;

endmodule
