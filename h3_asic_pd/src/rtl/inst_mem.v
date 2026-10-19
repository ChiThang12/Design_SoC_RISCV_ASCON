

`timescale 1ns/1ps
module inst_mem #(
    parameter MEM_SIZE      = 8192,
    parameter ADDR_WIDTH    = 32,
    parameter DATA_WIDTH    = 32,
    parameter MEM_INIT_FILE = ""
)(
    input wire clk,
    input wire rst_n,

    // Direct read — 1-cycle latency (registered BRAM output)
    input  wire [ADDR_WIDTH-1:0] PC,
    output wire [DATA_WIDTH-1:0] Instruction_Code,

    // Dedicated CPU fetch port. This is independent of the AXI burst port
    // used by the optional instruction cache.
    input  wire                  fetch_req,
    input  wire [ADDR_WIDTH-1:0] fetch_addr,
    output wire [DATA_WIDTH-1:0] fetch_data,
    output reg                   fetch_valid,

    // Burst Read Interface
    input  wire [ADDR_WIDTH-1:0] burst_addr,
    input  wire [7:0]            burst_len,
    input  wire                  burst_req,
    output wire [DATA_WIDTH-1:0] burst_data,
    output reg                   burst_valid,
    output reg                   burst_last,
    input  wire                  burst_ready,

    // Write port (boot sideband + AXI write path)
    input  wire                    wr_en,
    input  wire [ADDR_WIDTH-1:0]   wr_addr,
    input  wire [DATA_WIDTH-1:0]   wr_data,
    input  wire [DATA_WIDTH/8-1:0] wr_strb
);

    localparam MEM_DEPTH = MEM_SIZE / (DATA_WIDTH/8);
    localparam ADDR_LSB  = $clog2(DATA_WIDTH/8);
    localparam ADDR_BITS = $clog2(MEM_DEPTH);

`ifndef ASIC_SRAM_MACRO
    reg [DATA_WIDTH-1:0] memory [0:MEM_DEPTH-1];
`endif

    // =========================================================================
    // Write port — synchronous byte-enable
    // =========================================================================
    wire [ADDR_BITS-1:0] wr_word_addr = wr_addr[ADDR_BITS+ADDR_LSB-1 : ADDR_LSB];

`ifndef ASIC_SRAM_MACRO
    integer b;
    always @(posedge clk) begin
        if (wr_en)
            for (b = 0; b < DATA_WIDTH/8; b = b + 1)
                if (wr_strb[b])
                    memory[wr_word_addr][b*8 +: 8] <= wr_data[b*8 +: 8];
    end
