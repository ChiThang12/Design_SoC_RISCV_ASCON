`timescale 1ns/1ps

// Isolates architectural JAL redirect from cache behavior.
module tb_h3_cpu_jal;
    reg clk = 1'b0;
    reg rst = 1'b1;
    wire [31:0] imem_addr;
    wire imem_valid;
    wire [31:0] dcache_addr;
    wire [31:0] dcache_wdata;
    wire [3:0] dcache_wstrb;
    wire dcache_req;
    wire dcache_we;
    reg [31:0] imem [0:63];
    reg [31:0] dmem [0:63];

    always #5 clk = ~clk;

    riscv_cpu_core dut (
        .clk(clk), .rst(rst),
        .imem_addr(imem_addr), .imem_valid(imem_valid),
        .imem_rdata(imem[imem_addr[7:2]]), .imem_ready(imem_valid),
        .dcache_addr(dcache_addr), .dcache_wdata(dcache_wdata),
        .dcache_wstrb(dcache_wstrb), .dcache_req(dcache_req),
        .dcache_we(dcache_we), .dcache_rdata(dmem[dcache_addr[7:2]]),
        .dcache_ready(dcache_req), .dcache_fence_type(),
        .external_irq(1'b0), .timer_irq(1'b0), .sw_irq(1'b0),
        .wfi_wake_event(1'b0),
        .debug_haltreq(1'b0), .debug_resumereq(1'b0),
        .debug_halted(), .debug_running(), .cpu_wfi_o(),
        .perf_stall_o(), .perf_instr_ret_o()
    );

    integer i;
    always @(posedge clk)
        if (dcache_req && dcache_we)
            dmem[dcache_addr[7:2]] <= dcache_wdata;

    initial begin
        for (i = 0; i < 64; i = i + 1) begin
            imem[i] = 32'h00000013;
            dmem[i] = 32'd0;
        end
        imem[0] = 32'h0ff00093; // addi x1,x0,255
        imem[1] = 32'h10000137; // lui x2,0x10000
        imem[2] = 32'h0100006f; // jal x0,+16 -> 0x18
        imem[3] = 32'h0aa00093; // poison: must be flushed
        imem[6] = 32'h00112023; // sw x1,0(x2)
        imem[7] = 32'h10500073; // wfi
        repeat (2) @(posedge clk);
        rst = 1'b0;
        repeat (100) @(posedge clk);
        if (dmem[0] !== 32'h000000ff)
            $fatal(1, "JAL redirect failed: dmem=%h", dmem[0]);
        $display("[PASS] CPU JAL redirect and pipeline flush");
        $finish;
    end

endmodule
