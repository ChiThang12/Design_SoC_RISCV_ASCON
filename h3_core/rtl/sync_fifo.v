`timescale 1ns/1ps

// ============================================================================
// Module  : sync_fifo
// Project : ASCON Crypto Accelerator IP
//
// Description:
//   Generic synchronous FIFO with optional FWFT (First-Word-Fall-Through).
//   - Full/empty flags are registered (no combinational glitch)
//   - Simultaneous push + pop when not empty/full is supported
//   - DATA_OUT is registered (read latency = 1 cycle after pop)
//   - DATA_OUT holds last value when empty
//   - [OPT] fwft_dout/fwft_valid: combinational read of FIFO head,
//           available immediately when !empty. Enables zero-latency consume.
//
// Parameters:
//   WIDTH : data width in bits
//   DEPTH : number of entries (must be power of 2)
//
// [FIX] Split mem[] write from pointer reset into separate always blocks.
//
// Root cause of Yosys "Multiple edge sensitive events" error:
//   The original write block `always @(posedge clk or negedge rst_n)` had
//   BOTH `mem[wr_idx] <= din` AND `wr_ptr` reset inside it.  Yosys tries
//   to infer $adff (async-reset DFF) for every signal in that sensitivity
//   list, including the mem[] array.  RAM/ROM arrays cannot be synthesised
//   as $adff; the tool hits an internal contradiction and aborts.
//
// Fix: mem[] lives in its own `always @(posedge clk)` block with NO reset
//   branch.  This maps cleanly to a standard $dff / BRAM primitive.
//   wr_ptr stays in its own `always @(posedge clk or negedge rst_n)` block
//   so it still resets correctly.  Functional behaviour is unchanged:
//   mem[] contents are undefined after rst_n but can never be consumed
//   until wr_ptr advances, which only happens on a valid push.
// ============================================================================

module sync_fifo #(
    parameter WIDTH = 64,
    parameter DEPTH = 4,          // must be power of 2
    // Select the explicit 1R1W SRAM implementation.  It preserves the
    // original FWFT contract and is currently qualified for WIDTH=64 and
    // DEPTH<=512 only.  Other users retain the register-array backend.
    parameter USE_SRAM_BACKEND = 0
) (
    input  wire             clk,
    input  wire             rst_n,

    // Write port
    input  wire [WIDTH-1:0] din,
    input  wire             push,
    output wire             full,

    // Read port (registered — 1 cycle latency after pop)
    output wire [WIDTH-1:0] dout,
    input  wire             pop,
    output wire             empty,

    // FWFT port (combinational — zero latency, valid when fwft_valid=1)
    output wire [WIDTH-1:0] fwft_dout,
    output wire             fwft_valid,

    // Status
    output wire [$clog2(DEPTH):0] count   // number of entries currently stored
);

    localparam PTR_W = $clog2(DEPTH);

`ifndef SYNTHESIS
    // Simulation-only parameter assertion. ASIC mapping is controlled by the flow.
    initial begin
        if ((DEPTH & (DEPTH - 1)) != 0) begin
            $error("sync_fifo: DEPTH=%0d must be a power of 2", DEPTH);
            $finish;
        end
        if (USE_SRAM_BACKEND && ((WIDTH != 64) || (DEPTH > 512))) begin
            $error("sync_fifo: SRAM backend requires WIDTH=64 and DEPTH<=512");
            $finish;
        end
    end
