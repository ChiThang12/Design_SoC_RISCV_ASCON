`timescale 1ns/1ps

// Simulation-only pin-compatible models for the macro wrappers.  They are
// intentionally kept out of the synthesis filelist: Genus resolves these
// cells from the qualified Liberty/LEF views.

// Functional model of the GPDK45 latch-based integrated clock gate used on
// SRAM macro ports. E is captured only while CK is low, matching the
// TLATNCAX2 Liberty clock_gating_integrated_cell behavior.
module TLATNCAX2 (
    input  wire CK,
    input  wire E,
    output wire ECK
);
    reg e_latched = 1'b0;
    always @(CK or E)
        if (!CK) e_latched <= E;
    assign ECK = CK & e_latched;
endmodule

// Test-enable version used by the CPU-only Stage-B gate.
module TLATNTSCAX2 (
    input  wire CK,
    input  wire E,
    input  wire SE,
    output wire ECK
);
    reg e_latched = 1'b0;
    always @(CK or E or SE)
        if (!CK) e_latched <= E | SE;
    assign ECK = CK & e_latched;
endmodule

module MEM1_256X32 (
    input wire CK, input wire CE, input wire WE, input wire [7:0] A,
    input wire [31:0] D, output wire [31:0] Q
);
    reg [31:0] mem [0:255];
    always @(posedge CK) if (CE && WE) mem[A] <= D;
    assign Q = mem[A];
endmodule

module MEM2_1024X32 (
    input wire CK1, input wire CE1, input wire WE1, input wire [9:0] A1,
    input wire [31:0] D1, output wire [31:0] Q1,
    input wire CK2, input wire CE2, input wire WE2, input wire [9:0] A2,
    input wire [31:0] D2, output reg [31:0] Q2
);
    reg [31:0] mem [0:1023];
    assign Q1 = mem[A1];
    always @(posedge CK1) if (CE1 && WE1) mem[A1] <= D1;
    always @(posedge CK2) begin
        if (CE2 && WE2) mem[A2] <= D2;
        if (CE2) Q2 <= mem[A2];
    end
endmodule

module MEM2_512X32 (
    input wire CK1, input wire CE1, input wire WE1, input wire [8:0] A1,
    input wire [31:0] D1, output wire [31:0] Q1,
    input wire CK2, input wire CE2, input wire WE2, input wire [8:0] A2,
    input wire [31:0] D2, output reg [31:0] Q2
);
    reg [31:0] mem [0:511];
    assign Q1 = mem[A1];
    always @(posedge CK1) if (CE1 && WE1) mem[A1] <= D1;
    always @(posedge CK2) begin
        if (CE2 && WE2) mem[A2] <= D2;
        if (CE2) Q2 <= mem[A2];
    end
endmodule

module MEM2_4096X32 (
    input wire CK1, input wire CE1, input wire WE1, input wire [11:0] A1,
    input wire [31:0] D1, output wire [31:0] Q1,
    input wire CK2, input wire CE2, input wire WE2, input wire [11:0] A2,
    input wire [31:0] D2, output reg [31:0] Q2
);
    reg [31:0] mem [0:4095];
    assign Q1 = mem[A1];
    always @(posedge CK1) if (CE1 && WE1) mem[A1] <= D1;
    always @(posedge CK2) begin
        if (CE2 && WE2) mem[A2] <= D2;
        if (CE2) Q2 <= mem[A2];
    end
endmodule
