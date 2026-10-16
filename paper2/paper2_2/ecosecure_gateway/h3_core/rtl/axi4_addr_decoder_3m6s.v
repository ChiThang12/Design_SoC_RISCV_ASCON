`timescale 1ns/1ps

// ============================================================================
// axi4_addr_decoder_3m6s.v
// Address Decoder for Streamlined 3M x 6S AXI4 Crossbar
// Slaves:
//   S0 = IMEM       (0x0000_0000)
//   S1 = DMEM       (0x1000_0000)
//   S2 = ASCON      (0x2000_0000)
//   S3 = SoC Ctrl   (0x3000_0000)
//   S4 = CLINT      (0x4000_0000)
//   S5 = UART       (0x5000_0000)
//   6  = DECERR
// ============================================================================

module axi4_addr_decoder_3m6s #(
    parameter NUM_SLAVES  = 6,
    parameter ADDR_WIDTH  = 32,
    parameter [ADDR_WIDTH-1:0] S0_BASE  = 32'h0000_0000, parameter [ADDR_WIDTH-1:0] S0_MASK  = 32'hFFFF_0000,
    parameter [ADDR_WIDTH-1:0] S1_BASE  = 32'h1000_0000, parameter [ADDR_WIDTH-1:0] S1_MASK  = 32'hFFFF_0000,
    parameter [ADDR_WIDTH-1:0] S2_BASE  = 32'h2000_0000, parameter [ADDR_WIDTH-1:0] S2_MASK  = 32'hFFFF_F000,
    parameter [ADDR_WIDTH-1:0] S3_BASE  = 32'h3000_0000, parameter [ADDR_WIDTH-1:0] S3_MASK  = 32'hFFFF_F000,
    parameter [ADDR_WIDTH-1:0] S4_BASE  = 32'h4000_0000, parameter [ADDR_WIDTH-1:0] S4_MASK  = 32'hFFFF_0000,
    parameter [ADDR_WIDTH-1:0] S5_BASE  = 32'h5000_0000, parameter [ADDR_WIDTH-1:0] S5_MASK  = 32'hFFFF_F000
)(
    input  wire [ADDR_WIDTH-1:0] addr,
    output reg  [2:0]            slave_sel   // 0-5 = valid slave, 6 = DECERR
);

    always @(*) begin
        slave_sel = 3'd6; // default DECERR
        if      ((addr & S5_MASK) == S5_BASE) slave_sel = 3'd5;
        else if ((addr & S4_MASK) == S4_BASE) slave_sel = 3'd4;
        else if ((addr & S3_MASK) == S3_BASE) slave_sel = 3'd3;
        else if ((addr & S2_MASK) == S2_BASE) slave_sel = 3'd2;
        else if ((addr & S1_MASK) == S1_BASE) slave_sel = 3'd1;
        else if ((addr & S0_MASK) == S0_BASE) slave_sel = 3'd0;
    end

endmodule
