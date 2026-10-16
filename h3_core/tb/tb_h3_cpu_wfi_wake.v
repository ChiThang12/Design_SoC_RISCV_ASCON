`timescale 1ns/1ps

// A FIFO-level wake must resume after WFI without creating an interrupt trap.
module tb_h3_cpu_wfi_wake;
    reg clk = 1'b0;
    reg rst = 1'b1;
    reg wfi_wake_event = 1'b0;
    wire [31:0] imem_addr, dcache_addr, dcache_wdata;
    wire imem_valid, dcache_req, dcache_we, cpu_wfi;
    wire [3:0] dcache_wstrb;
    reg [31:0] imem [0:63];
    reg [31:0] dmem [0:63];
    integer i;

    always #5 clk = ~clk;

    riscv_cpu_core dut (
        .clk(clk), .rst(rst), .imem_addr(imem_addr), .imem_valid(imem_valid),
        .imem_rdata(imem[imem_addr[7:2]]), .imem_ready(imem_valid),
        .dcache_addr(dcache_addr), .dcache_wdata(dcache_wdata), .dcache_wstrb(dcache_wstrb),
        .dcache_req(dcache_req), .dcache_we(dcache_we), .dcache_rdata(dmem[dcache_addr[7:2]]),
        .dcache_ready(dcache_req), .dcache_fence_type(),
        .external_irq(1'b0), .timer_irq(1'b0), .sw_irq(1'b0),
        .wfi_wake_event(wfi_wake_event),
        .debug_haltreq(1'b0), .debug_resumereq(1'b0), .debug_halted(), .debug_running(),
        .cpu_wfi_o(cpu_wfi), .perf_stall_o(), .perf_instr_ret_o()
    );

    always @(posedge clk)
        if (dcache_req && dcache_we)
            dmem[dcache_addr[7:2]] <= dcache_wdata;

    initial begin
        for (i = 0; i < 64; i = i + 1) begin
            imem[i] = 32'h00000013;
            dmem[i] = 32'd0;
        end
        imem[0] = 32'h10000137; // lui x2,0x10000
        imem[1] = 32'h10500073; // wfi
        imem[2] = 32'h05a00193; // addi x3,x0,90
        imem[3] = 32'h00312023; // sw x3,0(x2)
        imem[4] = 32'h10500073; // remain asleep after the proof store

        repeat (2) @(posedge clk);
        rst = 1'b0;
        wait (cpu_wfi === 1'b1);
        repeat (8) @(posedge clk);
        if (dmem[0] !== 32'd0)
            $fatal(1, "CPU executed past WFI before wake: dmem=%h", dmem[0]);

        wfi_wake_event = 1'b1;
        repeat (2) @(posedge clk);
        wfi_wake_event = 1'b0;
        repeat (80) @(posedge clk);
        if (dmem[0] !== 32'h0000005a)
            $fatal(1, "level WFI wake did not resume normal execution: dmem=%h", dmem[0]);
        $display("[PASS] CPU resumes from level WFI wake without IRQ");
        $finish;
    end
endmodule