`endif

    // =========================================================================
    // Burst FSM
    // =========================================================================
    localparam BURST_IDLE   = 1'b0;
    localparam BURST_ACTIVE = 1'b1;

    reg        burst_state;
    reg [ADDR_WIDTH-1:0] current_addr;
    reg [7:0]  beat_count;
    reg [7:0]  total_beats;

    wire [ADDR_WIDTH-1:0] next_addr    = current_addr + (DATA_WIDTH/8);
    wire                  next_is_last = (beat_count + 8'd1 == total_beats);

    // =========================================================================
    // BRAM read — single registered port, 1-cycle latency
    //
    // Address presented at posedge T → data available at T+1.
    // Timing aligns naturally with burst_valid (both set via registered assign):
    //   T   : burst_req=1  → BRAM samples burst_addr, FSM sets burst_valid<=1
    //   T+1 : burst_valid=1, bram_dout = memory[burst_addr]  ✓
    //
    // When advancing (beat N accepted at T_N): present next_addr to BRAM at T_N
    // so data for beat N+1 is ready at T_N+1 when burst_valid still=1.
    // =========================================================================

    // advance=1 at posedge T_N → we need next beat's address at T_N for BRAM
    wire advance = (burst_state == BURST_ACTIVE) && burst_valid && burst_ready && !burst_last;

    wire [ADDR_WIDTH-1:0] bram_addr_sel;
    assign bram_addr_sel = (burst_state == BURST_IDLE && burst_req) ? burst_addr :
                           advance                                   ? next_addr  :
                           (burst_state == BURST_ACTIVE)             ? current_addr :
                                                                       PC;

    wire [ADDR_BITS-1:0] bram_word_addr = bram_addr_sel[ADDR_BITS+ADDR_LSB-1 : ADDR_LSB];

    wire [ADDR_BITS-1:0] fetch_word_addr =
        fetch_addr[ADDR_BITS+ADDR_LSB-1 : ADDR_LSB];

`ifdef ASIC_SRAM_MACRO
    // Two physical replicas preserve H3's independent CPU-fetch and AXI
    // burst read ports.  Byte-lane macros preserve boot WSTRB semantics.
    wire [DATA_WIDTH-1:0] bram_dout;
    wire [DATA_WIDTH-1:0] fetch_sram_data;
    h3_sram_2r1w_16384x32 u_imem_sram (
        .clk        (clk),
        .wr_en_i    (wr_en),
        .wr_addr_i  (wr_word_addr),
        .wr_data_i  (wr_data),
        .wr_strb_i  (wr_strb),
        .rd0_en_i   (1'b1),
        .rd0_addr_i (bram_word_addr),
        .rd0_data_o (bram_dout),
        .rd1_en_i   (fetch_req),
        .rd1_addr_i (fetch_word_addr),
        .rd1_data_o (fetch_sram_data)
    );
    assign fetch_data = fetch_sram_data;
`else
    reg [DATA_WIDTH-1:0] bram_dout;
    always @(posedge clk)
        bram_dout <= memory[bram_word_addr];

    reg [DATA_WIDTH-1:0] fetch_data_r;
    assign fetch_data = fetch_data_r;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            fetch_data_r <= 32'h00000013;
            fetch_valid <= 1'b0;
        end else begin
            fetch_valid <= fetch_req;
            if (fetch_req)
                fetch_data_r <= memory[fetch_word_addr];
        end
    end
`endif

`ifdef ASIC_SRAM_MACRO
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            fetch_valid <= 1'b0;
        else
            fetch_valid <= fetch_req;
    end
`endif

    assign burst_data       = bram_dout;
    assign Instruction_Code = bram_dout;   // 1-cycle latency (vestigial port — ICache sits in front)

    // =========================================================================
    // FSM state update
    // =========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            burst_state  <= BURST_IDLE;
            burst_valid  <= 1'b0;
            burst_last   <= 1'b0;
            current_addr <= {ADDR_WIDTH{1'b0}};
            beat_count   <= 8'd0;
            total_beats  <= 8'd0;
        end else begin
            case (burst_state)

                BURST_IDLE: begin
                    if (burst_req) begin
                        current_addr <= burst_addr;
                        beat_count   <= 8'd0;
                        total_beats  <= burst_len;
                        burst_state  <= BURST_ACTIVE;
                        burst_valid  <= 1'b1;
                        burst_last   <= (burst_len == 8'd0);
                    end else begin
                        burst_valid  <= 1'b0;
                        burst_last   <= 1'b0;
                    end
                end

                BURST_ACTIVE: begin
                    if (burst_ready && burst_valid) begin
                        if (burst_last) begin
                            burst_state <= BURST_IDLE;
                            burst_valid <= 1'b0;
                            burst_last  <= 1'b0;
                        end else begin
                            beat_count   <= beat_count + 8'd1;
                            current_addr <= next_addr;
                            burst_valid  <= 1'b1;
                            burst_last   <= next_is_last;
                        end
                    end
                end

                default: burst_state <= BURST_IDLE;

            endcase
        end
    end

    // =========================================================================
    // Memory init — NOP fill plus optional BRAM-resident firmware image.
    // =========================================================================
`ifndef SYNTHESIS
`ifndef ASIC_SRAM_MACRO
    integer i;
    initial begin
        for (i = 0; i < MEM_DEPTH; i = i + 1)
            memory[i] = 32'h00000013;
        if (MEM_INIT_FILE != "")
            $readmemh(MEM_INIT_FILE, memory);
    end
`endif
`endif

endmodule
