`timescale 1ns/1ps

// ASIC SRAM wrappers used only when ASIC_SRAM_MACRO is defined by Genus.
//
// The available MEM2 macros have a 32-bit data port but no byte write mask.
// H3's AXI memories do support WSTRB, so each logical 32-bit word is stored
// in four byte lanes.  A lane consumes bits [7:0] of one MEM2_4096X32; the
// remaining 24 physical bits are unused.  This is intentionally area-heavy
// but keeps byte-write semantics exact without an RMW transaction, stalling
// AXI, or losing a concurrent read.

// GPDK45 integrated clock gate used only on SRAM macro clock pins.  The
// enable is the same access-qualified condition already applied to the SRAM
// CE pin, so this does not create a new architectural sleep/wake domain.
// TLATNCAX2 is a Liberty/LEF-defined latch-based ICG (CK/E/ECK); do not
// replace it with a combinational clock AND.  SRAM test/MBIST accesses still
// clock the macro by asserting their normal CE/access enables.
module h3_sram_port_icg (
    input  wire clk_i,
    input  wire en_i,
    output wire clk_o
);
`ifdef ASIC_SRAM_MACRO
    TLATNCAX2 u_icg (.CK(clk_i), .E(en_i), .ECK(clk_o));
`else
    assign clk_o = clk_i;
`endif
endmodule

// One logical 16K x 32, 1R1W SRAM.  Four 4096-word banks times four byte
// lanes give 16 MEM2_4096X32 instances.
module h3_sram_1r1w_16384x32 (
    input  wire        clk,
    input  wire        wr_en_i,
    input  wire [13:0] wr_addr_i,
    input  wire [31:0] wr_data_i,
    input  wire [3:0]  wr_strb_i,
    input  wire        rd_en_i,
    input  wire [13:0] rd_addr_i,
    output wire [31:0] rd_data_o
);
`ifdef ASIC_SRAM_MACRO
    wire [1:0] wr_bank = wr_addr_i[13:12];
    wire [1:0] rd_bank = rd_addr_i[13:12];
    wire [31:0] bank_q [0:3];

    genvar bank;
    genvar lane;
    generate
        for (bank = 0; bank < 4; bank = bank + 1) begin : g_bank
            wire wr_bank_en = wr_en_i && (|wr_strb_i) &&
                              (wr_bank == bank[1:0]);
            wire rd_bank_en = rd_en_i && (rd_bank == bank[1:0]);
            wire wr_bank_clk;
            wire rd_bank_clk;

            h3_sram_port_icg u_wr_port_icg (
                .clk_i(clk), .en_i(wr_bank_en), .clk_o(wr_bank_clk)
            );
            h3_sram_port_icg u_rd_port_icg (
                .clk_i(clk), .en_i(rd_bank_en), .clk_o(rd_bank_clk)
            );

            for (lane = 0; lane < 4; lane = lane + 1) begin : g_byte_lane
                wire [31:0] q2;
                MEM2_4096X32 u_macro (
                    .CK1 (wr_bank_clk),
                    .CE1 (wr_en_i && wr_strb_i[lane] && (wr_bank == bank[1:0])),
                    .WE1 (wr_en_i && wr_strb_i[lane] && (wr_bank == bank[1:0])),
                    .A1  (wr_addr_i[11:0]),
                    .D1  ({24'd0, wr_data_i[lane*8 +: 8]}),
                    .Q1  (),
                    .CK2 (rd_bank_clk),
                    .CE2 (rd_en_i && (rd_bank == bank[1:0])),
                    .WE2 (1'b0),
                    .A2  (rd_addr_i[11:0]),
                    .D2  (32'd0),
                    .Q2  (q2)
                );
                assign bank_q[bank][lane*8 +: 8] = q2[7:0];
            end
        end
    endgenerate

    assign rd_data_o = (rd_bank == 2'd0) ? bank_q[0] :
                       (rd_bank == 2'd1) ? bank_q[1] :
                       (rd_bank == 2'd2) ? bank_q[2] : bank_q[3];
`else
    // Simulation model with the same one-cycle synchronous read interface.
    reg [31:0] mem [0:16383];
    reg [31:0] rd_q;
    integer lane_i;
    always @(posedge clk) begin
        if (wr_en_i)
            for (lane_i = 0; lane_i < 4; lane_i = lane_i + 1)
                if (wr_strb_i[lane_i])
                    mem[wr_addr_i][lane_i*8 +: 8] <= wr_data_i[lane_i*8 +: 8];
        if (rd_en_i)
            rd_q <= mem[rd_addr_i];
    end
    assign rd_data_o = rd_q;
