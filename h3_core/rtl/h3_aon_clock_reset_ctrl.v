`timescale 1ns/1ps

// ============================================================================
// H3 always-on reset and wake controller -- Stage A integration
//
// This controller deliberately does not gate a functional H3 clock yet.
// Its purpose is to make the reset ownership and the UART AON wake protocol
// explicit and observable before an ICG is introduced.  All functional
// domains still receive clk_in, so a failure in this stage is a reset/wake
// integration failure, not a clock-gating failure.
//
// Reset policy:
//   * aon_rst_n responds only to POR/external reset.
//   * fabric_rst_n additionally responds to one-cycle software reset.
//   * reset deassertion is synchronized to clk_in in both cases.
//
// Wake policy:
//   * uart_wake_req is produced in the AON UART detector and may be held.
//   * a one-cycle acknowledge is issued to retire the UART detector request.
//   * a separate AON pending bit stays set until the CPU acknowledges wake.
//   * trace outputs are retained so Xcelium can diagnose wake ordering.
// ============================================================================
module h3_aon_clock_reset_ctrl (
    input  wire clk_in,
    input  wire por_n,
    input  wire ext_rst_n,
    input  wire soft_rst_pulse,
    input  wire uart_wake_req,
    input  wire enable_cpu_gate_i,
    input  wire cpu_sleep_i,
    input  wire cpu_quiescent_i,
    input  wire cpu_wake_i,
    input  wire cpu_wake_ack_i,
    input  wire scan_enable_i,

    output wire clk_aon,
    output wire clk_cpu,
    output wire aon_rst_n,
    output wire fabric_rst_n,
    output wire uart_wake_ack,

    output wire wake_pending,
    output wire wake_ack_pulse,
    output wire reset_released,
    output wire cpu_gate_request,
    output wire cpu_clock_enabled
);
    reg [1:0] reset_sync_r;
    reg       soft_rst_r;
    reg       wake_req_d_r;
    reg       wake_pending_r;
    reg       wake_ack_r;
    reg [1:0] wake_hold_r;

    // Keep the legacy H3 two-cycle POR release behavior.  The same release
    // qualifier is used by AON and fabric; only fabric sees software reset.
    // FPGA inferred BRAM controls must not depend on a flop with asynchronous
    // reset.  Keep the ASIC POR behavior under its default branch.
`ifdef FPGA_SYNC_RESET
    always @(posedge clk_in) begin
`else
    always @(posedge clk_in or negedge ext_rst_n) begin
`endif
        if (!ext_rst_n)
            reset_sync_r <= 2'b00;
        else
            reset_sync_r <= {reset_sync_r[0], por_n};
    end

    always @(posedge clk_in or negedge ext_rst_n) begin
        if (!ext_rst_n)
            soft_rst_r <= 1'b0;
        else
            soft_rst_r <= soft_rst_pulse;
    end

    // Acknowledge each rising wake request once.  uart_top clears its pending
    // bit on this acknowledgement; therefore an acknowledgement is a pulse,
    // not a level held high while the request is asserted.
    always @(posedge clk_in or negedge aon_rst_n) begin
        if (!aon_rst_n) begin
            wake_req_d_r    <= 1'b0;
            wake_pending_r  <= 1'b0;
            wake_ack_r      <= 1'b0;
            wake_hold_r     <= 2'd0;
        end else begin
            wake_req_d_r <= uart_wake_req;
            wake_ack_r   <= uart_wake_req & ~wake_req_d_r;

            // Request has priority over a simultaneous CPU acknowledgement so
            // a new UART start bit cannot be lost while software is active.
            // Once CPU has left WFI, retain wake for three parent-clock cycles.
            // This lets the resumed pipeline retire at least its WFI-resume
            // redirect before it can legally execute another WFI.
            if (uart_wake_req) begin
                wake_pending_r <= 1'b1;
                wake_hold_r    <= 2'd0;
            end else if (wake_pending_r && cpu_wake_ack_i) begin
                if (wake_hold_r == 2'd0)
                    wake_hold_r <= 2'd3;
                else if (wake_hold_r == 2'd1) begin
                    wake_hold_r    <= 2'd0;
                    wake_pending_r <= 1'b0;
                end else
                    wake_hold_r <= wake_hold_r - 2'd1;
            end
        end
    end

    // A CPU can close only after architectural WFI and when no instruction or
    // data request remains outstanding. Any wake source opens the gate before
    // the CPU samples it. scan_enable_i forces the clock through for DFT.
    wire cpu_clock_enable = !enable_cpu_gate_i || !cpu_sleep_i ||
                            !cpu_quiescent_i || cpu_wake_i;

    h3_cpu_clock_icg u_cpu_icg (
        .clk_i(clk_in), .en_i(cpu_clock_enable), .scan_enable_i(scan_enable_i),
        .clk_o(clk_cpu), .clock_enabled_o(cpu_clock_enabled)
    );

    // Stage A keeps enable_cpu_gate_i low. Stage B enables only this CPU path;
    // fabric, SRAM, UART, DMA and ASCON clocks remain top-level clk_in.
    assign clk_aon        = clk_in;
    assign aon_rst_n      = reset_sync_r[1];
    assign fabric_rst_n   = reset_sync_r[1] & ~soft_rst_r;
    assign uart_wake_ack  = wake_ack_r;
    assign wake_pending   = wake_pending_r;
    assign wake_ack_pulse = wake_ack_r;
    assign reset_released = reset_sync_r[1];
    assign cpu_gate_request = enable_cpu_gate_i && cpu_sleep_i &&
                              cpu_quiescent_i && !cpu_wake_i;

endmodule

// GPDK45 has TLATNTSCAX2 (CK/E/SE/ECK).  Keep its scan pin explicit: hiding
// test enable in functional RTL would make ATPG/CTS integration ambiguous.
// The non-ASIC branch models the same latch-based glitch-free behavior so
// Xcelium validates actual stopped/resumed CPU edges, not merely an enable.
module h3_cpu_clock_icg (
    input  wire clk_i,
    input  wire en_i,
    input  wire scan_enable_i,
    output wire clk_o,
    output wire clock_enabled_o
);
`ifdef ASIC_SRAM_MACRO
    TLATNTSCAX2 u_icg (
        .CK(clk_i), .E(en_i), .SE(scan_enable_i), .ECK(clk_o)
    );
    // This is a requested-state trace in ASIC elaboration; the Liberty ICG
    // physically latches it during the low phase.
    assign clock_enabled_o = en_i | scan_enable_i;
`else
    reg enable_latched_r;
    initial enable_latched_r = 1'b0;
    always @(clk_i or en_i or scan_enable_i)
        if (!clk_i)
            enable_latched_r <= en_i | scan_enable_i;
    assign clk_o = clk_i & enable_latched_r;
    assign clock_enabled_o = enable_latched_r;
`endif
endmodule
