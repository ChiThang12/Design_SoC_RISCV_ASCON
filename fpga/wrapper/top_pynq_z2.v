`timescale 1ns/1ps

// Board wrapper deliberately keeps only verified board-facing signals.  Pin
// locations live in pynq_z2.xdc and must be reviewed against the board manual
// before generating a bitstream.
module top_pynq_z2 (
    input  wire clk_100mhz,
    input  wire reset_n,
    input  wire uart_rx,
    output wire uart_tx
);
    wire tdo, tdo_en, wdt_rst_req;
    wire [31:0] gpio_out, gpio_oe;
    wire spi_sck, spi_mosi;
    wire [3:0] spi_cs_n;

    soc_top #(
        .ENABLE_CPU1(0),
        .SIM_MODE(1),
        .POR_CYCLES(1000)
    ) u_soc (
        .clk(clk_100mhz),
        .por_n(reset_n),
        .ext_rst_n(reset_n),
        .uart_tx(uart_tx),
        .uart_rx(uart_rx),
        .tck(1'b0), .tms(1'b0), .tdi(1'b0), .tdo(tdo), .tdo_en(tdo_en),
        .gpio_out(gpio_out), .gpio_oe(gpio_oe), .gpio_in(32'h0),
        .spi_sck(spi_sck), .spi_mosi(spi_mosi), .spi_miso(1'b0), .spi_cs_n(spi_cs_n),
        .wdt_rst_req(wdt_rst_req)
    );
endmodule
