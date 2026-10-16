`timescale 1ns/1ps

// ============================================================================
// axi4_crossbar_3m6s.v
// Streamlined 3-Master x 6-Slave AXI4 Crossbar for Multi-Context ASCON SoC
//
// Masters:
//   M0 = ICache (from CPU0/CPU1 ICache mux)
//   M1 = DCache (from CPU0/CPU1 DCache mux)
//   M2 = ASCON DMA (from ASCON 64-bit -> 32-bit width converter)
//
// Slaves:
//   S0 = IMEM       (0x0000_0000, 64KB)
//   S1 = DMEM       (0x1000_0000, 64KB)
//   S2 = ASCON      (0x2000_0000, 4KB)
//   S3 = SoC Ctrl   (0x3000_0000, 4KB)
//   S4 = CLINT      (0x4000_0000, 64KB)
//   S5 = UART       (0x5000_0000, 4KB)
// ============================================================================

`include "interconnect/axi4_addr_decoder_3m6s.v"
`include "interconnect/axi4_master_mux_3m.v"
`include "interconnect/axi4_decerr_slave.v"

module axi4_crossbar_3m6s #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 32,
    parameter ID_WIDTH   = 4,
    parameter STRB_WIDTH = DATA_WIDTH / 8,

    parameter [ADDR_WIDTH-1:0] S0_BASE  = 32'h0000_0000, parameter [ADDR_WIDTH-1:0] S0_MASK  = 32'hFFFF_0000,
    parameter [ADDR_WIDTH-1:0] S1_BASE  = 32'h1000_0000, parameter [ADDR_WIDTH-1:0] S1_MASK  = 32'hFFFF_0000,
    parameter [ADDR_WIDTH-1:0] S2_BASE  = 32'h2000_0000, parameter [ADDR_WIDTH-1:0] S2_MASK  = 32'hFFFF_F000,
    parameter [ADDR_WIDTH-1:0] S3_BASE  = 32'h3000_0000, parameter [ADDR_WIDTH-1:0] S3_MASK  = 32'hFFFF_F000,
    parameter [ADDR_WIDTH-1:0] S4_BASE  = 32'h4000_0000, parameter [ADDR_WIDTH-1:0] S4_MASK  = 32'hFFFF_0000,
    parameter [ADDR_WIDTH-1:0] S5_BASE  = 32'h5000_0000, parameter [ADDR_WIDTH-1:0] S5_MASK  = 32'hFFFF_F000
)(
    input  wire clk,
    input  wire rst_n,

    // ── Master 0: ICache ──────────────────────────────────────────────────
    input  wire [ID_WIDTH-1:0]   M0_AXI_ARID,    input  wire [ADDR_WIDTH-1:0] M0_AXI_ARADDR,
    input  wire [7:0]            M0_AXI_ARLEN,   input  wire [2:0]            M0_AXI_ARSIZE,
    input  wire [1:0]            M0_AXI_ARBURST, input  wire [2:0]            M0_AXI_ARPROT,
    input  wire                  M0_AXI_ARVALID, output wire                  M0_AXI_ARREADY,
    output wire [ID_WIDTH-1:0]   M0_AXI_RID,     output wire [DATA_WIDTH-1:0] M0_AXI_RDATA,
    output wire [1:0]            M0_AXI_RRESP,   output wire                  M0_AXI_RLAST,
    output wire                  M0_AXI_RVALID,  input  wire                  M0_AXI_RREADY,
    input  wire [ID_WIDTH-1:0]   M0_AXI_AWID,    input  wire [ADDR_WIDTH-1:0] M0_AXI_AWADDR,
    input  wire [7:0]            M0_AXI_AWLEN,   input  wire [2:0]            M0_AXI_AWSIZE,
    input  wire [1:0]            M0_AXI_AWBURST, input  wire [2:0]            M0_AXI_AWPROT,
    input  wire                  M0_AXI_AWVALID, output wire                  M0_AXI_AWREADY,
    input  wire [DATA_WIDTH-1:0] M0_AXI_WDATA,   input  wire [STRB_WIDTH-1:0] M0_AXI_WSTRB,
    input  wire                  M0_AXI_WLAST,   input  wire                  M0_AXI_WVALID,
    output wire                  M0_AXI_WREADY,
    output wire [ID_WIDTH-1:0]   M0_AXI_BID,     output wire [1:0]            M0_AXI_BRESP,
    output wire                  M0_AXI_BVALID,  input  wire                  M0_AXI_BREADY,

    // ── Master 1: DCache ──────────────────────────────────────────────────
    input  wire [ID_WIDTH-1:0]   M1_AXI_ARID,    input  wire [ADDR_WIDTH-1:0] M1_AXI_ARADDR,
    input  wire [7:0]            M1_AXI_ARLEN,   input  wire [2:0]            M1_AXI_ARSIZE,
    input  wire [1:0]            M1_AXI_ARBURST, input  wire [2:0]            M1_AXI_ARPROT,
    input  wire                  M1_AXI_ARVALID, output wire                  M1_AXI_ARREADY,
    output wire [ID_WIDTH-1:0]   M1_AXI_RID,     output wire [DATA_WIDTH-1:0] M1_AXI_RDATA,
    output wire [1:0]            M1_AXI_RRESP,   output wire                  M1_AXI_RLAST,
    output wire                  M1_AXI_RVALID,  input  wire                  M1_AXI_RREADY,
    input  wire [ID_WIDTH-1:0]   M1_AXI_AWID,    input  wire [ADDR_WIDTH-1:0] M1_AXI_AWADDR,
    input  wire [7:0]            M1_AXI_AWLEN,   input  wire [2:0]            M1_AXI_AWSIZE,
    input  wire [1:0]            M1_AXI_AWBURST, input  wire [2:0]            M1_AXI_AWPROT,
    input  wire                  M1_AXI_AWVALID, output wire                  M1_AXI_AWREADY,
    input  wire [DATA_WIDTH-1:0] M1_AXI_WDATA,   input  wire [STRB_WIDTH-1:0] M1_AXI_WSTRB,
    input  wire                  M1_AXI_WLAST,   input  wire                  M1_AXI_WVALID,
    output wire                  M1_AXI_WREADY,
    output wire [ID_WIDTH-1:0]   M1_AXI_BID,     output wire [1:0]            M1_AXI_BRESP,
    output wire                  M1_AXI_BVALID,  input  wire                  M1_AXI_BREADY,

    // ── Master 2: ASCON DMA ───────────────────────────────────────────────
    input  wire [ID_WIDTH-1:0]   M2_AXI_ARID,    input  wire [ADDR_WIDTH-1:0] M2_AXI_ARADDR,
    input  wire [7:0]            M2_AXI_ARLEN,   input  wire [2:0]            M2_AXI_ARSIZE,
    input  wire [1:0]            M2_AXI_ARBURST, input  wire [2:0]            M2_AXI_ARPROT,
    input  wire                  M2_AXI_ARVALID, output wire                  M2_AXI_ARREADY,
    output wire [ID_WIDTH-1:0]   M2_AXI_RID,     output wire [DATA_WIDTH-1:0] M2_AXI_RDATA,
    output wire [1:0]            M2_AXI_RRESP,   output wire                  M2_AXI_RLAST,
    output wire                  M2_AXI_RVALID,  input  wire                  M2_AXI_RREADY,
    input  wire [ID_WIDTH-1:0]   M2_AXI_AWID,    input  wire [ADDR_WIDTH-1:0] M2_AXI_AWADDR,
    input  wire [7:0]            M2_AXI_AWLEN,   input  wire [2:0]            M2_AXI_AWSIZE,
    input  wire [1:0]            M2_AXI_AWBURST, input  wire [2:0]            M2_AXI_AWPROT,
    input  wire                  M2_AXI_AWVALID, output wire                  M2_AXI_AWREADY,
    input  wire [DATA_WIDTH-1:0] M2_AXI_WDATA,   input  wire [STRB_WIDTH-1:0] M2_AXI_WSTRB,
    input  wire                  M2_AXI_WLAST,   input  wire                  M2_AXI_WVALID,
    output wire                  M2_AXI_WREADY,
    output wire [ID_WIDTH-1:0]   M2_AXI_BID,     output wire [1:0]            M2_AXI_BRESP,
    output wire                  M2_AXI_BVALID,  input  wire                  M2_AXI_BREADY,

    // ── Slave 0: IMEM ─────────────────────────────────────────────────────
    output wire [ID_WIDTH-1:0]   S0_AXI_ARID,    output wire [ADDR_WIDTH-1:0] S0_AXI_ARADDR,
    output wire [7:0]            S0_AXI_ARLEN,   output wire [2:0]            S0_AXI_ARSIZE,
    output wire [1:0]            S0_AXI_ARBURST, output wire [2:0]            S0_AXI_ARPROT,
    output wire                  S0_AXI_ARVALID, input  wire                  S0_AXI_ARREADY,
    input  wire [ID_WIDTH-1:0]   S0_AXI_RID,     input  wire [DATA_WIDTH-1:0] S0_AXI_RDATA,
    input  wire [1:0]            S0_AXI_RRESP,   input  wire                  S0_AXI_RLAST,
    input  wire                  S0_AXI_RVALID,  output wire                  S0_AXI_RREADY,
    output wire [ID_WIDTH-1:0]   S0_AXI_AWID,    output wire [ADDR_WIDTH-1:0] S0_AXI_AWADDR,
    output wire [7:0]            S0_AXI_AWLEN,   output wire [2:0]            S0_AXI_AWSIZE,
    output wire [1:0]            S0_AXI_AWBURST, output wire [2:0]            S0_AXI_AWPROT,
    output wire                  S0_AXI_AWVALID, input  wire                  S0_AXI_AWREADY,
    output wire [DATA_WIDTH-1:0] S0_AXI_WDATA,   output wire [STRB_WIDTH-1:0] S0_AXI_WSTRB,
    output wire                  S0_AXI_WLAST,   output wire                  S0_AXI_WVALID,
    input  wire                  S0_AXI_WREADY,
    input  wire [ID_WIDTH-1:0]   S0_AXI_BID,     input  wire [1:0]            S0_AXI_BRESP,
    input  wire                  S0_AXI_BVALID,  output wire                  S0_AXI_BREADY,

    // ── Slave 1: DMEM ─────────────────────────────────────────────────────
    output wire [ID_WIDTH-1:0]   S1_AXI_ARID,    output wire [ADDR_WIDTH-1:0] S1_AXI_ARADDR,
    output wire [7:0]            S1_AXI_ARLEN,   output wire [2:0]            S1_AXI_ARSIZE,
    output wire [1:0]            S1_AXI_ARBURST, output wire [2:0]            S1_AXI_ARPROT,
    output wire                  S1_AXI_ARVALID, input  wire                  S1_AXI_ARREADY,
    input  wire [ID_WIDTH-1:0]   S1_AXI_RID,     input  wire [DATA_WIDTH-1:0] S1_AXI_RDATA,
    input  wire [1:0]            S1_AXI_RRESP,   input  wire                  S1_AXI_RLAST,
    input  wire                  S1_AXI_RVALID,  output wire                  S1_AXI_RREADY,
    output wire [ID_WIDTH-1:0]   S1_AXI_AWID,    output wire [ADDR_WIDTH-1:0] S1_AXI_AWADDR,
    output wire [7:0]            S1_AXI_AWLEN,   output wire [2:0]            S1_AXI_AWSIZE,
    output wire [1:0]            S1_AXI_AWBURST, output wire [2:0]            S1_AXI_AWPROT,
    output wire                  S1_AXI_AWVALID, input  wire                  S1_AXI_AWREADY,
    output wire [DATA_WIDTH-1:0] S1_AXI_WDATA,   output wire [STRB_WIDTH-1:0] S1_AXI_WSTRB,
    output wire                  S1_AXI_WLAST,   output wire                  S1_AXI_WVALID,
    input  wire                  S1_AXI_WREADY,
    input  wire [ID_WIDTH-1:0]   S1_AXI_BID,     input  wire [1:0]            S1_AXI_BRESP,
    input  wire                  S1_AXI_BVALID,  output wire                  S1_AXI_BREADY,

    // ── Slave 2: ASCON ────────────────────────────────────────────────────
    output wire [ID_WIDTH-1:0]   S2_AXI_ARID,    output wire [ADDR_WIDTH-1:0] S2_AXI_ARADDR,
    output wire [7:0]            S2_AXI_ARLEN,   output wire [2:0]            S2_AXI_ARSIZE,
    output wire [1:0]            S2_AXI_ARBURST, output wire [2:0]            S2_AXI_ARPROT,
    output wire                  S2_AXI_ARVALID, input  wire                  S2_AXI_ARREADY,
    input  wire [ID_WIDTH-1:0]   S2_AXI_RID,     input  wire [DATA_WIDTH-1:0] S2_AXI_RDATA,
    input  wire [1:0]            S2_AXI_RRESP,   input  wire                  S2_AXI_RLAST,
    input  wire                  S2_AXI_RVALID,  output wire                  S2_AXI_RREADY,
    output wire [ID_WIDTH-1:0]   S2_AXI_AWID,    output wire [ADDR_WIDTH-1:0] S2_AXI_AWADDR,
    output wire [7:0]            S2_AXI_AWLEN,   output wire [2:0]            S2_AXI_AWSIZE,
    output wire [1:0]            S2_AXI_AWBURST, output wire [2:0]            S2_AXI_AWPROT,
    output wire                  S2_AXI_AWVALID, input  wire                  S2_AXI_AWREADY,
    output wire [DATA_WIDTH-1:0] S2_AXI_WDATA,   output wire [STRB_WIDTH-1:0] S2_AXI_WSTRB,
    output wire                  S2_AXI_WLAST,   output wire                  S2_AXI_WVALID,
    input  wire                  S2_AXI_WREADY,
    input  wire [ID_WIDTH-1:0]   S2_AXI_BID,     input  wire [1:0]            S2_AXI_BRESP,
    input  wire                  S2_AXI_BVALID,  output wire                  S2_AXI_BREADY,

    // ── Slave 3: SoC CTRL ─────────────────────────────────────────────────
    output wire [ID_WIDTH-1:0]   S3_AXI_ARID,    output wire [ADDR_WIDTH-1:0] S3_AXI_ARADDR,
    output wire [7:0]            S3_AXI_ARLEN,   output wire [2:0]            S3_AXI_ARSIZE,
    output wire [1:0]            S3_AXI_ARBURST, output wire [2:0]            S3_AXI_ARPROT,
    output wire                  S3_AXI_ARVALID, input  wire                  S3_AXI_ARREADY,
    input  wire [ID_WIDTH-1:0]   S3_AXI_RID,     input  wire [DATA_WIDTH-1:0] S3_AXI_RDATA,
    input  wire [1:0]            S3_AXI_RRESP,   input  wire                  S3_AXI_RLAST,
    input  wire                  S3_AXI_RVALID,  output wire                  S3_AXI_RREADY,
    output wire [ID_WIDTH-1:0]   S3_AXI_AWID,    output wire [ADDR_WIDTH-1:0] S3_AXI_AWADDR,
    output wire [7:0]            S3_AXI_AWLEN,   output wire [2:0]            S3_AXI_AWSIZE,
    output wire [1:0]            S3_AXI_AWBURST, output wire [2:0]            S3_AXI_AWPROT,
    output wire                  S3_AXI_AWVALID, input  wire                  S3_AXI_AWREADY,
    output wire [DATA_WIDTH-1:0] S3_AXI_WDATA,   output wire [STRB_WIDTH-1:0] S3_AXI_WSTRB,
    output wire                  S3_AXI_WLAST,   output wire                  S3_AXI_WVALID,
    input  wire                  S3_AXI_WREADY,
    input  wire [ID_WIDTH-1:0]   S3_AXI_BID,     input  wire [1:0]            S3_AXI_BRESP,
    input  wire                  S3_AXI_BVALID,  output wire                  S3_AXI_BREADY,

    // ── Slave 4: CLINT ────────────────────────────────────────────────────
    output wire [ID_WIDTH-1:0]   S4_AXI_ARID,    output wire [ADDR_WIDTH-1:0] S4_AXI_ARADDR,
    output wire [7:0]            S4_AXI_ARLEN,   output wire [2:0]            S4_AXI_ARSIZE,
    output wire [1:0]            S4_AXI_ARBURST, output wire [2:0]            S4_AXI_ARPROT,
    output wire                  S4_AXI_ARVALID, input  wire                  S4_AXI_ARREADY,
    input  wire [ID_WIDTH-1:0]   S4_AXI_RID,     input  wire [DATA_WIDTH-1:0] S4_AXI_RDATA,
    input  wire [1:0]            S4_AXI_RRESP,   input  wire                  S4_AXI_RLAST,
    input  wire                  S4_AXI_RVALID,  output wire                  S4_AXI_RREADY,
    output wire [ID_WIDTH-1:0]   S4_AXI_AWID,    output wire [ADDR_WIDTH-1:0] S4_AXI_AWADDR,
    output wire [7:0]            S4_AXI_AWLEN,   output wire [2:0]            S4_AXI_AWSIZE,
    output wire [1:0]            S4_AXI_AWBURST, output wire [2:0]            S4_AXI_AWPROT,
    output wire                  S4_AXI_AWVALID, input  wire                  S4_AXI_AWREADY,
    output wire [DATA_WIDTH-1:0] S4_AXI_WDATA,   output wire [STRB_WIDTH-1:0] S4_AXI_WSTRB,
    output wire                  S4_AXI_WLAST,   output wire                  S4_AXI_WVALID,
    input  wire                  S4_AXI_WREADY,
    input  wire [ID_WIDTH-1:0]   S4_AXI_BID,     input  wire [1:0]            S4_AXI_BRESP,
    input  wire                  S4_AXI_BVALID,  output wire                  S4_AXI_BREADY,

    // ── Slave 5: UART ─────────────────────────────────────────────────────
    output wire [ID_WIDTH-1:0]   S5_AXI_ARID,    output wire [ADDR_WIDTH-1:0] S5_AXI_ARADDR,
    output wire [7:0]            S5_AXI_ARLEN,   output wire [2:0]            S5_AXI_ARSIZE,
    output wire [1:0]            S5_AXI_ARBURST, output wire [2:0]            S5_AXI_ARPROT,
    output wire                  S5_AXI_ARVALID, input  wire                  S5_AXI_ARREADY,
    input  wire [ID_WIDTH-1:0]   S5_AXI_RID,     input  wire [DATA_WIDTH-1:0] S5_AXI_RDATA,
    input  wire [1:0]            S5_AXI_RRESP,   input  wire                  S5_AXI_RLAST,
    input  wire                  S5_AXI_RVALID,  output wire                  S5_AXI_RREADY,
    output wire [ID_WIDTH-1:0]   S5_AXI_AWID,    output wire [ADDR_WIDTH-1:0] S5_AXI_AWADDR,
    output wire [7:0]            S5_AXI_AWLEN,   output wire [2:0]            S5_AXI_AWSIZE,
    output wire [1:0]            S5_AXI_AWBURST, output wire [2:0]            S5_AXI_AWPROT,
    output wire                  S5_AXI_AWVALID, input  wire                  S5_AXI_AWREADY,
    output wire [DATA_WIDTH-1:0] S5_AXI_WDATA,   output wire [STRB_WIDTH-1:0] S5_AXI_WSTRB,
    output wire                  S5_AXI_WLAST,   output wire                  S5_AXI_WVALID,
    input  wire                  S5_AXI_WREADY,
    input  wire [ID_WIDTH-1:0]   S5_AXI_BID,     input  wire [1:0]            S5_AXI_BRESP,
    input  wire                  S5_AXI_BVALID,  output wire                  S5_AXI_BREADY
);

    // ────────────────────────────────────────────────────────────────────────
    // Address Decoding
    // ────────────────────────────────────────────────────────────────────────
    wire [2:0] m0_ar_sel, m0_aw_sel;
    wire [2:0] m1_ar_sel, m1_aw_sel;
    wire [2:0] m2_ar_sel, m2_aw_sel;

    axi4_addr_decoder_3m6s #(
        .S0_BASE(S0_BASE), .S0_MASK(S0_MASK),
        .S1_BASE(S1_BASE), .S1_MASK(S1_MASK),
        .S2_BASE(S2_BASE), .S2_MASK(S2_MASK),
        .S3_BASE(S3_BASE), .S3_MASK(S3_MASK),
        .S4_BASE(S4_BASE), .S4_MASK(S4_MASK),
        .S5_BASE(S5_BASE), .S5_MASK(S5_MASK)
    ) u_dec_m0_ar (.addr(M0_AXI_ARADDR), .slave_sel(m0_ar_sel));

    axi4_addr_decoder_3m6s #(
        .S0_BASE(S0_BASE), .S0_MASK(S0_MASK),
        .S1_BASE(S1_BASE), .S1_MASK(S1_MASK),
        .S2_BASE(S2_BASE), .S2_MASK(S2_MASK),
        .S3_BASE(S3_BASE), .S3_MASK(S3_MASK),
        .S4_BASE(S4_BASE), .S4_MASK(S4_MASK),
        .S5_BASE(S5_BASE), .S5_MASK(S5_MASK)
    ) u_dec_m0_aw (.addr(M0_AXI_AWADDR), .slave_sel(m0_aw_sel));

    axi4_addr_decoder_3m6s #(
        .S0_BASE(S0_BASE), .S0_MASK(S0_MASK),
        .S1_BASE(S1_BASE), .S1_MASK(S1_MASK),
        .S2_BASE(S2_BASE), .S2_MASK(S2_MASK),
        .S3_BASE(S3_BASE), .S3_MASK(S3_MASK),
        .S4_BASE(S4_BASE), .S4_MASK(S4_MASK),
        .S5_BASE(S5_BASE), .S5_MASK(S5_MASK)
    ) u_dec_m1_ar (.addr(M1_AXI_ARADDR), .slave_sel(m1_ar_sel));

    axi4_addr_decoder_3m6s #(
        .S0_BASE(S0_BASE), .S0_MASK(S0_MASK),
        .S1_BASE(S1_BASE), .S1_MASK(S1_MASK),
        .S2_BASE(S2_BASE), .S2_MASK(S2_MASK),
        .S3_BASE(S3_BASE), .S3_MASK(S3_MASK),
        .S4_BASE(S4_BASE), .S4_MASK(S4_MASK),
        .S5_BASE(S5_BASE), .S5_MASK(S5_MASK)
    ) u_dec_m1_aw (.addr(M1_AXI_AWADDR), .slave_sel(m1_aw_sel));

    axi4_addr_decoder_3m6s #(
        .S0_BASE(S0_BASE), .S0_MASK(S0_MASK),
        .S1_BASE(S1_BASE), .S1_MASK(S1_MASK),
        .S2_BASE(S2_BASE), .S2_MASK(S2_MASK),
        .S3_BASE(S3_BASE), .S3_MASK(S3_MASK),
        .S4_BASE(S4_BASE), .S4_MASK(S4_MASK),
        .S5_BASE(S5_BASE), .S5_MASK(S5_MASK)
    ) u_dec_m2_ar (.addr(M2_AXI_ARADDR), .slave_sel(m2_ar_sel));

    axi4_addr_decoder_3m6s #(
        .S0_BASE(S0_BASE), .S0_MASK(S0_MASK),
        .S1_BASE(S1_BASE), .S1_MASK(S1_MASK),
        .S2_BASE(S2_BASE), .S2_MASK(S2_MASK),
        .S3_BASE(S3_BASE), .S3_MASK(S3_MASK),
        .S4_BASE(S4_BASE), .S4_MASK(S4_MASK),
        .S5_BASE(S5_BASE), .S5_MASK(S5_MASK)
    ) u_dec_m2_aw (.addr(M2_AXI_AWADDR), .slave_sel(m2_aw_sel));

    // ────────────────────────────────────────────────────────────────────────
    // Demuxed Master request wires for 7 targets (S0..S5 + DECERR S6)
    // ────────────────────────────────────────────────────────────────────────
    genvar i;
    wire [6:0] m0_ar_req, m0_aw_req;
    wire [6:0] m1_ar_req, m1_aw_req;
    wire [6:0] m2_ar_req, m2_aw_req;

    generate
        for (i = 0; i < 7; i = i + 1) begin : gen_demux
            assign m0_ar_req[i] = M0_AXI_ARVALID && (m0_ar_sel == i[2:0]);
            assign m0_aw_req[i] = M0_AXI_AWVALID && (m0_aw_sel == i[2:0]);
            assign m1_ar_req[i] = M1_AXI_ARVALID && (m1_ar_sel == i[2:0]);
            assign m1_aw_req[i] = M1_AXI_AWVALID && (m1_aw_sel == i[2:0]);
            assign m2_ar_req[i] = M2_AXI_ARVALID && (m2_ar_sel == i[2:0]);
            assign m2_aw_req[i] = M2_AXI_AWVALID && (m2_aw_sel == i[2:0]);
        end
    endgenerate

    // Internal arrays for slave mux outputs to masters
    wire [6:0] m0_arready_s, m0_awready_s, m0_wready_s, m0_rvalid_s, m0_bvalid_s, m0_rlast_s;
    wire [6:0] m1_arready_s, m1_awready_s, m1_wready_s, m1_rvalid_s, m1_bvalid_s, m1_rlast_s;
    wire [6:0] m2_arready_s, m2_awready_s, m2_wready_s, m2_rvalid_s, m2_bvalid_s, m2_rlast_s;

    wire [DATA_WIDTH-1:0] m0_rdata_s [6:0];
    wire [DATA_WIDTH-1:0] m1_rdata_s [6:0];
    wire [DATA_WIDTH-1:0] m2_rdata_s [6:0];

    wire [ID_WIDTH-1:0]   m0_rid_s   [6:0];
    wire [ID_WIDTH-1:0]   m1_rid_s   [6:0];
    wire [ID_WIDTH-1:0]   m2_rid_s   [6:0];

    wire [ID_WIDTH-1:0]   m0_bid_s   [6:0];
    wire [ID_WIDTH-1:0]   m1_bid_s   [6:0];
    wire [ID_WIDTH-1:0]   m2_bid_s   [6:0];

    wire [1:0]            m0_rresp_s [6:0];
    wire [1:0]            m1_rresp_s [6:0];
    wire [1:0]            m2_rresp_s [6:0];

    wire [1:0]            m0_bresp_s [6:0];
    wire [1:0]            m1_bresp_s [6:0];
    wire [1:0]            m2_bresp_s [6:0];

    // Master Ready / Valid Aggregation
    assign M0_AXI_ARREADY = |m0_arready_s;
    assign M0_AXI_AWREADY = |m0_awready_s;
    assign M0_AXI_WREADY  = |m0_wready_s;
    assign M0_AXI_RVALID  = |m0_rvalid_s;
    assign M0_AXI_BVALID  = |m0_bvalid_s;

    assign M1_AXI_ARREADY = |m1_arready_s;
    assign M1_AXI_AWREADY = |m1_awready_s;
    assign M1_AXI_WREADY  = |m1_wready_s;
    assign M1_AXI_RVALID  = |m1_rvalid_s;
    assign M1_AXI_BVALID  = |m1_bvalid_s;

    assign M2_AXI_ARREADY = |m2_arready_s;
    assign M2_AXI_AWREADY = |m2_awready_s;
    assign M2_AXI_WREADY  = |m2_wready_s;
    assign M2_AXI_RVALID  = |m2_rvalid_s;
    assign M2_AXI_BVALID  = |m2_bvalid_s;

    // Master Read Response Mux
    reg [DATA_WIDTH-1:0] m0_rdata_mux; reg [ID_WIDTH-1:0] m0_rid_mux; reg [1:0] m0_rresp_mux; reg m0_rlast_mux;
    reg [DATA_WIDTH-1:0] m1_rdata_mux; reg [ID_WIDTH-1:0] m1_rid_mux; reg [1:0] m1_rresp_mux; reg m1_rlast_mux;
    reg [DATA_WIDTH-1:0] m2_rdata_mux; reg [ID_WIDTH-1:0] m2_rid_mux; reg [1:0] m2_rresp_mux; reg m2_rlast_mux;

    reg [ID_WIDTH-1:0] m0_bid_mux; reg [1:0] m0_bresp_mux;
    reg [ID_WIDTH-1:0] m1_bid_mux; reg [1:0] m1_bresp_mux;
    reg [ID_WIDTH-1:0] m2_bid_mux; reg [1:0] m2_bresp_mux;

    integer k;
    always @(*) begin
        m0_rdata_mux = {DATA_WIDTH{1'b0}}; m0_rid_mux = {ID_WIDTH{1'b0}}; m0_rresp_mux = 2'b00; m0_rlast_mux = 1'b0;
        m0_bid_mux   = {ID_WIDTH{1'b0}};   m0_bresp_mux = 2'b00;
        for (k = 0; k < 7; k = k + 1) begin
            if (m0_rvalid_s[k]) begin
                m0_rdata_mux = m0_rdata_s[k]; m0_rid_mux = m0_rid_s[k]; m0_rresp_mux = m0_rresp_s[k]; m0_rlast_mux = m0_rlast_s[k];
            end
            if (m0_bvalid_s[k]) begin
                m0_bid_mux = m0_bid_s[k]; m0_bresp_mux = m0_bresp_s[k];
            end
        end

        m1_rdata_mux = {DATA_WIDTH{1'b0}}; m1_rid_mux = {ID_WIDTH{1'b0}}; m1_rresp_mux = 2'b00; m1_rlast_mux = 1'b0;
        m1_bid_mux   = {ID_WIDTH{1'b0}};   m1_bresp_mux = 2'b00;
        for (k = 0; k < 7; k = k + 1) begin
            if (m1_rvalid_s[k]) begin
                m1_rdata_mux = m1_rdata_s[k]; m1_rid_mux = m1_rid_s[k]; m1_rresp_mux = m1_rresp_s[k]; m1_rlast_mux = m1_rlast_s[k];
            end
            if (m1_bvalid_s[k]) begin
                m1_bid_mux = m1_bid_s[k]; m1_bresp_mux = m1_bresp_s[k];
            end
        end

        m2_rdata_mux = {DATA_WIDTH{1'b0}}; m2_rid_mux = {ID_WIDTH{1'b0}}; m2_rresp_mux = 2'b00; m2_rlast_mux = 1'b0;
        m2_bid_mux   = {ID_WIDTH{1'b0}};   m2_bresp_mux = 2'b00;
        for (k = 0; k < 7; k = k + 1) begin
            if (m2_rvalid_s[k]) begin
                m2_rdata_mux = m2_rdata_s[k]; m2_rid_mux = m2_rid_s[k]; m2_rresp_mux = m2_rresp_s[k]; m2_rlast_mux = m2_rlast_s[k];
            end
            if (m2_bvalid_s[k]) begin
                m2_bid_mux = m2_bid_s[k]; m2_bresp_mux = m2_bresp_s[k];
            end
        end
    end

    assign M0_AXI_RDATA = m0_rdata_mux; assign M0_AXI_RID = m0_rid_mux; assign M0_AXI_RRESP = m0_rresp_mux; assign M0_AXI_RLAST = m0_rlast_mux;
    assign M0_AXI_BID   = m0_bid_mux;   assign M0_AXI_BRESP = m0_bresp_mux;

    assign M1_AXI_RDATA = m1_rdata_mux; assign M1_AXI_RID = m1_rid_mux; assign M1_AXI_RRESP = m1_rresp_mux; assign M1_AXI_RLAST = m1_rlast_mux;
    assign M1_AXI_BID   = m1_bid_mux;   assign M1_AXI_BRESP = m1_bresp_mux;

    assign M2_AXI_RDATA = m2_rdata_mux; assign M2_AXI_RID = m2_rid_mux; assign M2_AXI_RRESP = m2_rresp_mux; assign M2_AXI_RLAST = m2_rlast_mux;
    assign M2_AXI_BID   = m2_bid_mux;   assign M2_AXI_BRESP = m2_bresp_mux;

    // ────────────────────────────────────────────────────────────────────────
    // Instantiate 7 Slave Muxes: S0..S5 + DECERR
    // ────────────────────────────────────────────────────────────────────────

    // Macro for connecting a slave port
    `define INST_SLAVE_MUX(IDX, S_PREFIX) \
    axi4_master_mux_3m #( \
        .ID_WIDTH(ID_WIDTH), .DATA_WIDTH(DATA_WIDTH), .ADDR_WIDTH(ADDR_WIDTH) \
    ) u_mux_s``IDX ( \
        .clk(clk), .rst_n(rst_n), \
        .m0_arid(M0_AXI_ARID), .m0_araddr(M0_AXI_ARADDR), .m0_arlen(M0_AXI_ARLEN), .m0_arsize(M0_AXI_ARSIZE), .m0_arburst(M0_AXI_ARBURST), .m0_arprot(M0_AXI_ARPROT), .m0_arvalid(m0_ar_req[IDX]), .m0_arready(m0_arready_s[IDX]), \
        .m0_rid(m0_rid_s[IDX]), .m0_rdata(m0_rdata_s[IDX]), .m0_rresp(m0_rresp_s[IDX]), .m0_rlast(m0_rlast_s[IDX]), .m0_rvalid(m0_rvalid_s[IDX]), .m0_rready(M0_AXI_RREADY), \
        .m0_awid(M0_AXI_AWID), .m0_awaddr(M0_AXI_AWADDR), .m0_awlen(M0_AXI_AWLEN), .m0_awsize(M0_AXI_AWSIZE), .m0_awburst(M0_AXI_AWBURST), .m0_awprot(M0_AXI_AWPROT), .m0_awvalid(m0_aw_req[IDX]), .m0_awready(m0_awready_s[IDX]), \
        .m0_wdata(M0_AXI_WDATA), .m0_wstrb(M0_AXI_WSTRB), .m0_wlast(M0_AXI_WLAST), .m0_wvalid(M0_AXI_WVALID), .m0_wready(m0_wready_s[IDX]), \
        .m0_bid(m0_bid_s[IDX]), .m0_bresp(m0_bresp_s[IDX]), .m0_bvalid(m0_bvalid_s[IDX]), .m0_bready(M0_AXI_BREADY), \
        .m1_arid(M1_AXI_ARID), .m1_araddr(M1_AXI_ARADDR), .m1_arlen(M1_AXI_ARLEN), .m1_arsize(M1_AXI_ARSIZE), .m1_arburst(M1_AXI_ARBURST), .m1_arprot(M1_AXI_ARPROT), .m1_arvalid(m1_ar_req[IDX]), .m1_arready(m1_arready_s[IDX]), \
        .m1_rid(m1_rid_s[IDX]), .m1_rdata(m1_rdata_s[IDX]), .m1_rresp(m1_rresp_s[IDX]), .m1_rlast(m1_rlast_s[IDX]), .m1_rvalid(m1_rvalid_s[IDX]), .m1_rready(M1_AXI_RREADY), \
        .m1_awid(M1_AXI_AWID), .m1_awaddr(M1_AXI_AWADDR), .m1_awlen(M1_AXI_AWLEN), .m1_awsize(M1_AXI_AWSIZE), .m1_awburst(M1_AXI_AWBURST), .m1_awprot(M1_AXI_AWPROT), .m1_awvalid(m1_aw_req[IDX]), .m1_awready(m1_awready_s[IDX]), \
        .m1_wdata(M1_AXI_WDATA), .m1_wstrb(M1_AXI_WSTRB), .m1_wlast(M1_AXI_WLAST), .m1_wvalid(M1_AXI_WVALID), .m1_wready(m1_wready_s[IDX]), \
        .m1_bid(m1_bid_s[IDX]), .m1_bresp(m1_bresp_s[IDX]), .m1_bvalid(m1_bvalid_s[IDX]), .m1_bready(M1_AXI_BREADY), \
        .m2_arid(M2_AXI_ARID), .m2_araddr(M2_AXI_ARADDR), .m2_arlen(M2_AXI_ARLEN), .m2_arsize(M2_AXI_ARSIZE), .m2_arburst(M2_AXI_ARBURST), .m2_arprot(M2_AXI_ARPROT), .m2_arvalid(m2_ar_req[IDX]), .m2_arready(m2_arready_s[IDX]), \
        .m2_rid(m2_rid_s[IDX]), .m2_rdata(m2_rdata_s[IDX]), .m2_rresp(m2_rresp_s[IDX]), .m2_rlast(m2_rlast_s[IDX]), .m2_rvalid(m2_rvalid_s[IDX]), .m2_rready(M2_AXI_RREADY), \
        .m2_awid(M2_AXI_AWID), .m2_awaddr(M2_AXI_AWADDR), .m2_awlen(M2_AXI_AWLEN), .m2_awsize(M2_AXI_AWSIZE), .m2_awburst(M2_AXI_AWBURST), .m2_awprot(M2_AXI_AWPROT), .m2_awvalid(m2_aw_req[IDX]), .m2_awready(m2_awready_s[IDX]), \
        .m2_wdata(M2_AXI_WDATA), .m2_wstrb(M2_AXI_WSTRB), .m2_wlast(M2_AXI_WLAST), .m2_wvalid(M2_AXI_WVALID), .m2_wready(m2_wready_s[IDX]), \
        .m2_bid(m2_bid_s[IDX]), .m2_bresp(m2_bresp_s[IDX]), .m2_bvalid(m2_bvalid_s[IDX]), .m2_bready(M2_AXI_BREADY), \
        .s_arid(S_PREFIX``_AXI_ARID), .s_araddr(S_PREFIX``_AXI_ARADDR), .s_arlen(S_PREFIX``_AXI_ARLEN), .s_arsize(S_PREFIX``_AXI_ARSIZE), .s_arburst(S_PREFIX``_AXI_ARBURST), .s_arprot(S_PREFIX``_AXI_ARPROT), .s_arvalid(S_PREFIX``_AXI_ARVALID), .s_arready(S_PREFIX``_AXI_ARREADY), \
        .s_rid(S_PREFIX``_AXI_RID), .s_rdata(S_PREFIX``_AXI_RDATA), .s_rresp(S_PREFIX``_AXI_RRESP), .s_rlast(S_PREFIX``_AXI_RLAST), .s_rvalid(S_PREFIX``_AXI_RVALID), .s_rready(S_PREFIX``_AXI_RREADY), \
        .s_awid(S_PREFIX``_AXI_AWID), .s_awaddr(S_PREFIX``_AXI_AWADDR), .s_awlen(S_PREFIX``_AXI_AWLEN), .s_awsize(S_PREFIX``_AXI_AWSIZE), .s_awburst(S_PREFIX``_AXI_AWBURST), .s_awprot(S_PREFIX``_AXI_AWPROT), .s_awvalid(S_PREFIX``_AXI_AWVALID), .s_awready(S_PREFIX``_AXI_AWREADY), \
        .s_wdata(S_PREFIX``_AXI_WDATA), .s_wstrb(S_PREFIX``_AXI_WSTRB), .s_wlast(S_PREFIX``_AXI_WLAST), .s_wvalid(S_PREFIX``_AXI_WVALID), .s_wready(S_PREFIX``_AXI_WREADY), \
        .s_bid(S_PREFIX``_AXI_BID), .s_bresp(S_PREFIX``_AXI_BRESP), .s_bvalid(S_PREFIX``_AXI_BVALID), .s_bready(S_PREFIX``_AXI_BREADY) \
    );

    `INST_SLAVE_MUX(0, S0)
    `INST_SLAVE_MUX(1, S1)
    `INST_SLAVE_MUX(2, S2)
    `INST_SLAVE_MUX(3, S3)
    `INST_SLAVE_MUX(4, S4)
    `INST_SLAVE_MUX(5, S5)

    // Slave 6: DECERR Slave
    wire [ID_WIDTH-1:0]   dec_AXI_ARID, dec_AXI_AWID, dec_AXI_BID, dec_AXI_RID;
    wire [ADDR_WIDTH-1:0] dec_AXI_ARADDR, dec_AXI_AWADDR;
    wire [7:0]            dec_AXI_ARLEN, dec_AXI_AWLEN;
    wire [2:0]            dec_AXI_ARSIZE, dec_AXI_AWSIZE;
    wire [1:0]            dec_AXI_ARBURST, dec_AXI_AWBURST;
    wire [2:0]            dec_AXI_ARPROT, dec_AXI_AWPROT;
    wire                  dec_AXI_ARVALID, dec_AXI_ARREADY;
    wire                  dec_AXI_AWVALID, dec_AXI_AWREADY;
    wire [DATA_WIDTH-1:0] dec_AXI_WDATA;
    wire [STRB_WIDTH-1:0] dec_AXI_WSTRB;
    wire                  dec_AXI_WLAST, dec_AXI_WVALID, dec_AXI_WREADY;
    wire [DATA_WIDTH-1:0] dec_AXI_RDATA;
    wire [1:0]            dec_AXI_RRESP, dec_AXI_BRESP;
    wire                  dec_AXI_RLAST, dec_AXI_RVALID, dec_AXI_RREADY;
    wire                  dec_AXI_BVALID, dec_AXI_BREADY;

    `INST_SLAVE_MUX(6, dec)

    axi4_decerr_slave #(
        .ID_WIDTH(ID_WIDTH), .ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH)
    ) u_decerr (
        .clk(clk), .rst_n(rst_n),
        .s_arid(dec_AXI_ARID), .s_araddr(dec_AXI_ARADDR), .s_arlen(dec_AXI_ARLEN), .s_arvalid(dec_AXI_ARVALID), .s_arready(dec_AXI_ARREADY),
        .s_rid(dec_AXI_RID), .s_rdata(dec_AXI_RDATA), .s_rresp(dec_AXI_RRESP), .s_rlast(dec_AXI_RLAST), .s_rvalid(dec_AXI_RVALID), .s_rready(dec_AXI_RREADY),
        .s_awid(dec_AXI_AWID), .s_awaddr(dec_AXI_AWADDR), .s_awlen(dec_AXI_AWLEN), .s_awvalid(dec_AXI_AWVALID), .s_awready(dec_AXI_AWREADY),
        .s_wlast(dec_AXI_WLAST), .s_wvalid(dec_AXI_WVALID), .s_wready(dec_AXI_WREADY),
        .s_bid(dec_AXI_BID), .s_bresp(dec_AXI_BRESP), .s_bvalid(dec_AXI_BVALID), .s_bready(dec_AXI_BREADY)
    );

endmodule
