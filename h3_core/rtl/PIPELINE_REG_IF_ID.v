`timescale 1ns/1ps
module PIPELINE_REG_IF_ID (
    // --- Clock & Reset ---
    input  wire        clock,
    input  wire        reset,
    
    // --- Control signals ---
    input  wire        flush,
    input  wire        stall,
    
    // --- Data inputs ---
    input  wire [31:0] instr_in,
    input  wire [31:0] pc_in,
    
    // --- Data outputs ---
    output reg  [31:0] instr_out,
    output reg  [31:0] pc_out
);

    // NOP instruction (ADDI x0, x0, 0)
    localparam NOP = 32'h00000013;

    always @(posedge clock or posedge reset) begin
        if (reset) begin
            // Reset: khởi tạo với NOP
            instr_out <= NOP;
            pc_out <= 32'h00000000;
        end else if (flush) begin
            // A NOP invalidates the entry. Keep PC stable because it is not
            // consumed by a NOP; this avoids a needless 32-bit transition.
            instr_out <= NOP;
        end else if (!stall) begin
            // Normal operation: cập nhật khi không bị stall
            instr_out <= instr_in;
            pc_out <= pc_in;
        end
        // Nếu stall=1: giữ nguyên giá trị (không có else)
    end

endmodule
