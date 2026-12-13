`timescale 1ns/1ps

// ASIC macro implementation for the decrypt fail-closed staging store.
//
// Logical storage is 1024 x 64.  The DMA core can emit two consecutive
// 64-bit plaintext beats in one cycle.  Two interleaved banks (even/odd
// address) therefore provide two writes per cycle; each 64-bit bank uses two
// MEM2_512X32 macros. Address bits [9:1] use all 512 words in each macro.
//
// The macro read port is synchronous.  rd_valid_o is asserted after the
// requested macro read and must be consumed by the DMA controller one cycle
// later.  This module has a behavioral model unless ASIC_SRAM_MACRO is set,
// keeping RTL simulation independent of proprietary macro models.
module h3_auth_stage_sram #(
    parameter ADDR_W = 10
) (
    input  wire              clk,
    input  wire              rst_n,
    input  wire              wr0_en_i,
    input  wire [ADDR_W-1:0] wr0_addr_i,
    input  wire [63:0]       wr0_data_i,
    input  wire              wr1_en_i,
    input  wire [ADDR_W-1:0] wr1_addr_i,
    input  wire [63:0]       wr1_data_i,
    input  wire              rd_en_i,
    input  wire [ADDR_W-1:0] rd_addr_i,
    output wire [63:0]       rd_data_o,
    output reg               rd_valid_o
);

    wire wr0_even = !wr0_addr_i[0];
    wire wr1_even = !wr1_addr_i[0];
    wire [8:0] wr0_phys_addr = wr0_addr_i[ADDR_W-1:1];
    wire [8:0] wr1_phys_addr = wr1_addr_i[ADDR_W-1:1];
    wire [8:0] rd_phys_addr  = rd_addr_i[ADDR_W-1:1];

    wire even_we = (wr0_en_i && wr0_even) || (wr1_en_i && wr1_even);
    wire odd_we  = (wr0_en_i && !wr0_even) || (wr1_en_i && !wr1_even);
    wire [8:0] even_waddr = (wr0_en_i && wr0_even) ? wr0_phys_addr : wr1_phys_addr;
    wire [8:0] odd_waddr  = (wr0_en_i && !wr0_even) ? wr0_phys_addr : wr1_phys_addr;
    wire [63:0] even_wdata = (wr0_en_i && wr0_even) ? wr0_data_i : wr1_data_i;
    wire [63:0] odd_wdata  = (wr0_en_i && !wr0_even) ? wr0_data_i : wr1_data_i;

    wire [31:0] even_q_lo, even_q_hi, odd_q_lo, odd_q_hi;
    reg          rd_bank_odd;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rd_valid_o  <= 1'b0;
            rd_bank_odd <= 1'b0;
        end else begin
            rd_valid_o <= rd_en_i;
            if (rd_en_i)
                rd_bank_odd <= rd_addr_i[0];
        end
    end
    assign rd_data_o = rd_bank_odd ? {odd_q_hi, odd_q_lo} : {even_q_hi, even_q_lo};

`ifdef ASIC_SRAM_MACRO
    h3_sram_1r1w_512x32 u_even_lo (
        .clk(clk), .wr_en_i(even_we), .wr_addr_i(even_waddr), .wr_data_i(even_wdata[31:0]),
        .rd_en_i(rd_en_i && !rd_addr_i[0]), .rd_addr_i(rd_phys_addr), .rd_data_o(even_q_lo)
    );
    h3_sram_1r1w_512x32 u_even_hi (
        .clk(clk), .wr_en_i(even_we), .wr_addr_i(even_waddr), .wr_data_i(even_wdata[63:32]),
        .rd_en_i(rd_en_i && !rd_addr_i[0]), .rd_addr_i(rd_phys_addr), .rd_data_o(even_q_hi)
    );
    h3_sram_1r1w_512x32 u_odd_lo (
        .clk(clk), .wr_en_i(odd_we), .wr_addr_i(odd_waddr), .wr_data_i(odd_wdata[31:0]),
        .rd_en_i(rd_en_i && rd_addr_i[0]), .rd_addr_i(rd_phys_addr), .rd_data_o(odd_q_lo)
    );
    h3_sram_1r1w_512x32 u_odd_hi (
        .clk(clk), .wr_en_i(odd_we), .wr_addr_i(odd_waddr), .wr_data_i(odd_wdata[63:32]),
        .rd_en_i(rd_en_i && rd_addr_i[0]), .rd_addr_i(rd_phys_addr), .rd_data_o(odd_q_hi)
    );
`else
    // Each interleaved bank has exactly one write and one synchronous read
    // port.  Keep their read registers separate so Vivado recognizes two
    // simple-dual-port block RAMs instead of collapsing the conditional read
    // into distributed RAM.  The final bank mux is registered by rd_bank_odd.
    (* ram_style = "block" *) reg [63:0] even_mem [0:511];
    (* ram_style = "block" *) reg [63:0] odd_mem  [0:511];
    reg [63:0] even_rd_q;
    reg [63:0] odd_rd_q;
    always @(posedge clk) begin
        if (even_we) even_mem[even_waddr[8:0]] <= even_wdata;
        if (odd_we)  odd_mem[odd_waddr[8:0]]   <= odd_wdata;
        if (rd_en_i && !rd_addr_i[0]) even_rd_q <= even_mem[rd_phys_addr[8:0]];
        if (rd_en_i &&  rd_addr_i[0]) odd_rd_q  <= odd_mem[rd_phys_addr[8:0]];
    end
    assign even_q_lo = even_rd_q[31:0];
    assign even_q_hi = even_rd_q[63:32];
    assign odd_q_lo  = odd_rd_q[31:0];
    assign odd_q_hi  = odd_rd_q[63:32];
`endif

endmodule
