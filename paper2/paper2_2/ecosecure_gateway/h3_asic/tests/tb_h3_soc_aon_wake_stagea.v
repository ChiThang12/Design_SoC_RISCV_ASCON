`timescale 1ns/1ps

// Integration proof for Stage A: UART's AON detector must survive the normal
// fabric reset split, produce a visible wake request, and receive exactly one
// controller acknowledgement.  Functional clocks are still bypassed here.
module tb_h3_soc_aon_wake_stagea;
    reg clk = 1'b0;
    reg por_n = 1'b0;
    reg ext_rst_n = 1'b0;
    reg uart_rx = 1'b1;
    wire uart_tx;
    wire aon_wake_req, aon_wake_ack, aon_wake_pending, aon_reset_released;
    integer ack_count = 0;

    always #2 clk = ~clk;

    h3_soc_top #(
        .SIM_MODE(1), .MTIME_TICK_DIV(4), .UART_BAUD_DIV(16'd8),
        .IMEM_INIT_FILE("h3_fw/build/h3_gateway.hex")
    ) dut (
        .clk(clk), .por_n(por_n), .ext_rst_n(ext_rst_n),
        .uart_tx(uart_tx), .uart_rx(uart_rx),
        .ascon_busy_o(), .ascon_done_o(), .tag_fail_o(),
        .ascon_context_id_o(), .cpu_wfi_o(), .uart_active_o(),
        .aon_wake_req_o(aon_wake_req), .aon_wake_ack_o(aon_wake_ack),
        .aon_wake_pending_o(aon_wake_pending),
        .aon_reset_released_o(aon_reset_released)
    );

    always @(posedge clk)
        if (aon_wake_ack) ack_count <= ack_count + 1;

    initial begin
        repeat (2) @(posedge clk);
        ext_rst_n = 1'b1;
        por_n = 1'b1;
        repeat (3) @(posedge clk);
        if (!aon_reset_released)
            $fatal(1, "AON reset did not release");

        // A falling UART edge is the wake stimulus.  It intentionally does
        // not depend on the functional UART baud receiver completing a byte.
        @(negedge clk);
        uart_rx = 1'b0;
        wait (aon_wake_req === 1'b1);
        wait (aon_wake_ack === 1'b1);
        if (!aon_wake_pending)
            $fatal(1, "wake request was acknowledged without being retained");
        repeat (5) @(posedge clk); #1;
        if (aon_wake_pending !== 1'b0)
            $fatal(1, "wake pending did not retire after acknowledgement");
        if (ack_count != 1)
            $fatal(1, "expected one wake acknowledgement, got %0d", ack_count);

        $display("[PASS] H3 SoC AON UART wake Stage-A integration");
        $finish;
    end

    initial begin
        #20000;
        $fatal(1, "timeout waiting for H3 AON wake handshake");
    end
endmodule