`endif
endmodule

// IMEM needs one CPU-fetch read and one AXI-burst read in the same cycle.
// Mirror every write into two 1R1W stores so each read path owns a macro read
// port; this avoids an implicit arbitration contract in the CPU fetch path.
module h3_sram_2r1w_16384x32 (
    input  wire        clk,
    input  wire        wr_en_i,
    input  wire [13:0] wr_addr_i,
    input  wire [31:0] wr_data_i,
    input  wire [3:0]  wr_strb_i,
    input  wire        rd0_en_i,
    input  wire [13:0] rd0_addr_i,
    output wire [31:0] rd0_data_o,
    input  wire        rd1_en_i,
    input  wire [13:0] rd1_addr_i,
    output wire [31:0] rd1_data_o
);
    h3_sram_1r1w_16384x32 u_read0_store (
        .clk(clk), .wr_en_i(wr_en_i), .wr_addr_i(wr_addr_i),
        .wr_data_i(wr_data_i), .wr_strb_i(wr_strb_i),
        .rd_en_i(rd0_en_i), .rd_addr_i(rd0_addr_i), .rd_data_o(rd0_data_o)
    );
    h3_sram_1r1w_16384x32 u_read1_store (
        .clk(clk), .wr_en_i(wr_en_i), .wr_addr_i(wr_addr_i),
        .wr_data_i(wr_data_i), .wr_strb_i(wr_strb_i),
        .rd_en_i(rd1_en_i), .rd_addr_i(rd1_addr_i), .rd_data_o(rd1_data_o)
    );
endmodule

// A 512 x 32, 1R1W store using the two ports of one MEM2_512X32 macro.
// Authenticated-decrypt staging needs exactly 512 words per interleaved bank;
// mapping it to a 1024-word macro wastes half of the physical capacity.
module h3_sram_1r1w_512x32 (
    input  wire        clk,
    input  wire        wr_en_i,
    input  wire [8:0]  wr_addr_i,
    input  wire [31:0] wr_data_i,
    input  wire        rd_en_i,
    input  wire [8:0]  rd_addr_i,
    output wire [31:0] rd_data_o
);
`ifdef ASIC_SRAM_MACRO
    wire wr_clk;
    wire rd_clk;
    h3_sram_port_icg u_wr_port_icg (
        .clk_i(clk), .en_i(wr_en_i), .clk_o(wr_clk)
    );
    h3_sram_port_icg u_rd_port_icg (
        .clk_i(clk), .en_i(rd_en_i), .clk_o(rd_clk)
    );
    MEM2_512X32 u_macro (
        .CK1(wr_clk), .CE1(wr_en_i), .WE1(wr_en_i), .A1(wr_addr_i), .D1(wr_data_i), .Q1(),
        .CK2(rd_clk), .CE2(rd_en_i), .WE2(1'b0), .A2(rd_addr_i), .D2(32'd0), .Q2(rd_data_o)
    );
`else
    reg [31:0] mem [0:511];
    reg [31:0] rd_q;
    always @(posedge clk) begin
        if (wr_en_i) mem[wr_addr_i] <= wr_data_i;
        if (rd_en_i) rd_q <= mem[rd_addr_i];
    end
    assign rd_data_o = rd_q;
`endif
endmodule

// A 256 x 32 single-port cache store, built as byte lanes so partial writes
// remain exact.  The cache controller serializes a refill/store write against
// its lookup response; write-through forwarding remains in dcache_data_array.
module h3_sram_1rw_256x32 (
    input  wire        clk,
    input  wire        wr_en_i,
    input  wire [7:0]  wr_addr_i,
    input  wire [31:0] wr_data_i,
    input  wire [3:0]  wr_strb_i,
    input  wire [7:0]  rd_addr_i,
    output wire [31:0] rd_data_o
);
`ifdef ASIC_SRAM_MACRO
    genvar cache_lane;
    generate
        for (cache_lane = 0; cache_lane < 4; cache_lane = cache_lane + 1) begin : g_byte_lane
            wire [31:0] q;
            MEM1_256X32 u_macro (
                .CK (clk),
                .CE (1'b1),
                .WE (wr_en_i && wr_strb_i[cache_lane]),
                .A  (wr_en_i ? wr_addr_i : rd_addr_i),
                .D  ({24'd0, wr_data_i[cache_lane*8 +: 8]}),
                .Q  (q)
            );
            assign rd_data_o[cache_lane*8 +: 8] = q[7:0];
        end
    endgenerate
`else
    reg [31:0] mem [0:255];
    integer cache_lane_i;
    always @(posedge clk) begin
        if (wr_en_i)
            for (cache_lane_i = 0; cache_lane_i < 4; cache_lane_i = cache_lane_i + 1)
                if (wr_strb_i[cache_lane_i])
                    mem[wr_addr_i][cache_lane_i*8 +: 8] <= wr_data_i[cache_lane_i*8 +: 8];
    end
    assign rd_data_o = mem[rd_addr_i];
`endif
endmodule
