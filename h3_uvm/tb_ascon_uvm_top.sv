`timescale 1ns/1ps

module tb_ascon_uvm_top;
    import uvm_pkg::*;
    import ascon_uvm_pkg::*;

    logic clk = 1'b0;
    always #5 clk = ~clk; // 100 MHz reference clock

    ascon_uvm_if vif(clk);

    ascon_ip_top #(
        .G_COMB_RND_128(4),
        .G_COMB_RND_128A(4),
        .G_SBOX_PIPELINE(0),
        .G_DUAL_RATE(1),
        .RD_FIFO_DEPTH(64),
        .WR_FIFO_DEPTH(128),
        .AUTH_STAGE_BEATS(1024)
    ) dut (
        .clk(clk),
        .rst_n(vif.rst_n),
        .S_AXI_AWID(vif.S_AXI_AWID), .S_AXI_AWADDR(vif.S_AXI_AWADDR), .S_AXI_AWLEN(vif.S_AXI_AWLEN),
        .S_AXI_AWSIZE(vif.S_AXI_AWSIZE), .S_AXI_AWBURST(vif.S_AXI_AWBURST), .S_AXI_AWPROT(vif.S_AXI_AWPROT),
        .S_AXI_AWVALID(vif.S_AXI_AWVALID), .S_AXI_AWREADY(vif.S_AXI_AWREADY),
        .S_AXI_WDATA(vif.S_AXI_WDATA), .S_AXI_WSTRB(vif.S_AXI_WSTRB), .S_AXI_WLAST(vif.S_AXI_WLAST),
        .S_AXI_WVALID(vif.S_AXI_WVALID), .S_AXI_WREADY(vif.S_AXI_WREADY),
        .S_AXI_BID(vif.S_AXI_BID), .S_AXI_BRESP(vif.S_AXI_BRESP), .S_AXI_BVALID(vif.S_AXI_BVALID),
        .S_AXI_BREADY(vif.S_AXI_BREADY),
        .S_AXI_ARID(vif.S_AXI_ARID), .S_AXI_ARADDR(vif.S_AXI_ARADDR), .S_AXI_ARLEN(vif.S_AXI_ARLEN),
        .S_AXI_ARSIZE(vif.S_AXI_ARSIZE), .S_AXI_ARBURST(vif.S_AXI_ARBURST), .S_AXI_ARPROT(vif.S_AXI_ARPROT),
        .S_AXI_ARVALID(vif.S_AXI_ARVALID), .S_AXI_ARREADY(vif.S_AXI_ARREADY),
        .S_AXI_RID(vif.S_AXI_RID), .S_AXI_RDATA(vif.S_AXI_RDATA), .S_AXI_RRESP(vif.S_AXI_RRESP),
        .S_AXI_RLAST(vif.S_AXI_RLAST), .S_AXI_RVALID(vif.S_AXI_RVALID), .S_AXI_RREADY(vif.S_AXI_RREADY),
        .M_AXI_AWID(vif.M_AXI_AWID), .M_AXI_AWADDR(vif.M_AXI_AWADDR), .M_AXI_AWLEN(vif.M_AXI_AWLEN),
        .M_AXI_AWSIZE(vif.M_AXI_AWSIZE), .M_AXI_AWBURST(vif.M_AXI_AWBURST), .M_AXI_AWCACHE(vif.M_AXI_AWCACHE),
        .M_AXI_AWPROT(vif.M_AXI_AWPROT), .M_AXI_AWVALID(vif.M_AXI_AWVALID), .M_AXI_AWREADY(vif.M_AXI_AWREADY),
        .M_AXI_WDATA(vif.M_AXI_WDATA), .M_AXI_WSTRB(vif.M_AXI_WSTRB), .M_AXI_WLAST(vif.M_AXI_WLAST),
        .M_AXI_WVALID(vif.M_AXI_WVALID), .M_AXI_WREADY(vif.M_AXI_WREADY),
        .M_AXI_BID(vif.M_AXI_BID), .M_AXI_BRESP(vif.M_AXI_BRESP), .M_AXI_BVALID(vif.M_AXI_BVALID),
        .M_AXI_BREADY(vif.M_AXI_BREADY),
        .M_AXI_ARID(vif.M_AXI_ARID), .M_AXI_ARADDR(vif.M_AXI_ARADDR), .M_AXI_ARLEN(vif.M_AXI_ARLEN),
        .M_AXI_ARSIZE(vif.M_AXI_ARSIZE), .M_AXI_ARBURST(vif.M_AXI_ARBURST), .M_AXI_ARCACHE(vif.M_AXI_ARCACHE),
        .M_AXI_ARPROT(vif.M_AXI_ARPROT), .M_AXI_ARVALID(vif.M_AXI_ARVALID), .M_AXI_ARREADY(vif.M_AXI_ARREADY),
        .M_AXI_RID(vif.M_AXI_RID), .M_AXI_RDATA(vif.M_AXI_RDATA), .M_AXI_RRESP(vif.M_AXI_RRESP),
        .M_AXI_RLAST(vif.M_AXI_RLAST), .M_AXI_RVALID(vif.M_AXI_RVALID), .M_AXI_RREADY(vif.M_AXI_RREADY),
        .DC_SNOOP_ADDR(), .DC_SNOOP_CMD(), .DC_SNOOP_REQ_VALID(), .DC_SNOOP_REQ_READY(1'b1),
        .DC_SNOOP_RESP_VALID(1'b0), .DC_SNOOP_RESP_HIT(1'b0), .DC_SNOOP_RESP_DATA(128'd0),
        .o_tag(vif.o_tag), .o_tag_valid(vif.o_tag_valid), .o_busy(vif.o_busy),
        .o_done(vif.o_done), .o_tag_fail(vif.o_tag_fail), .o_context_id(vif.o_context_id),
        .irq(vif.irq)
    );

    initial begin
        vif.rst_n = 1'b0;
        repeat (5) @(posedge clk);
        vif.rst_n = 1'b1;
    end

    initial begin
        uvm_config_db#(virtual ascon_uvm_if)::set(null, "*", "vif", vif);
        run_test("ascon_throughput_test");
    end
endmodule
