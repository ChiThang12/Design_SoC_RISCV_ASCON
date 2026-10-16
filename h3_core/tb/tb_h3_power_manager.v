`timescale 1ns/1ps

module tb_h3_power_manager;
    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg eco_mode = 1'b1;
    reg counter_clear = 1'b0;
    reg counter_enable = 1'b0;
    reg cpu_wfi = 1'b1;
    reg uart_active = 1'b0;
    reg ascon_busy = 1'b0;
    reg uart_irq = 1'b0;
    reg ascon_irq = 1'b0;
    wire eco_idle;
    wire [31:0] active_cycles, idle_cycles, ascon_busy_cycles, wake_count;
    reg [31:0] active_start, idle_start, busy_start;

    always #5 clk = ~clk;

    h3_power_manager dut (
        .clk(clk), .rst_n(rst_n), .eco_mode(eco_mode), .counter_clear(counter_clear),
        .counter_enable(counter_enable),
        .cpu_wfi(cpu_wfi), .uart_active(uart_active), .ascon_busy(ascon_busy),
        .uart_irq(uart_irq), .ascon_irq(ascon_irq), .eco_idle(eco_idle),
        .active_cycles(active_cycles), .idle_cycles(idle_cycles),
        .ascon_busy_cycles(ascon_busy_cycles), .wake_count(wake_count)
    );

    task expect32;
        input [31:0] actual;
        input [31:0] expected;
        input [127:0] name;
        begin
            if (actual !== expected) begin
                $display("[FAIL] %0s actual=%0d expected=%0d", name, actual, expected);
                $fatal(1);
            end
        end
    endtask

    initial begin
        repeat (2) @(negedge clk);
        rst_n = 1'b1;

        // Production default: instrumentation is disabled and all wide
        // counters must remain clock-idle.
        repeat (3) @(posedge clk);
        #1 expect32(active_cycles, 32'd0, "disabled_active");
        #1 expect32(idle_cycles, 32'd0, "disabled_idle");

        // Establish a clean accounting window.
        @(negedge clk);
        counter_enable = 1'b1;
        counter_clear = 1'b1;
        @(posedge clk);
        @(negedge clk);
        counter_clear = 1'b0;

        // ECO + WFI + no active peripheral is the measured idle state.
        @(negedge clk);
        idle_start = idle_cycles;
        repeat (5) @(posedge clk);
        #1 expect32(idle_cycles, idle_start + 32'd5, "eco_idle_cycles");
        if (!eco_idle) $fatal(1, "ECO idle output not asserted");

        @(negedge clk);
        cpu_wfi = 1'b0;
        active_start = active_cycles;
        repeat (3) @(posedge clk);
        #1 expect32(active_cycles, active_start + 32'd3, "cpu_active_cycles");
        @(negedge clk);
        cpu_wfi = 1'b1;

        @(negedge clk);
        ascon_busy = 1'b1;
        active_start = active_cycles;
        busy_start = ascon_busy_cycles;
        repeat (4) @(posedge clk);
        #1 expect32(active_cycles, active_start + 32'd4, "ascon_active_cycles");
        #1 expect32(ascon_busy_cycles, busy_start + 32'd4, "ascon_busy_cycles");
        @(negedge clk);
        ascon_busy = 1'b0;

        @(negedge clk);
        uart_irq = 1'b1;
        @(posedge clk);
        @(negedge clk);
        uart_irq = 1'b0;
        @(posedge clk);
        #1 expect32(wake_count, 32'd1, "uart_wake_count");

        // PERF mode records activity even while the CPU is not in WFI.
        @(negedge clk);
        eco_mode = 1'b0;
        active_start = active_cycles;
        repeat (2) @(posedge clk);
        #1 expect32(active_cycles, active_start + 32'd2, "perf_active_cycles");

        $display("[PASS] h3_power_manager ECO/PERF accounting");
        $finish;
    end
endmodule
