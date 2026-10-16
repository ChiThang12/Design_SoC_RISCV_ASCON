`timescale 1ns/1ps

// Same call/return as the ready-always test, with deterministic fetch stalls.
module tb_h3_cpu_call_return_stall;
    reg clk = 1'b0, rst = 1'b1, fetch_ready = 1'b0;
    wire [31:0] imem_addr, dcache_addr, dcache_wdata;
    wire imem_valid, dcache_req, dcache_we;
    wire [3:0] dcache_wstrb;
    reg [31:0] imem [0:63], dmem [0:63];
    always #5 clk = ~clk;
    always @(posedge clk) if (!rst) fetch_ready <= ~fetch_ready;

    riscv_cpu_core dut (
        .clk(clk), .rst(rst), .imem_addr(imem_addr), .imem_valid(imem_valid),
        .imem_rdata(imem[imem_addr[7:2]]), .imem_ready(fetch_ready),
        .dcache_addr(dcache_addr), .dcache_wdata(dcache_wdata), .dcache_wstrb(dcache_wstrb),
        .dcache_req(dcache_req), .dcache_we(dcache_we), .dcache_rdata(dmem[dcache_addr[7:2]]),
        .dcache_ready(dcache_req), .dcache_fence_type(), .external_irq(1'b0),
        .timer_irq(1'b0), .sw_irq(1'b0), .wfi_wake_event(1'b0),
        .debug_haltreq(1'b0), .debug_resumereq(1'b0),
        .debug_halted(), .debug_running(), .cpu_wfi_o(), .perf_stall_o(), .perf_instr_ret_o()
    );
    integer i;
    always @(posedge clk) if (dcache_req && dcache_we) dmem[dcache_addr[7:2]] <= dcache_wdata;
    initial begin
        for (i=0;i<64;i=i+1) begin imem[i]=32'h13; dmem[i]=0; end
        imem[0]=32'h05a00193; imem[1]=32'h10000137; imem[2]=32'h010000ef;
        imem[3]=32'h00312023; imem[4]=32'h10500073; imem[6]=32'h00008067;
        repeat(2) @(posedge clk); rst=0;
        repeat(300) @(posedge clk);
        if (dmem[0] !== 32'h5a) $fatal(1,"stalled call-return failed: %h",dmem[0]);
        $display("[PASS] CPU call-return survives fetch stalls"); $finish;
    end
endmodule