`endif

    generate
        if (USE_SRAM_BACKEND) begin : g_sram_backend
            h3_dma_sram_fifo_64 #(
                .DEPTH(DEPTH)
            ) u_backend (
                .clk(clk), .rst_n(rst_n), .din(din), .push(push),
                .full(full), .dout(dout), .pop(pop), .empty(empty),
                .fwft_dout(fwft_dout), .fwft_valid(fwft_valid),
                .count(count)
            );
        end else begin : g_reg_backend
            reg [WIDTH-1:0] mem [0:DEPTH-1];
            reg [PTR_W:0]   wr_ptr;
            reg [PTR_W:0]   rd_ptr;
            reg [WIDTH-1:0] dout_q;

            wire [PTR_W-1:0] wr_idx = wr_ptr[PTR_W-1:0];
            wire [PTR_W-1:0] rd_idx = rd_ptr[PTR_W-1:0];

            assign full       = (wr_ptr == {~rd_ptr[PTR_W], rd_ptr[PTR_W-1:0]});
            assign empty      = (wr_ptr == rd_ptr);
            assign fwft_dout  = mem[rd_idx];
            assign fwft_valid = ~empty;
            assign count      = wr_ptr - rd_ptr;
            assign dout       = dout_q;

            always @(posedge clk or negedge rst_n) begin
                if (!rst_n)
                    wr_ptr <= {(PTR_W+1){1'b0}};
                else if (push && !full)
                    wr_ptr <= wr_ptr + 1'b1;
            end

            always @(posedge clk) begin
                if (push && !full)
                    mem[wr_idx] <= din;
            end

            always @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    rd_ptr <= {(PTR_W+1){1'b0}};
                    dout_q <= {WIDTH{1'b0}};
                end else if (pop && !empty) begin
                    dout_q <= mem[rd_idx];
                    rd_ptr <= rd_ptr + 1'b1;
                end
            end
        end
    endgenerate

endmodule

// Explicit 64-bit FIFO backend using two 512x32 1R1W SRAM macros.  Every
// accepted push is written to SRAM.  The first word after empty is held in a
// bypass register because same-address read-during-write is macro-dependent.
// For all later pops the read address points at rd_ptr+1 before the active
// edge, so the synchronous SRAM Q becomes the next FWFT head immediately
// after that edge.  This keeps one-pop-per-cycle operation and simultaneous
// push/pop behavior without clocking the SRAM read port while idle.
module h3_dma_sram_fifo_64 #(
    parameter DEPTH = 64
) (
    input  wire             clk,
    input  wire             rst_n,
    input  wire [63:0]      din,
    input  wire             push,
    output wire             full,
    output wire [63:0]      dout,
    input  wire             pop,
    output wire             empty,
    output wire [63:0]      fwft_dout,
    output wire             fwft_valid,
    output wire [$clog2(DEPTH):0] count
);
    localparam PTR_W = $clog2(DEPTH);

    reg [PTR_W:0] wr_ptr;
    reg [PTR_W:0] rd_ptr;
    reg [63:0]    dout_q;
    reg [63:0]    bypass_q;
    reg           bypass_valid_q;

    wire [PTR_W:0] occupancy = wr_ptr - rd_ptr;
    wire push_accept = push && !full;
    wire pop_accept  = pop && !empty;
    wire [PTR_W-1:0] wr_idx = wr_ptr[PTR_W-1:0];
    wire [PTR_W-1:0] rd_next_idx = rd_ptr[PTR_W-1:0] + 1'b1;
    wire [8:0] wr_addr = {{(9-PTR_W){1'b0}}, wr_idx};
    wire [8:0] rd_addr = {{(9-PTR_W){1'b0}}, rd_next_idx};
    wire sram_rd_en = pop_accept && (occupancy > {{PTR_W{1'b0}}, 1'b1});
    wire [63:0] sram_rd_data;

    assign full       = (wr_ptr == {~rd_ptr[PTR_W], rd_ptr[PTR_W-1:0]});
    assign empty      = (wr_ptr == rd_ptr);
    assign count      = occupancy;
    assign fwft_valid = !empty;
    assign fwft_dout  = bypass_valid_q ? bypass_q : sram_rd_data;
    assign dout       = dout_q;

    h3_sram_1r1w_512x32 u_store_lo (
        .clk(clk), .wr_en_i(push_accept), .wr_addr_i(wr_addr),
        .wr_data_i(din[31:0]), .rd_en_i(sram_rd_en),
        .rd_addr_i(rd_addr), .rd_data_o(sram_rd_data[31:0])
    );
    h3_sram_1r1w_512x32 u_store_hi (
        .clk(clk), .wr_en_i(push_accept), .wr_addr_i(wr_addr),
        .wr_data_i(din[63:32]), .rd_en_i(sram_rd_en),
        .rd_addr_i(rd_addr), .rd_data_o(sram_rd_data[63:32])
    );

    // FIFO pointers form inferred BRAM addresses on FPGA.  Synchronous reset
    // prevents an asynchronous control from reaching a RAMB address pin.
`ifdef FPGA_SYNC_RESET
    always @(posedge clk) begin
`else
    always @(posedge clk or negedge rst_n) begin
`endif
        if (!rst_n) begin
            wr_ptr         <= {(PTR_W+1){1'b0}};
            rd_ptr         <= {(PTR_W+1){1'b0}};
            dout_q         <= 64'd0;
            bypass_q       <= 64'd0;
            bypass_valid_q <= 1'b0;
        end else begin
            if (push_accept)
                wr_ptr <= wr_ptr + 1'b1;
            if (pop_accept) begin
                dout_q <= fwft_dout;
                rd_ptr <= rd_ptr + 1'b1;
            end

            // Empty push and one-entry replacement need deterministic bypass
            // data; in both cases the SRAM ports access the same address.
            if (push_accept && empty) begin
                bypass_q       <= din;
                bypass_valid_q <= 1'b1;
            end else if (pop_accept && (occupancy == {{PTR_W{1'b0}}, 1'b1}) && push_accept) begin
                bypass_q       <= din;
                bypass_valid_q <= 1'b1;
            end else if (pop_accept) begin
                bypass_valid_q <= 1'b0;
            end
        end
    end
endmodule
