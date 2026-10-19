`timescale 1ns/1ps

// CPU-only ICG proof. The bus/memory models remain on the parent clock just
// like H3 Stage B; only the CPU pipeline clock is stopped after architectural
// WFI plus no outstanding IMEM/DCACHE request.
module tb_h3_cpu_wfi_icg_stageb;
    reg clk = 1'b0;
    reg por_n = 1'b0;
    reg ext_rst_n = 1'b0;
    reg uart_wake_req = 1'b0;
    wire cpu_clk, fabric_rst_n, aon_rst_n, wake_pending;
    wire cpu_wfi, imem_valid, dcache_req, dcache_we;
    wire [31:0] imem_addr, dcache_addr, dcache_wdata;
    wire [3:0] dcache_wstrb;
    wire cpu_gate_request, cpu_clock_enabled;
    reg [31:0] imem [0:63];
    reg [31:0] dmem [0:63];
    integer i;
    integer cpu_edges = 0;

    always #5 clk = ~clk;
    always @(posedge cpu_clk) cpu_edges <= cpu_edges + 1;
    always @(posedge clk)
        if (dcache_req && dcache_we)
            dmem[dcache_addr[7:2]] <= dcache_wdata;

    // This unit model returns instruction data combinationally. imem_valid is
    // an IFU level request, not an outstanding bus transaction; WFI itself is
    // accepted only with the pipeline non-stalled, so DCACHE is the remaining
    // transaction qualifier for this focused proof.
    wire cpu_quiescent = !dcache_req;
    wire cpu_wake_event = uart_wake_req | wake_pending;

    h3_aon_clock_reset_ctrl u_ctrl (
        .clk_in(clk), .por_n(por_n), .ext_rst_n(ext_rst_n),
        .soft_rst_pulse(1'b0), .uart_wake_req(uart_wake_req),
        .enable_cpu_gate_i(1'b1), .cpu_sleep_i(cpu_wfi),
        .cpu_quiescent_i(cpu_quiescent), .cpu_wake_i(cpu_wake_event),
        .cpu_wake_ack_i(!cpu_wfi), .scan_enable_i(1'b0),
        .clk_aon(), .clk_cpu(cpu_clk), .aon_rst_n(aon_rst_n),
        .fabric_rst_n(fabric_rst_n), .uart_wake_ack(),
        .wake_pending(wake_pending), .wake_ack_pulse(), .reset_released(),
        .cpu_gate_request(cpu_gate_request), .cpu_clock_enabled(cpu_clock_enabled)
    );

    riscv_cpu_core dut (
        .clk(cpu_clk), .rst(~fabric_rst_n),
        .imem_addr(imem_addr), .imem_valid(imem_valid),
        .imem_rdata(imem[imem_addr[7:2]]), .imem_ready(imem_valid),
        .dcache_addr(dcache_addr), .dcache_wdata(dcache_wdata),
        .dcache_wstrb(dcache_wstrb), .dcache_req(dcache_req),
        .dcache_we(dcache_we), .dcache_rdata(dmem[dcache_addr[7:2]]),
        .dcache_ready(dcache_req), .dcache_fence_type(),
        .external_irq(1'b0), .timer_irq(1'b0), .sw_irq(1'b0),
        .wfi_wake_event(cpu_wake_event),
        .debug_haltreq(1'b0), .debug_resumereq(1'b0), .debug_halted(), .debug_running(),
        .cpu_wfi_o(cpu_wfi), .perf_stall_o(), .perf_instr_ret_o()
    );

    initial begin
        for (i = 0; i < 64; i = i + 1) begin
            imem[i] = 32'h00000013;
            dmem[i] = 32'd0;
        end
        imem[0] = 32'h10000137; // lui x2,0x10000
        imem[1] = 32'h10500073; // wfi
        imem[2] = 32'h05a00193; // addi x3,x0,90
        imem[3] = 32'h00312023; // sw x3,0(x2)
        imem[4] = 32'h10500073; // WFI again after proof store

        repeat (2) @(posedge clk);
        ext_rst_n = 1'b1;
        por_n = 1'b1;
        wait (cpu_gate_request === 1'b1);
        repeat (2) @(negedge clk); // allow latch to close
        if (cpu_clock_enabled !== 1'b0)
            $fatal(1, "CPU ICG did not close after WFI/quiescence");
        i = cpu_edges;
        repeat (8) @(posedge clk);
        if (cpu_edges != i)
            $fatal(1, "CPU received clocks while ICG was closed");
        if (dmem[0] !== 32'd0)
            $fatal(1, "CPU executed after WFI before wake");

        @(negedge clk);
        uart_wake_req = 1'b1;
        wait (cpu_clock_enabled === 1'b1);
        @(negedge clk);
        uart_wake_req = 1'b0;
        repeat (100) @(posedge clk);
        if (dmem[0] !== 32'h0000005a) begin
            $display("ICG diagnostic: wfi=%b gate_req=%b clk_en=%b wake_pend=%b req=%b imem_valid=%b dreq=%b pc=%h dmem=%h cpu_edges=%0d",
                     cpu_wfi, cpu_gate_request, cpu_clock_enabled, wake_pending,
                     uart_wake_req, imem_valid, dcache_req, dut.pc_if, dmem[0], cpu_edges);
            $fatal(1, "CPU did not resume from gated WFI: dmem=%h", dmem[0]);
        end
        $display("[PASS] CPU-only Stage-B ICG WFI/quiescent/wake protocol");
        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "timeout in CPU-only Stage-B ICG test");
    end
endmodule
