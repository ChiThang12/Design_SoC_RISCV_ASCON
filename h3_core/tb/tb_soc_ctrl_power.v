`timescale 1ns/1ps

module tb_soc_ctrl_power;
    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg [3:0] awid = 4'd0;
    reg [31:0] awaddr = 32'd0;
    reg [7:0] awlen = 8'd0;
    reg [2:0] awsize = 3'd2;
    reg [1:0] awburst = 2'b01;
    reg [2:0] awprot = 3'd0;
    reg awvalid = 1'b0;
    wire awready;
    reg [31:0] wdata = 32'd0;
    reg [3:0] wstrb = 4'hF;
    reg wlast = 1'b1;
    reg wvalid = 1'b0;
    wire wready;
    wire [3:0] bid;
    wire [1:0] bresp;
    wire bvalid;
    reg bready = 1'b1;
    reg [3:0] arid = 4'd0;
    reg [31:0] araddr = 32'd0;
    reg [7:0] arlen = 8'd0;
    reg [2:0] arsize = 3'd2;
    reg [1:0] arburst = 2'b01;
    reg [2:0] arprot = 3'd0;
    reg arvalid = 1'b0;
    wire arready;
    wire [3:0] rid;
    wire [31:0] rdata;
    wire [1:0] rresp;
    wire rlast, rvalid;
    reg rready = 1'b1;
    wire power_eco_mode, power_counter_clear, power_counter_enable;
    wire irq_out, soft_rst_pulse;

    always #5 clk = ~clk;

    soc_ctrl_slave dut (
        .clk(clk), .rst_n(rst_n),
        .S_AXI_AWID(awid), .S_AXI_AWADDR(awaddr), .S_AXI_AWLEN(awlen), .S_AXI_AWSIZE(awsize), .S_AXI_AWBURST(awburst), .S_AXI_AWPROT(awprot), .S_AXI_AWVALID(awvalid), .S_AXI_AWREADY(awready),
        .S_AXI_WDATA(wdata), .S_AXI_WSTRB(wstrb), .S_AXI_WLAST(wlast), .S_AXI_WVALID(wvalid), .S_AXI_WREADY(wready),
        .S_AXI_BID(bid), .S_AXI_BRESP(bresp), .S_AXI_BVALID(bvalid), .S_AXI_BREADY(bready),
        .S_AXI_ARID(arid), .S_AXI_ARADDR(araddr), .S_AXI_ARLEN(arlen), .S_AXI_ARSIZE(arsize), .S_AXI_ARBURST(arburst), .S_AXI_ARPROT(arprot), .S_AXI_ARVALID(arvalid), .S_AXI_ARREADY(arready),
        .S_AXI_RID(rid), .S_AXI_RDATA(rdata), .S_AXI_RRESP(rresp), .S_AXI_RLAST(rlast), .S_AXI_RVALID(rvalid), .S_AXI_RREADY(rready),
        .icache_hits(32'd0), .icache_misses(32'd0), .dcache_hits(32'd0), .dcache_misses(32'd0), .dcache_writes(32'd0),
        .ascon_irq(1'b0), .uart_irq(1'b0), .gpio_irq(1'b0), .spi_irq(1'b0), .timer_irq(1'b0), .wdt_irq(1'b0),
        .perf_stall_in(1'b0), .perf_instr_ret_in(1'b0),
        .power_eco_idle(1'b1), .power_active_cycles(32'd11), .power_idle_cycles(32'd22), .power_ascon_busy_cycles(32'd33), .power_wake_count(32'd44),
        .power_eco_mode(power_eco_mode), .power_counter_clear(power_counter_clear),
        .power_counter_enable(power_counter_enable),
        .irq_out(irq_out), .soft_rst_pulse(soft_rst_pulse)
    );

    task axi_write;
        input [31:0] addr;
        input [31:0] data;
        begin
            @(posedge clk);
            awaddr <= addr; awvalid <= 1'b1;
            while (!awready) @(posedge clk);
            @(posedge clk); awvalid <= 1'b0;
            wdata <= data; wvalid <= 1'b1;
            while (!wready) @(posedge clk);
            @(posedge clk); wvalid <= 1'b0;
            while (!bvalid) @(posedge clk);
            @(posedge clk);
        end
    endtask

    task axi_read;
        input [31:0] addr;
        output [31:0] data;
        begin
            @(posedge clk);
            araddr <= addr; arvalid <= 1'b1;
            while (!arready) @(posedge clk);
            @(posedge clk); arvalid <= 1'b0;
            while (!rvalid) @(posedge clk);
            data = rdata;
            @(posedge clk);
        end
    endtask

    reg [31:0] read_data;
    initial begin
        repeat (2) @(posedge clk);
        rst_n = 1'b1;
        axi_read(32'h3000_0040, read_data);
        if (read_data != 32'd1) $fatal(1, "POWER_CTRL default must be ECO");
        axi_write(32'h3000_0040, 32'd0);
        axi_read(32'h3000_0040, read_data);
        if (read_data != 32'd0 || power_eco_mode != 1'b0) $fatal(1, "PERF write failed");
        axi_read(32'h3000_0044, read_data);
        if (read_data != 32'd2) $fatal(1, "POWER_STATUS mismatch");
        axi_read(32'h3000_0048, read_data);
        if (read_data != 32'd11) $fatal(1, "POWER_ACTIVE mismatch");
        axi_read(32'h3000_0054, read_data);
        if (read_data != 32'd44) $fatal(1, "POWER_WAKE mismatch");
        // Existing clear command (bit1) starts measurement and latches the
        // counter-enable status in bit2. A normal mode write disables it.
        axi_write(32'h3000_0040, 32'd3);
        axi_read(32'h3000_0040, read_data);
        if (read_data != 32'd5 || !power_counter_enable)
            $fatal(1, "POWER counter auto-enable failed");
        axi_write(32'h3000_0040, 32'd1);
        if (power_counter_enable) $fatal(1, "POWER counter disable failed");
        $display("[PASS] soc_ctrl POWER_CTRL register map");
        $finish;
    end
endmodule
