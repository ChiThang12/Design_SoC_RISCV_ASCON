`timescale 1ns/1ps

module tb_slide_wave2_wfi_icg;
    reg clk_in = 1'b0;
    always #5 clk_in = ~clk_in; // 100 MHz root clock

    reg por_n = 1'b0;
    reg ext_rst_n = 1'b0;
    reg uart_wake_req = 1'b0;

    wire clk_aon, clk_cpu, aon_rst_n, fabric_rst_n, uart_wake_ack;
    wire wake_pending, wake_ack_pulse, reset_released, cpu_gate_request, cpu_clock_enabled;

    wire [31:0] imem_addr, dcache_addr, dcache_wdata;
    wire        imem_valid, dcache_req, dcache_we, cpu_wfi;
    wire [3:0]  dcache_wstrb;

    reg [31:0] imem [0:63];
    reg [31:0] dmem [0:63];
    integer i;

    wire cpu_wake = wake_pending | uart_wake_req;

    h3_aon_clock_reset_ctrl u_aon (
        .clk_in(clk_in),
        .por_n(por_n),
        .ext_rst_n(ext_rst_n),
        .soft_rst_pulse(1'b0),
        .uart_wake_req(uart_wake_req),
        .enable_cpu_gate_i(1'b1),
        .cpu_sleep_i(cpu_wfi),
        .cpu_quiescent_i(~dcache_req),
        .cpu_wake_i(cpu_wake),
        .cpu_wake_ack_i(cpu_wfi == 1'b0),
        .scan_enable_i(1'b0),
        .clk_aon(clk_aon),
        .clk_cpu(clk_cpu),
        .aon_rst_n(aon_rst_n),
        .fabric_rst_n(fabric_rst_n),
        .uart_wake_ack(uart_wake_ack),
        .wake_pending(wake_pending),
        .wake_ack_pulse(wake_ack_pulse),
        .reset_released(reset_released),
        .cpu_gate_request(cpu_gate_request),
        .cpu_clock_enabled(cpu_clock_enabled)
    );

    riscv_cpu_core u_cpu0 (
        .clk(clk_cpu),
        .rst(~fabric_rst_n),
        .imem_addr(imem_addr),
        .imem_valid(imem_valid),
        .imem_rdata(imem[imem_addr[7:2]]),
        .imem_ready(imem_valid),
        .dcache_addr(dcache_addr),
        .dcache_wdata(dcache_wdata),
        .dcache_wstrb(dcache_wstrb),
        .dcache_req(dcache_req),
        .dcache_we(dcache_we),
        .dcache_rdata(dmem[dcache_addr[7:2]]),
        .dcache_ready(dcache_req),
        .dcache_fence_type(),
        .external_irq(1'b0),
        .timer_irq(1'b0),
        .sw_irq(1'b0),
        .wfi_wake_event(cpu_wake),
        .debug_haltreq(1'b0),
        .debug_resumereq(1'b0),
        .debug_halted(),
        .debug_running(),
        .cpu_wfi_o(cpu_wfi),
        .perf_stall_o(),
        .perf_instr_ret_o()
    );

    always @(posedge clk_cpu)
        if (dcache_req && dcache_we)
            dmem[dcache_addr[7:2]] <= dcache_wdata;

    initial begin
        $dumpfile("sim_outputs/slide_waves/wave2_wfi_icg_wake.vcd");
        $dumpvars(0, tb_slide_wave2_wfi_icg);

        for (i = 0; i < 64; i = i + 1) begin
            imem[i] = 32'h00000013;
            dmem[i] = 32'd0;
        end
        imem[0] = 32'h10000137; // lui x2, 0x10000
        imem[1] = 32'h10500073; // wfi (sleep!)
        imem[2] = 32'h05a00193; // addi x3, x0, 90 (0x5a)
        imem[3] = 32'h00312023; // sw x3, 0(x2)
        imem[4] = 32'h10500073; // wfi again

        repeat (4) @(posedge clk_in);
        por_n = 1'b1;
        ext_rst_n = 1'b1;

        // Wait until CPU enters WFI and clk_cpu is gated (stopped)
        wait (cpu_wfi === 1'b1 && cpu_clock_enabled === 1'b0);
        repeat (15) @(posedge clk_in); // 15 cycles with clk_cpu completely flat!

        // AON UART wake event arrives
        uart_wake_req = 1'b1;
        repeat (2) @(posedge clk_in);
        uart_wake_req = 1'b0;

        // Wait for CPU to resume, execute sw x3, 0(x2), and sleep again
        repeat (30) @(posedge clk_in);
        if (dmem[0] !== 32'h0000005a)
            $fatal(1, "CPU did not resume and store 0x5a: dmem[0]=%h", dmem[0]);
        $display("[PASS] Wave 2 WFI + ICG + AON Wake VCD generated! dmem[0]=0x%08x", dmem[0]);
        $finish;
    end
endmodule
