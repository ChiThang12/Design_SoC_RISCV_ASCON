`timescale 1ns/1ps

// PYNQ-Z2 board wrapper for the reduced H3 dual-core ASCON SoC.
// The board provides a 125 MHz clock on H16. The MMCM generates the
// 100 MHz fabric clock used by the H3 simulation and performance reports.
module pynq_z2_h3_top (
    input  wire clk_125mhz,
    input  wire uart_rx,
    output wire uart_tx
);

    wire mmcm_clkfb;
    wire mmcm_clk_100mhz;
    wire clk_100mhz;
    wire mmcm_locked;

    MMCME2_BASE #(
        .BANDWIDTH("OPTIMIZED"),
        .CLKIN1_PERIOD(8.000),
        .CLKFBOUT_MULT_F(8.000),
        .CLKOUT0_DIVIDE_F(10.000),
        .DIVCLK_DIVIDE(1),
        .STARTUP_WAIT("FALSE")
    ) u_mmcm (
        .CLKIN1  (clk_125mhz),
        .CLKFBIN (mmcm_clkfb),
        .RST     (1'b0),
        .PWRDWN  (1'b0),
        .CLKFBOUT(mmcm_clkfb),
        .CLKOUT0 (mmcm_clk_100mhz),
        .LOCKED  (mmcm_locked)
    );

    BUFG u_clk_bufg (
        .I(mmcm_clk_100mhz),
        .O(clk_100mhz)
    );

    // Reset remains asserted until the MMCM locks and 32 fabric cycles pass.
    reg [4:0] reset_release;
    always @(posedge clk_100mhz or negedge mmcm_locked) begin
        if (!mmcm_locked)
            reset_release <= 5'b0;
        else
            reset_release <= {reset_release[3:0], 1'b1};
    end

    wire soc_reset_n = &reset_release;

    soc_top #(
        .ENABLE_CPU1(1),
        .SIM_MODE(0),
        .IMEM_INIT_FILE("")
    ) u_soc (
        .clk       (clk_100mhz),
        .por_n     (soc_reset_n),
        .ext_rst_n (soc_reset_n),
        .uart_rx   (uart_rx),
        .uart_tx   (uart_tx)
    );

endmodule
