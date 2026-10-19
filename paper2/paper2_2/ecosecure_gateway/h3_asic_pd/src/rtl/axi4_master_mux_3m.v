`timescale 1ns/1ps

// ============================================================================
// axi4_master_mux_3m.v
// Arbitration + Multiplexer for ONE Slave Port from 3 Masters (M0, M1, M2)
// Masters:
//   M0 = ICache
//   M1 = DCache
//   M2 = ASCON DMA
// ============================================================================

module axi4_master_mux_3m #(
    parameter ID_WIDTH   = 4,
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 32,
    parameter STRB_WIDTH = DATA_WIDTH / 8
)(
    input  wire clk,
    input  wire rst_n,

    // Master 0
    input  wire [ID_WIDTH-1:0]   m0_arid,
    input  wire [ADDR_WIDTH-1:0] m0_araddr,
    input  wire [7:0]            m0_arlen,
    input  wire [2:0]            m0_arsize,
    input  wire [1:0]            m0_arburst,
    input  wire [2:0]            m0_arprot,
    input  wire                  m0_arvalid,
    output wire                  m0_arready,
    output wire [ID_WIDTH-1:0]   m0_rid,
    output wire [DATA_WIDTH-1:0] m0_rdata,
    output wire [1:0]            m0_rresp,
    output wire                  m0_rlast,
    output wire                  m0_rvalid,
    input  wire                  m0_rready,
    input  wire [ID_WIDTH-1:0]   m0_awid,
    input  wire [ADDR_WIDTH-1:0] m0_awaddr,
    input  wire [7:0]            m0_awlen,
    input  wire [2:0]            m0_awsize,
    input  wire [1:0]            m0_awburst,
    input  wire [2:0]            m0_awprot,
    input  wire                  m0_awvalid,
    output wire                  m0_awready,
    input  wire [DATA_WIDTH-1:0] m0_wdata,
    input  wire [STRB_WIDTH-1:0] m0_wstrb,
    input  wire                  m0_wlast,
    input  wire                  m0_wvalid,
    output wire                  m0_wready,
    output wire [ID_WIDTH-1:0]   m0_bid,
    output wire [1:0]            m0_bresp,
    output wire                  m0_bvalid,
    input  wire                  m0_bready,

    // Master 1
    input  wire [ID_WIDTH-1:0]   m1_arid,
    input  wire [ADDR_WIDTH-1:0] m1_araddr,
    input  wire [7:0]            m1_arlen,
    input  wire [2:0]            m1_arsize,
    input  wire [1:0]            m1_arburst,
    input  wire [2:0]            m1_arprot,
    input  wire                  m1_arvalid,
    output wire                  m1_arready,
    output wire [ID_WIDTH-1:0]   m1_rid,
    output wire [DATA_WIDTH-1:0] m1_rdata,
    output wire [1:0]            m1_rresp,
    output wire                  m1_rlast,
    output wire                  m1_rvalid,
    input  wire                  m1_rready,
    input  wire [ID_WIDTH-1:0]   m1_awid,
    input  wire [ADDR_WIDTH-1:0] m1_awaddr,
    input  wire [7:0]            m1_awlen,
    input  wire [2:0]            m1_awsize,
    input  wire [1:0]            m1_awburst,
    input  wire [2:0]            m1_awprot,
    input  wire                  m1_awvalid,
    output wire                  m1_awready,
    input  wire [DATA_WIDTH-1:0] m1_wdata,
    input  wire [STRB_WIDTH-1:0] m1_wstrb,
    input  wire                  m1_wlast,
    input  wire                  m1_wvalid,
    output wire                  m1_wready,
    output wire [ID_WIDTH-1:0]   m1_bid,
    output wire [1:0]            m1_bresp,
    output wire                  m1_bvalid,
    input  wire                  m1_bready,

    // Master 2
    input  wire [ID_WIDTH-1:0]   m2_arid,
    input  wire [ADDR_WIDTH-1:0] m2_araddr,
    input  wire [7:0]            m2_arlen,
    input  wire [2:0]            m2_arsize,
    input  wire [1:0]            m2_arburst,
    input  wire [2:0]            m2_arprot,
    input  wire                  m2_arvalid,
    output wire                  m2_arready,
    output wire [ID_WIDTH-1:0]   m2_rid,
    output wire [DATA_WIDTH-1:0] m2_rdata,
    output wire [1:0]            m2_rresp,
    output wire                  m2_rlast,
    output wire                  m2_rvalid,
    input  wire                  m2_rready,
    input  wire [ID_WIDTH-1:0]   m2_awid,
    input  wire [ADDR_WIDTH-1:0] m2_awaddr,
    input  wire [7:0]            m2_awlen,
    input  wire [2:0]            m2_awsize,
    input  wire [1:0]            m2_awburst,
    input  wire [2:0]            m2_awprot,
    input  wire                  m2_awvalid,
    output wire                  m2_awready,
    input  wire [DATA_WIDTH-1:0] m2_wdata,
    input  wire [STRB_WIDTH-1:0] m2_wstrb,
    input  wire                  m2_wlast,
    input  wire                  m2_wvalid,
    output wire                  m2_wready,
    output wire [ID_WIDTH-1:0]   m2_bid,
    output wire [1:0]            m2_bresp,
    output wire                  m2_bvalid,
    input  wire                  m2_bready,

    // Slave Port
    output wire [ID_WIDTH-1:0]   s_arid,
    output wire [ADDR_WIDTH-1:0] s_araddr,
    output wire [7:0]            s_arlen,
    output wire [2:0]            s_arsize,
    output wire [1:0]            s_arburst,
    output wire [2:0]            s_arprot,
    output wire                  s_arvalid,
    input  wire                  s_arready,
    input  wire [ID_WIDTH-1:0]   s_rid,
    input  wire [DATA_WIDTH-1:0] s_rdata,
    input  wire [1:0]            s_rresp,
    input  wire                  s_rlast,
    input  wire                  s_rvalid,
    output wire                  s_rready,
    output wire [ID_WIDTH-1:0]   s_awid,
    output wire [ADDR_WIDTH-1:0] s_awaddr,
    output wire [7:0]            s_awlen,
    output wire [2:0]            s_awsize,
    output wire [1:0]            s_awburst,
    output wire [2:0]            s_awprot,
    output wire                  s_awvalid,
    input  wire                  s_awready,
    output wire [DATA_WIDTH-1:0] s_wdata,
    output wire [STRB_WIDTH-1:0] s_wstrb,
    output wire                  s_wlast,
    output wire                  s_wvalid,
    input  wire                  s_wready,
    input  wire [ID_WIDTH-1:0]   s_bid,
    input  wire [1:0]            s_bresp,
    input  wire                  s_bvalid,
    output wire                  s_bready
);

    reg        read_active;
    reg [1:0]  read_owner;
    reg [1:0]  read_rr_prio;

    reg        write_active;
    reg [1:0]  write_owner;
    reg [1:0]  write_rr_prio;

    // Read arbitration (Round-robin)
    reg [1:0] pick_read;
    reg       pick_read_valid;

    always @(*) begin
        pick_read_valid = 1'b0;
        pick_read       = 2'd0;
        if (!read_active) begin
            case (read_rr_prio)
                2'd0: begin
                    if      (m0_arvalid) begin pick_read = 2'd0; pick_read_valid = 1'b1; end
                    else if (m1_arvalid) begin pick_read = 2'd1; pick_read_valid = 1'b1; end
                    else if (m2_arvalid) begin pick_read = 2'd2; pick_read_valid = 1'b1; end
                end
                2'd1: begin
                    if      (m1_arvalid) begin pick_read = 2'd1; pick_read_valid = 1'b1; end
                    else if (m2_arvalid) begin pick_read = 2'd2; pick_read_valid = 1'b1; end
                    else if (m0_arvalid) begin pick_read = 2'd0; pick_read_valid = 1'b1; end
                end
                default: begin
                    if      (m2_arvalid) begin pick_read = 2'd2; pick_read_valid = 1'b1; end
                    else if (m0_arvalid) begin pick_read = 2'd0; pick_read_valid = 1'b1; end
                    else if (m1_arvalid) begin pick_read = 2'd1; pick_read_valid = 1'b1; end
                end
            endcase
        end
    end

    wire [1:0] current_r_sel = read_active ? read_owner : pick_read;

    assign s_arid    = (current_r_sel == 2'd0) ? m0_arid    : ((current_r_sel == 2'd1) ? m1_arid    : m2_arid);
    assign s_araddr  = (current_r_sel == 2'd0) ? m0_araddr  : ((current_r_sel == 2'd1) ? m1_araddr  : m2_araddr);
    assign s_arlen   = (current_r_sel == 2'd0) ? m0_arlen   : ((current_r_sel == 2'd1) ? m1_arlen   : m2_arlen);
    assign s_arsize  = (current_r_sel == 2'd0) ? m0_arsize  : ((current_r_sel == 2'd1) ? m1_arsize  : m2_arsize);
    assign s_arburst = (current_r_sel == 2'd0) ? m0_arburst : ((current_r_sel == 2'd1) ? m1_arburst : m2_arburst);
    assign s_arprot  = (current_r_sel == 2'd0) ? m0_arprot  : ((current_r_sel == 2'd1) ? m1_arprot  : m2_arprot);
    assign s_arvalid = !read_active && pick_read_valid;

    assign m0_arready = !read_active && pick_read_valid && (pick_read == 2'd0) && s_arready;
    assign m1_arready = !read_active && pick_read_valid && (pick_read == 2'd1) && s_arready;
    assign m2_arready = !read_active && pick_read_valid && (pick_read == 2'd2) && s_arready;

    assign m0_rid    = s_rid;
    assign m0_rdata  = s_rdata;
    assign m0_rresp  = s_rresp;
    assign m0_rlast  = s_rlast;
    assign m0_rvalid = read_active && (read_owner == 2'd0) && s_rvalid;

    assign m1_rid    = s_rid;
    assign m1_rdata  = s_rdata;
    assign m1_rresp  = s_rresp;
    assign m1_rlast  = s_rlast;
    assign m1_rvalid = read_active && (read_owner == 2'd1) && s_rvalid;

    assign m2_rid    = s_rid;
    assign m2_rdata  = s_rdata;
    assign m2_rresp  = s_rresp;
    assign m2_rlast  = s_rlast;
    assign m2_rvalid = read_active && (read_owner == 2'd2) && s_rvalid;

    assign s_rready = read_active ? ((read_owner == 2'd0) ? m0_rready : ((read_owner == 2'd1) ? m1_rready : m2_rready)) : 1'b0;

    // Write arbitration (Round-robin)
    reg [1:0] pick_write;
    reg       pick_write_valid;

    always @(*) begin
        pick_write_valid = 1'b0;
        pick_write       = 2'd0;
        if (!write_active) begin
            case (write_rr_prio)
                2'd0: begin
                    if      (m0_awvalid) begin pick_write = 2'd0; pick_write_valid = 1'b1; end
                    else if (m1_awvalid) begin pick_write = 2'd1; pick_write_valid = 1'b1; end
                    else if (m2_awvalid) begin pick_write = 2'd2; pick_write_valid = 1'b1; end
                end
                2'd1: begin
                    if      (m1_awvalid) begin pick_write = 2'd1; pick_write_valid = 1'b1; end
                    else if (m2_awvalid) begin pick_write = 2'd2; pick_write_valid = 1'b1; end
                    else if (m0_awvalid) begin pick_write = 2'd0; pick_write_valid = 1'b1; end
                end
                default: begin
                    if      (m2_awvalid) begin pick_write = 2'd2; pick_write_valid = 1'b1; end
                    else if (m0_awvalid) begin pick_write = 2'd0; pick_write_valid = 1'b1; end
                    else if (m1_awvalid) begin pick_write = 2'd1; pick_write_valid = 1'b1; end
                end
            endcase
        end
    end

    wire [1:0] current_w_sel = write_active ? write_owner : pick_write;

    assign s_awid    = (current_w_sel == 2'd0) ? m0_awid    : ((current_w_sel == 2'd1) ? m1_awid    : m2_awid);
    assign s_awaddr  = (current_w_sel == 2'd0) ? m0_awaddr  : ((current_w_sel == 2'd1) ? m1_awaddr  : m2_awaddr);
    assign s_awlen   = (current_w_sel == 2'd0) ? m0_awlen   : ((current_w_sel == 2'd1) ? m1_awlen   : m2_awlen);
    assign s_awsize  = (current_w_sel == 2'd0) ? m0_awsize  : ((current_w_sel == 2'd1) ? m1_awsize  : m2_awsize);
    assign s_awburst = (current_w_sel == 2'd0) ? m0_awburst : ((current_w_sel == 2'd1) ? m1_awburst : m2_awburst);
    assign s_awprot  = (current_w_sel == 2'd0) ? m0_awprot  : ((current_w_sel == 2'd1) ? m1_awprot  : m2_awprot);
    assign s_awvalid = !write_active && pick_write_valid;

    assign m0_awready = !write_active && pick_write_valid && (pick_write == 2'd0) && s_awready;
    assign m1_awready = !write_active && pick_write_valid && (pick_write == 2'd1) && s_awready;
    assign m2_awready = !write_active && pick_write_valid && (pick_write == 2'd2) && s_awready;

    assign s_wdata  = (write_owner == 2'd0) ? m0_wdata  : ((write_owner == 2'd1) ? m1_wdata  : m2_wdata);
    assign s_wstrb  = (write_owner == 2'd0) ? m0_wstrb  : ((write_owner == 2'd1) ? m1_wstrb  : m2_wstrb);
    assign s_wlast  = (write_owner == 2'd0) ? m0_wlast  : ((write_owner == 2'd1) ? m1_wlast  : m2_wlast);
    assign s_wvalid = write_active && ((write_owner == 2'd0) ? m0_wvalid : ((write_owner == 2'd1) ? m1_wvalid : m2_wvalid));

    assign m0_wready = write_active && (write_owner == 2'd0) && s_wready;
    assign m1_wready = write_active && (write_owner == 2'd1) && s_wready;
    assign m2_wready = write_active && (write_owner == 2'd2) && s_wready;

    assign m0_bid    = s_bid;
    assign m0_bresp  = s_bresp;
    assign m0_bvalid = write_active && (write_owner == 2'd0) && s_bvalid;

    assign m1_bid    = s_bid;
    assign m1_bresp  = s_bresp;
    assign m1_bvalid = write_active && (write_owner == 2'd1) && s_bvalid;

    assign m2_bid    = s_bid;
    assign m2_bresp  = s_bresp;
    assign m2_bvalid = write_active && (write_owner == 2'd2) && s_bvalid;

    assign s_bready = write_active ? ((write_owner == 2'd0) ? m0_bready : ((write_owner == 2'd1) ? m1_bready : m2_bready)) : 1'b0;

    // FSM & Priority updates
    // Read arbitration feeds the DMEM BRAM address path, so reset is sync.
    always @(posedge clk) begin
        if (!rst_n) begin
            read_active   <= 1'b0;
            read_owner    <= 2'd0;
            read_rr_prio  <= 2'd0;
            write_active  <= 1'b0;
            write_owner   <= 2'd0;
            write_rr_prio <= 2'd0;
        end else begin
            if (!read_active) begin
                if (s_arvalid && s_arready) begin
                    read_active  <= 1'b1;
                    read_owner   <= pick_read;
                    read_rr_prio <= (pick_read == 2'd2) ? 2'd0 : (pick_read + 2'd1);
                end
            end else if (s_rvalid && s_rready && s_rlast) begin
                read_active <= 1'b0;
            end

            if (!write_active) begin
                if (s_awvalid && s_awready) begin
                    write_active  <= 1'b1;
                    write_owner   <= pick_write;
                    write_rr_prio <= (pick_write == 2'd2) ? 2'd0 : (pick_write + 2'd1);
                end
            end else if (s_bvalid && s_bready) begin
                write_active <= 1'b0;
            end
        end
    end

endmodule
