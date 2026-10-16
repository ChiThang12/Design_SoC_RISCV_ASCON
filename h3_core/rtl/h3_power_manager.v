`timescale 1ns/1ps

// Activity monitor for the H3 ECO/PERF runtime policy.
// This block intentionally does not create a derived clock. Firmware enters
// WFI in ECO mode; peripherals retain their normal clock and wake the CPU via
// interrupts. The counters provide reproducible activity evidence for PPA.
module h3_power_manager (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        eco_mode,
    input  wire        counter_clear,
    input  wire        counter_enable,
    input  wire        cpu_wfi,
    input  wire        uart_active,
    input  wire        ascon_busy,
    input  wire        uart_irq,
    input  wire        ascon_irq,
    output wire        eco_idle,
    output reg [31:0]  active_cycles,
    output reg [31:0]  idle_cycles,
    output reg [31:0]  ascon_busy_cycles,
    output reg [31:0]  wake_count
);

    wire active_now = !eco_mode || !cpu_wfi || uart_active || ascon_busy;
    wire wake_level = uart_irq | ascon_irq;
    reg  wake_level_d;
    wire wake_rise = wake_level & !wake_level_d;

    assign eco_idle = eco_mode && !active_now;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wake_level_d     <= 1'b0;
            active_cycles    <= 32'd0;
            idle_cycles      <= 32'd0;
            ascon_busy_cycles<= 32'd0;
            wake_count       <= 32'd0;
        end else begin
            wake_level_d <= wake_level;
            if (counter_clear) begin
                active_cycles     <= 32'd0;
                idle_cycles       <= 32'd0;
                ascon_busy_cycles <= 32'd0;
                wake_count        <= 32'd0;
            end else if (counter_enable) begin
                if (active_now)
                    active_cycles <= active_cycles + 32'd1;
                else
                    idle_cycles <= idle_cycles + 32'd1;
                if (ascon_busy)
                    ascon_busy_cycles <= ascon_busy_cycles + 32'd1;
                if (wake_rise)
                    wake_count <= wake_count + 32'd1;
            end
        end
    end

endmodule
