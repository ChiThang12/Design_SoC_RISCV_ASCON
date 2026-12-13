`timescale 1ns/1ps

// Physical top for the H3 EcoSecure gateway on PYNQ-Z2.
// Sensor frames enter through PMOD JB.  The protected response is emitted on
// PMOD JA for the laptop/server USB-UART adapter.
module h3_pynq_z2_top #(
    parameter IMEM_INIT_FILE = "",
    parameter real CLKFBOUT_MULT_F = 6.000,
    parameter real CLKOUT0_DIVIDE_F = 12.000,
    parameter integer MTIME_TICK_DIV = 62,
    parameter [15:0] UART_BAUD_DIV = 16'd528,
    // FPGA frequency-closure knob.  The ASCON controller still observes the
    // same start/done contract; changing this value only trades cycles per
    // permutation for combinational depth.  ASIC keeps its own default in
    // h3_soc_top unless explicitly overridden by an ASIC build.
    parameter integer ASCON_PERM_ARCH = 2,
    parameter integer ASCON_ROUNDS_PER_CYCLE = 4,
    // Match the accepted ASIC CPU-ICG Stage-B configuration.  This selects
    // the portable latch-based ICG model (not the ASIC TLATNTSCAX2 macro),
    // so the PYNQ-Z2 build exercises the same WFI/quiesce/wake behaviour.
    parameter integer ENABLE_CPU_WFI_ICG = 1,
    // 400000 cycles is 20 ms for the 20 MHz bring-up profile.
    parameter integer INPUT_DEBOUNCE_CYCLES = 400000
) (
    input  wire       clk_125mhz,
    input  wire       sensor_uart_rx,
    input  wire [1:0] sw,
    input  wire [3:0] btn,
    output wire       host_uart_tx,
    output wire [3:0] debug_pmod,
    output wire [3:0] led
);

    wire mmcm_clkfb_out;
    wire mmcm_clkfb;
    wire mmcm_clk_100mhz;
    wire clk_100mhz;
    wire mmcm_locked;

    MMCME2_BASE #(
        .BANDWIDTH("OPTIMIZED"),
        .CLKIN1_PERIOD(8.000),
        .CLKFBOUT_MULT_F(CLKFBOUT_MULT_F),
        .CLKOUT0_DIVIDE_F(CLKOUT0_DIVIDE_F),
        .DIVCLK_DIVIDE(1),
        .STARTUP_WAIT("FALSE")
    ) u_mmcm (
        .CLKIN1  (clk_125mhz),
        .CLKFBIN (mmcm_clkfb),
        .RST     (1'b0),
        .PWRDWN  (1'b0),
        .CLKFBOUT(mmcm_clkfb_out),
        .CLKOUT0 (mmcm_clk_100mhz),
        .LOCKED  (mmcm_locked)
    );

    // 7-series MMCM feedback must traverse a global buffer for a legal
    // compensated clock route during implementation.
    BUFG u_clkfb_bufg (
        .I(mmcm_clkfb_out),
        .O(mmcm_clkfb)
    );

    BUFG u_clk_bufg (
        .I(mmcm_clk_100mhz),
        .O(clk_100mhz)
    );

    // Board inputs are intentionally synchronized before they affect reset or
    // diagnostics. SW0 is the run arm and BTN0 is a momentary reset (active
    // high on PYNQ-Z2). UART RX must remain live after boot: a host cannot
    // diagnose or recover a gateway whose receive path depends on a switch.
    reg [1:0] sw0_sync;
    reg [1:0] sw1_sync;
    reg [1:0] btn0_sync;
    // Mechanical inputs are synchronized above and debounced below.  At the
    // 20 MHz bring-up clock, 400000 cycles is approximately 20 ms.
    localparam integer INPUT_DEBOUNCE_WIDTH = 19;
    reg                  sw0_stable;
    reg                  btn0_stable;
    reg [INPUT_DEBOUNCE_WIDTH-1:0] sw0_debounce_count;
    reg [INPUT_DEBOUNCE_WIDTH-1:0] btn0_debounce_count;
    always @(posedge clk_100mhz or negedge mmcm_locked) begin
        if (!mmcm_locked) begin
            sw0_sync  <= 2'b00;
            sw1_sync  <= 2'b00;
            btn0_sync <= 2'b00;
        end else begin
            sw0_sync  <= {sw0_sync[0], sw[0]};
            sw1_sync  <= {sw1_sync[0], sw[1]};
            btn0_sync <= {btn0_sync[0], btn[0]};
        end
    end

    always @(posedge clk_100mhz or negedge mmcm_locked) begin
        if (!mmcm_locked) begin
            sw0_stable          <= 1'b0;
            btn0_stable         <= 1'b0;
            sw0_debounce_count  <= {INPUT_DEBOUNCE_WIDTH{1'b0}};
            btn0_debounce_count <= {INPUT_DEBOUNCE_WIDTH{1'b0}};
        end else begin
            if (sw0_sync[1] == sw0_stable) begin
                sw0_debounce_count <= {INPUT_DEBOUNCE_WIDTH{1'b0}};
            end else if (sw0_debounce_count == INPUT_DEBOUNCE_CYCLES - 1) begin
                sw0_stable         <= sw0_sync[1];
                sw0_debounce_count <= {INPUT_DEBOUNCE_WIDTH{1'b0}};
            end else begin
                sw0_debounce_count <= sw0_debounce_count + 1'b1;
            end

            if (btn0_sync[1] == btn0_stable) begin
                btn0_debounce_count <= {INPUT_DEBOUNCE_WIDTH{1'b0}};
            end else if (btn0_debounce_count == INPUT_DEBOUNCE_CYCLES - 1) begin
                btn0_stable          <= btn0_sync[1];
                btn0_debounce_count  <= {INPUT_DEBOUNCE_WIDTH{1'b0}};
            end else begin
                btn0_debounce_count <= btn0_debounce_count + 1'b1;
            end
        end
    end

    // Keep the SoC reset asserted for 32 fabric cycles after SW0/BTN0 release.
    // This gives every local reset synchronizer and BRAM-facing controller a
    // known reset interval before firmware issues the KAT command.
    reg [5:0] reset_release;
    always @(posedge clk_100mhz or negedge mmcm_locked) begin
        if (!mmcm_locked)
            reset_release <= 6'b0;
        else if (!sw0_stable || btn0_stable)
            reset_release <= 6'b0;
        else
            reset_release <= {reset_release[4:0], 1'b1};
    end

    wire soc_reset_n = &reset_release;
    wire ascon_busy;
    wire ascon_done;
    wire tag_fail;
    wire ascon_context_id;
    wire cpu_wfi;
    wire uart_active;

    h3_soc_top #(
        .ENABLE_CPU1(0),
        .SIM_MODE(0),
        .IMEM_INIT_FILE(IMEM_INIT_FILE),
        .MTIME_TICK_DIV(MTIME_TICK_DIV),
        .UART_BAUD_DIV(UART_BAUD_DIV),
        .ASCON_PERM_ARCH(ASCON_PERM_ARCH),
        .ASCON_ROUNDS_PER_CYCLE(ASCON_ROUNDS_PER_CYCLE),
        .ENABLE_CPU_WFI_ICG(ENABLE_CPU_WFI_ICG),
        .CPU_ICG_SCAN_ENABLE(0)
    ) u_soc (
        .clk          (clk_100mhz),
        .por_n        (soc_reset_n),
        .ext_rst_n    (soc_reset_n),
        .uart_rx      (sensor_uart_rx),
        .uart_tx      (host_uart_tx),
        .ascon_busy_o (ascon_busy),
        .ascon_done_o (ascon_done),
        .tag_fail_o   (tag_fail),
        .ascon_context_id_o(ascon_context_id),
        .cpu_wfi_o    (cpu_wfi),
        .uart_active_o(uart_active)
    );

    // Stretch one-cycle completion for LED/MCU/logic-analyzer visibility.
    reg [16:0] done_hold;
    reg        tag_fail_hold;
    always @(posedge clk_100mhz or negedge soc_reset_n) begin
        if (!soc_reset_n) begin
            done_hold     <= 17'd0;
            tag_fail_hold <= 1'b0;
        end else begin
            if (ascon_done)
                done_hold <= 17'd100_000;
            else if (done_hold != 17'd0)
                done_hold <= done_hold - 17'd1;

            if (ascon_busy)
                tag_fail_hold <= 1'b0;
            else if (tag_fail)
                tag_fail_hold <= 1'b1;
        end
    end

    // SW1 selects an input-wiring probe, never a UART RX gate. The probe
    // holds LD3 high for 0.5 s after any start-bit edge seen at the FPGA pin,
    // allowing board bring-up to distinguish a missing PMOD RX connection
    // from a UART/firmware problem without a logic analyzer.
    reg [1:0]  uart_rx_probe_sync;
    reg        uart_rx_probe_prev;
    reg [23:0] uart_rx_seen_hold;
    always @(posedge clk_100mhz or negedge soc_reset_n) begin
        if (!soc_reset_n) begin
            uart_rx_probe_sync <= 2'b11;
            uart_rx_probe_prev <= 1'b1;
            uart_rx_seen_hold  <= 24'd0;
        end else begin
            uart_rx_probe_sync <= {uart_rx_probe_sync[0], sensor_uart_rx};
            uart_rx_probe_prev <= uart_rx_probe_sync[1];
            if (uart_rx_probe_prev && !uart_rx_probe_sync[1])
                uart_rx_seen_hold <= 24'd10_000_000;
            else if (uart_rx_seen_hold != 24'd0)
                uart_rx_seen_hold <= uart_rx_seen_hold - 24'd1;
        end
    end

    assign debug_pmod[0] = ascon_busy;
    assign debug_pmod[1] = (done_hold != 17'd0);
    assign debug_pmod[2] = tag_fail_hold;
    assign debug_pmod[3] = ascon_context_id;

    assign led[0] = mmcm_locked && sw0_stable;
    assign led[1] = ascon_busy;
    assign led[2] = (done_hold != 17'd0);
    assign led[3] = sw1_sync[1] ? (uart_rx_seen_hold != 24'd0) : tag_fail_hold;

endmodule
