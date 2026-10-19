`timescale 1ns/1ps

module tb_h3_aon_clock_reset_ctrl;
    reg clk = 1'b0;
    reg por_n = 1'b0;
    reg ext_rst_n = 1'b0;
    reg soft_rst_pulse = 1'b0;
    reg uart_wake_req = 1'b0;
    reg enable_cpu_gate = 1'b0;
    reg cpu_sleep = 1'b0;
    reg cpu_quiescent = 1'b1;
    reg cpu_wake = 1'b0;
    reg cpu_wake_ack = 1'b1;
    wire clk_aon, clk_cpu, aon_rst_n, fabric_rst_n;
    wire uart_wake_ack, wake_pending, wake_ack_pulse, reset_released;
    integer ack_count = 0;

    always #5 clk = ~clk;

    h3_aon_clock_reset_ctrl dut (
        .clk_in(clk), .por_n(por_n), .ext_rst_n(ext_rst_n),
        .soft_rst_pulse(soft_rst_pulse), .uart_wake_req(uart_wake_req),
        .enable_cpu_gate_i(enable_cpu_gate), .cpu_sleep_i(cpu_sleep),
        .cpu_quiescent_i(cpu_quiescent), .cpu_wake_i(cpu_wake),
        .cpu_wake_ack_i(cpu_wake_ack), .scan_enable_i(1'b0),
        .clk_aon(clk_aon), .clk_cpu(clk_cpu), .aon_rst_n(aon_rst_n),
        .fabric_rst_n(fabric_rst_n), .uart_wake_ack(uart_wake_ack),
        .wake_pending(wake_pending), .wake_ack_pulse(wake_ack_pulse),
        .reset_released(reset_released)
    );

    always @(posedge clk)
        if (uart_wake_ack) ack_count <= ack_count + 1;

    initial begin
        repeat (8) @(posedge clk);
        ext_rst_n = 1'b1;
        por_n = 1'b1;
        repeat (2) @(posedge clk);
        #1;
        if (!aon_rst_n || !fabric_rst_n || !reset_released)
            $fatal(1, "AON/fabric reset did not release synchronously");
        if (clk_aon !== clk || clk_cpu !== clk)
            $fatal(1, "Stage-A clock bypass mismatch");

        // Software reset must affect fabric only, never the AON detector.
        soft_rst_pulse = 1'b1;
        @(posedge clk); #1;
        if (!aon_rst_n || fabric_rst_n)
            $fatal(1, "soft reset violated AON/fabric reset split");
        soft_rst_pulse = 1'b0;
        @(posedge clk); #1;
        if (!fabric_rst_n)
            $fatal(1, "fabric reset did not recover after software reset");

        // A retained request receives exactly one acknowledgement pulse.
        uart_wake_req = 1'b1;
        @(posedge clk); #1;
        if (!wake_pending || !wake_ack_pulse)
            $fatal(1, "wake request was not captured/acknowledged");
        uart_wake_req = 1'b0;
        repeat (8) @(posedge clk);
        #1;
        if (wake_ack_pulse || wake_pending) begin
            $display("AON diagnostic: pending=%b ack=%b hold=%b req=%b cpu_ack=%b",
                     wake_pending, wake_ack_pulse, dut.wake_hold_r,
                     uart_wake_req, cpu_wake_ack);
            $fatal(1, "wake acknowledgement did not retire cleanly");
        end
        if (ack_count != 1)
            $fatal(1, "wake request generated %0d acknowledgements", ack_count);

        $display("[PASS] H3 AON/reset/wake Stage-A controller");
        $finish;
    end
endmodule
