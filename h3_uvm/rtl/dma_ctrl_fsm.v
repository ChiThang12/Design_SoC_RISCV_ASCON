`timescale 1ns/1ps

// ============================================================================
// Module  : dma_ctrl_fsm  (v4.0 ??? AD + Payload Sequential Phases)
//
// CHANGES from v3.0:
//   [AD-1] Th??m port: ad_src_addr, ad_len (t??? slave register ADDR_AD_ADDR/LEN).
//   [AD-2] Th??m output: core_ad_in[127:0], core_ad_valid, core_ad_last.
//          FSM t??? sinh c??c t??n hi???u n??y khi ?????c AD t??? AXI Master.
//   [AD-3] Khi ad_len=0: b??? qua AD phase (core_ad_valid lu??n=0).
//   [AD-4] Sequence:
//            dma_start ??? [RD_AD phase] ??? [PUMP_AD phase]
//                      ??? [RD_PAYLOAD phase] ??? [PUMP_PAYLOAD phase]
//                      ??? WR CT/Tag ??? DONE
//          Read engine d??ng chung AXI Master port. Khi AD phase xong,
//          FSM chuy???n rd_src_addr sang payload src_addr v?? ti???p t???c.
//   [AD-5] AD block = 64-bit (ASCON-128 rate). L???y 1 FIFO pop (64-bit)
//          l??m 1 AD block. 128-bit upper half = FIFO data, lower = 0 (ASCON-128).
//          V???i ASCON-128a (core t??? x??? l?? rate=128-bit), c???n 2 pop ??? 1 block.
//          Hi???n implement theo ASCON-128 (1 pop = 1 block). Core mode[0]
//          quy???t ?????nh c?? d??ng upper 64-bit hay full 128-bit.
//
// Retained from v3.0:
//   FWFT zero-latency pop, PUMP_START/PUMP_WAIT_CORE, wr_push logic.
// ============================================================================

module dma_ctrl_fsm #(
    parameter RD_FIFO_DEPTH = 4,         // RD FIFO entries (64-bit); caps AD burst
    parameter AUTH_STAGE_BEATS = 1024    // authenticated decrypt staging capacity
) (
    input  wire         clk,
    input  wire         rst_n,

    // ?????? From axi_slave ????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????
    input  wire         dma_start,
    input  wire         dma_soft_rst,
    input  wire         decrypt,
    input  wire         core_tag_match,
    input  wire [31:0]  byte_len,          // plaintext byte length
    input  wire [7:0]   burst_len,
    input  wire [0:0]   context_id,        // H3 context select from register bank

    // ?????? AD parameters (v4.0) ???????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????
    input  wire [31:0]  ad_src_addr,       // AD source address in memory
    input  wire [31:0]  ad_len,            // AD byte length (0 = no AD)

    // ?????? Status outputs ????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????
    output reg          dma_busy,
    output reg          dma_done,
    output reg          dma_error,

    // ?????? Read engine ?????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????
    output reg          rd_start,
    output reg  [31:0]  rd_override_addr,  // NEW: override src_addr for AD fetch
    output reg          rd_use_override,   // NEW: 1=use rd_override_addr, 0=use default src_addr
    output wire [7:0]   rd_burst_len,      // [FIX-AD-BURST] per-phase ARLEN to read engine
    /* verilator lint_off UNUSEDSIGNAL */
    input  wire         rd_busy,
    /* verilator lint_on UNUSEDSIGNAL */
    input  wire         rd_done,
    input  wire         rd_error,

    // ?????? RD FIFO (registered path ??? kept for compatibility) ????????????????????????????????????????????????????????????
    /* verilator lint_off UNUSEDSIGNAL */
    input  wire [63:0]  rd_fifo_dout,
    /* verilator lint_on UNUSEDSIGNAL */
    output wire         rd_fifo_pop,
    /* verilator lint_off UNUSEDSIGNAL */
    input  wire         rd_fifo_empty,
    /* verilator lint_on UNUSEDSIGNAL */

    // ?????? RD FIFO (FWFT ??? combinational, zero-latency) ???????????????????????????????????????????????????????????????????????????
    input  wire [63:0]  rd_fifo_fwft_dout,
    input  wire         rd_fifo_fwft_valid,

    // ?????? ascon_CORE ??? Payload (PT/CT) interface ????????????????????????????????????????????????????????????????????????????????????????????????
    output reg  [31:0]  core_ptext_0,
    output reg  [31:0]  core_ptext_1,
    output reg  [31:0]  core_ptext_2,
    output reg  [31:0]  core_ptext_3,
    output reg          core_data_valid,
    input  wire         core_data_ready,
    output reg          core_start,
    output reg          core_data_last,
    output reg  [6:0]   core_data_len,
    /* verilator lint_off UNUSEDSIGNAL */
    input  wire         core_busy,
    input  wire         core_done,
    /* verilator lint_on UNUSEDSIGNAL */
    input  wire         core_data_out_valid,
    input  wire         core_tag_valid,

    // ?????? ascon_CORE ??? AD interface (v4.0) ???????????????????????????????????????????????????????????????????????????????????????????????????????????????
    output reg  [127:0] core_ad_in,        // AD block data (upper 64-bit valid for ASCON-128)
    output reg          core_ad_valid,     // level: AD block presented to core
    output reg          core_ad_last,      // high on last AD block
    output reg  [6:0]   core_ad_len,
    input  wire         core_ad_ready,     // CONTROLLER in S_AD_LOAD (gate AD pump)

    input  wire [31:0]  core_ctext_0,
    input  wire [31:0]  core_ctext_1,
    input  wire [31:0]  core_ctext_2,
    input  wire [31:0]  core_ctext_3,
    input  wire [31:0]  core_tag_0,
    input  wire [31:0]  core_tag_1,
    input  wire [31:0]  core_tag_2,
    input  wire [31:0]  core_tag_3,

    // ?????? WR FIFO ?????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????
    output reg  [63:0]  wr_fifo_din,
    output reg          wr_fifo_push,
    input  wire         wr_fifo_full,

    // ?????? Write engine ??????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????
    /* verilator lint_off UNUSEDSIGNAL */
    input  wire         wr_busy,
    /* verilator lint_on UNUSEDSIGNAL */
    input  wire         wr_done,
    input  wire         wr_error,

    // ?????? Status bits ?????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????????
    output reg          status_rd_done,
    output reg          status_wr_done,
    output reg          status_fifo_overflow,
    output reg  [0:0]   context_id_active
);

    // The 64-bit AXI write path stores WDATA[7:0] at the lowest byte
    // address.  ASCON words are presented most-significant byte first, so
    // reverse each 32-bit word when returning bytes to firmware memory.
    function automatic [31:0] byte_swap32(input [31:0] word_in);
        begin
            byte_swap32 = {word_in[7:0], word_in[15:8],
                           word_in[23:16], word_in[31:24]};
        end
    endfunction

    // =========================================================================
    // Derived counters
    // =========================================================================
    // Payload memory traffic uses 64-bit AXI beats, while the ASCON
    // datapath consumes a full 128-bit block per core operation.
    wire [28:0] total_rd_beats  = (byte_len[28:0] + 29'd7)  >> 3;
    wire [28:0] total_blocks    = (byte_len[28:0] + 29'd15) >> 4;

    // NIST Ascon-AEAD128 absorbs 16-byte blocks while memory is read in
    // 64-bit beats. Keep beat and block accounting separate.
    wire        has_ad_cfg            = (ad_len != 32'd0);
    wire [28:0] ad_total_rd_beats_cfg = (ad_len[28:0] + 29'd7) >> 3;
    wire [28:0] ad_total_blocks_cfg   = (ad_len[28:0] + 29'd15) >> 4;

    // Snapshot the transaction geometry at dma_start.  Besides preventing a
    // software context/register update from changing an in-flight transfer,
    // this removes the context-bank mux and ad_len rounding arithmetic from
    // the rd_blocks_sent feedback path.
    reg [28:0] ad_total_rd_beats_q;
    reg [28:0] ad_total_blocks_q;
    reg [3:0]  ad_last_bytes_q;
    reg [28:0] total_rd_beats_q;
    reg [28:0] total_blocks_q;

`ifdef FPGA_SYNC_RESET
    always @(posedge clk) begin
`else
    always @(posedge clk or negedge rst_n) begin
`endif
        if (!rst_n) begin
            ad_total_rd_beats_q <= 29'd0;
            ad_total_blocks_q   <= 29'd0;
            ad_last_bytes_q     <= 4'd0;
            total_rd_beats_q    <= 29'd0;
            total_blocks_q      <= 29'd0;
        end else if (dma_soft_rst) begin
            ad_total_rd_beats_q <= 29'd0;
            ad_total_blocks_q   <= 29'd0;
            ad_last_bytes_q     <= 4'd0;
            total_rd_beats_q    <= 29'd0;
            total_blocks_q      <= 29'd0;
        end else if (dma_start) begin
            ad_total_rd_beats_q <= ad_total_rd_beats_cfg;
            ad_total_blocks_q   <= ad_total_blocks_cfg;
            ad_last_bytes_q     <= ad_len[3:0];
            total_rd_beats_q    <= total_rd_beats;
            total_blocks_q      <= total_blocks;
        end
    end

    // [FIX-AD-BURST] AD phase must read EXACTLY ad_total_blocks (capped to RD FIFO
    // depth), NOT the payload burst. The AD pump consumes only ad_total_blocks; a
    // payload-sized over-read (8 beats) fills the 4-entry RD FIFO ??? read engine
    // stalls mid-burst waiting for FIFO space that never frees ??? DMA deadlock (T4).
    wire [7:0]  ad_burst_len = (ad_total_rd_beats_q == 29'd0)          ? 8'd0 :
                               (ad_total_rd_beats_q >= RD_FIFO_DEPTH)  ? (RD_FIFO_DEPTH[7:0] - 8'd1) :
                                                                        (ad_total_rd_beats_q[7:0] - 8'd1);

    wire [28:0] expected_wr_beats = decrypt ? total_rd_beats_q : total_rd_beats_q + 29'd2;

    // =========================================================================
    // Top-level DMA phase
    // =========================================================================
    localparam [1:0]
        DMA_PHASE_AD      = 2'd0,
        DMA_PHASE_PAYLOAD = 2'd1,
        DMA_PHASE_DONE    = 2'd2;

    reg [1:0] dma_phase;
    reg       ad_reads_complete;
    localparam [1:0]
        AD_PMP_IDLE = 2'd0,
        AD_PMP_PRES = 2'd1,
        AD_PMP_WAIT = 2'd2,
        AD_PMP_DONE = 2'd3;
    reg [1:0]  ad_pump_state;
    reg [63:0] ad_hi64;
    reg        ad_have_hi;

    // [FIX-AD-BURST] Burst length latched by read engine at rd_start, selected by
    // current phase. blocks_per_read accounting MUST use the same value so AD/payload
    // block counters advance consistently with what the read engine actually fetches.
    wire [7:0]  cur_burst_len   = (dma_phase == DMA_PHASE_AD) ? ad_burst_len : burst_len;
    assign      rd_burst_len    = cur_burst_len;
    wire [28:0] blocks_per_read = {21'd0, cur_burst_len} + 29'd1;

    // =========================================================================
    // Block counters
    // =========================================================================
    reg [28:0] rd_blocks_sent;      // blocks issued to read engine in current phase
    reg [28:0] core_blocks_fed;     // blocks fed to core (payload pump)
    reg [28:0] ad_blocks_pumped;    // AD blocks pumped to core AD interface
    reg [28:0] wr_beats_done;

    // =========================================================================
    // BLOCK 1: rd_ctrl ??? issue rd_start for AD phase then payload phase
    // =========================================================================
`ifdef FPGA_SYNC_RESET
    always @(posedge clk) begin
`else
    always @(posedge clk or negedge rst_n) begin
`endif
        if (!rst_n) begin
            rd_start         <= 1'b0;
            rd_override_addr <= 32'h0;
            rd_use_override  <= 1'b0;
            rd_blocks_sent   <= 29'd0;
            dma_phase        <= DMA_PHASE_AD;
            status_rd_done   <= 1'b0;
            context_id_active <= 1'b0;
            ad_reads_complete <= 1'b0;
        end else if (dma_soft_rst) begin
            rd_start         <= 1'b0;
            rd_override_addr <= 32'h0;
            rd_use_override  <= 1'b0;
            rd_blocks_sent   <= 29'd0;
            dma_phase        <= DMA_PHASE_AD;
            status_rd_done   <= 1'b0;
            context_id_active <= 1'b0;
            ad_reads_complete <= 1'b0;
        end else begin
            rd_start <= 1'b0; // default pulse

            if (dma_start) begin
                rd_blocks_sent   <= 29'd0;
                status_rd_done   <= 1'b0;
                ad_reads_complete <= 1'b0;
                context_id_active <= context_id;
                if (has_ad_cfg) begin
                    dma_phase        <= DMA_PHASE_AD;
                    rd_override_addr <= ad_src_addr;
                    rd_use_override  <= 1'b1;
                    rd_start         <= 1'b1;
                end else begin
                    dma_phase        <= DMA_PHASE_PAYLOAD;
                    rd_use_override  <= 1'b0;
                    if (total_blocks > 0)
                        rd_start     <= 1'b1;
                end
            end else if (rd_done) begin
                case (dma_phase)
                    DMA_PHASE_AD: begin
                        if (rd_blocks_sent + blocks_per_read < ad_total_rd_beats_q) begin
                            // More AD to fetch
                            rd_start       <= 1'b1;
                            rd_blocks_sent <= rd_blocks_sent + blocks_per_read;
                        end else begin
                            // Do not mix payload beats into the FIFO until the
                            // AD assembler has handed its final block to core.
                            ad_reads_complete <= 1'b1;
                        end
                    end
                    DMA_PHASE_PAYLOAD: begin
                        if (rd_blocks_sent + blocks_per_read < total_rd_beats_q) begin
                            rd_start       <= 1'b1;
                            rd_blocks_sent <= rd_blocks_sent + blocks_per_read;
                        end else begin
                            status_rd_done <= 1'b1;
                        end
                    end
                    default: ;
                endcase
            end else if (dma_phase == DMA_PHASE_AD && ad_reads_complete &&
                         ad_pump_state == AD_PMP_DONE) begin
                rd_blocks_sent  <= 29'd0;
                dma_phase       <= DMA_PHASE_PAYLOAD;
                rd_use_override <= 1'b0;
                if (total_blocks_q > 0)
                    rd_start <= 1'b1;
            end
        end
    end

    // =========================================================================
    // BLOCK 2: AD pump ??? feed AD blocks from RD FIFO to core_ad_in
    //
    // ASCON-128 rate = 64-bit per block. We take 1 FIFO pop (64-bit) and
    // present it as the upper 64-bit of core_ad_in[127:0], lower 64=0.
    // The CONTROLLER absorbs only the rate portion (64-bit for ASCON-128).
    //
    // States:
    //   AD_PMP_IDLE  : waiting for FIFO data (during AD phase only)
    //   AD_PMP_PRES  : presenting block to core, hold 1 cycle for stability
    //   AD_PMP_WAIT  : wait for core to sample AD (CONTROLLER advances state)
    // =========================================================================
`ifdef FPGA_SYNC_RESET
    always @(posedge clk) begin
`else
    always @(posedge clk or negedge rst_n) begin
`endif
        if (!rst_n) begin
            ad_pump_state    <= AD_PMP_DONE;
            core_ad_in       <= 128'h0;
            core_ad_valid    <= 1'b0;
            core_ad_last     <= 1'b0;
            core_ad_len      <= 7'd16;
            ad_blocks_pumped <= 29'd0;
            ad_hi64           <= 64'h0;
            ad_have_hi        <= 1'b0;
        end else if (dma_soft_rst) begin
            ad_pump_state    <= AD_PMP_DONE;
            core_ad_in       <= 128'h0;
            core_ad_valid    <= 1'b0;
            core_ad_last     <= 1'b0;
            core_ad_len      <= 7'd16;
            ad_blocks_pumped <= 29'd0;
            ad_hi64           <= 64'h0;
            ad_have_hi        <= 1'b0;
        end else begin
            core_ad_valid <= 1'b0;
            core_ad_last  <= 1'b0;

            if (dma_start) begin
                ad_blocks_pumped <= 29'd0;
                ad_pump_state    <= has_ad_cfg ? AD_PMP_IDLE : AD_PMP_DONE;
                core_ad_len      <= 7'd16;
                ad_hi64           <= 64'h0;
                ad_have_hi        <= 1'b0;
            end

            case (ad_pump_state)
                AD_PMP_IDLE: begin
                    if (rd_fifo_fwft_valid && core_ad_ready && ad_blocks_pumped < ad_total_blocks_q) begin
                        if (!ad_have_hi) begin
                            ad_hi64    <= rd_fifo_fwft_dout;
                            ad_have_hi <= 1'b1;
                        end else begin
                            core_ad_in <= {ad_hi64[31:0], ad_hi64[63:32],
                                           rd_fifo_fwft_dout[31:0], rd_fifo_fwft_dout[63:32]};
                            ad_have_hi <= 1'b0;
                            ad_pump_state <= AD_PMP_PRES;
                        end
                    end else if (ad_reads_complete && ad_have_hi && core_ad_ready &&
                                 ad_blocks_pumped < ad_total_blocks_q) begin
                        core_ad_in <= {ad_hi64[31:0], ad_hi64[63:32], 64'h0};
                        ad_have_hi <= 1'b0;
                        ad_pump_state <= AD_PMP_PRES;
                    end
                end

                AD_PMP_PRES: begin
                    core_ad_valid    <= 1'b1;
                    core_ad_last     <= (ad_blocks_pumped + 1 >= ad_total_blocks_q);
                    core_ad_len      <= (ad_blocks_pumped + 1 >= ad_total_blocks_q && ad_last_bytes_q != 4'd0) ? {3'd0, ad_last_bytes_q} : 7'd16;
                    ad_blocks_pumped <= ad_blocks_pumped + 1;
                    ad_pump_state    <= AD_PMP_WAIT;
                end

                AD_PMP_WAIT: begin
                    if (ad_blocks_pumped >= ad_total_blocks_q)
                        ad_pump_state <= AD_PMP_DONE;
                    else
                        ad_pump_state <= AD_PMP_IDLE;
                end

                AD_PMP_DONE: begin
                    core_ad_valid <= 1'b0;
                    core_ad_last  <= !has_ad_cfg;
                end

                default: ad_pump_state <= AD_PMP_DONE;
            endcase
        end
    end

    // Separate rd_fifo_pop management ??? combine AD pump pop with payload pump pop
    // AD pump drives rd_fifo_pop in AD_PMP_PRES; payload pump drives it in PUMP_IDLE.
    // Since they are mutually exclusive phases, no arbitration needed.
    // NOTE: rd_fifo_pop is declared as reg; both AD and payload blocks drive it.
    // Verilog 2001: multiple always blocks driving same reg is illegal unless
    // we use a single always block. Re-factor: move rd_fifo_pop to a wire with mux.
    // (See combined always block below; the two blocks above set rd_fifo_pop but
    //  we consolidate into the pump_state always for payload.)
    // ????????? Simplification: use separate reg for each and OR them ????????????????????????????????????????????????
    // (Both are reset to 0 and only one is active at a time per phase.)

    // =========================================================================
    // BLOCK 3: core_pump (Payload) - 128-bit read-ahead pipeline
    // =========================================================================
    // The memory side is 64-bit AXI, while ASCON-128a consumes 128-bit payload
    // blocks. This pump assembles two 64-bit RD FIFO beats into one 128-bit
    // block and keeps up to two assembled blocks in a small skid buffer.
    //
    // Pipeline intent:
    //   RD engine -> RD FIFO -> 128-bit input skid -> ASCON core -> WR FIFO
    //
    // Unlike the old pump, this logic does not wait for core_data_out_valid
    // before fetching the next payload block. It prefetches while the core is
    // busy and only presents a block when the controller asserts data_ready.
    // =========================================================================
    reg [63:0]  payload_hi64;
    reg         payload_have_hi;
    reg [127:0] payload_buf0;
    reg [127:0] payload_buf1;
    reg         payload_last0;
    reg         payload_last1;
    reg [1:0]   payload_buf_count;
    reg [28:0]  payload_blocks_buffered;
    reg         payload_input_done;
    reg [6:0]   payload_len0;
    reg [6:0]   payload_len1;

    wire [6:0] final_payload_len = (byte_len[3:0] == 4'd0) ? 7'd16 :
                                                              {3'd0, byte_len[3:0]};

    wire payload_phase_active = (dma_phase == DMA_PHASE_PAYLOAD) &&
                                (ad_pump_state == AD_PMP_DONE);
    // The core consumes input on the rising edge while data_ready is high.
    // Present each block for exactly one cycle; holding valid until an output
    // arrives replays or loses blocks around S_DATA_PERM.
    wire payload_feed_fire = payload_phase_active && core_data_ready &&
                             !core_data_valid && (payload_buf_count != 2'd0);
    // Keep at most one completed block plus a possible first 64-bit half.
    // The previous two-slot condition could accept a new first half while the
    // completed buffer was full, then overwrite a block on a simultaneous
    // feed/pop cycle.  This conservative condition preserves ordering.
    wire payload_pop_fire  = payload_phase_active && rd_fifo_fwft_valid &&
                             (payload_blocks_buffered < total_blocks_q) &&
                             ((!payload_have_hi && payload_buf_count == 2'd0) ||
                              (payload_have_hi &&
                               (payload_buf_count == 2'd0 || payload_feed_fire)));
    // AXI is 64-bit while Ascon-AEAD128 consumes 128-bit blocks.  The final
    // odd 64-bit beat must become the high half of a zero-padded final block.
    wire payload_pad_fire = payload_phase_active && payload_input_done &&
                            payload_have_hi &&
                            (payload_blocks_buffered < total_blocks_q);
    wire payload_reads_complete = rd_done &&
                                  (rd_blocks_sent + blocks_per_read >= total_rd_beats_q);

    // Consume FWFT data and advance its read pointer in the same clock.
    // A registered pop would make the assembler sample one FIFO head twice.
    wire rd_fifo_pop_payload = payload_pop_fire;
    wire rd_fifo_pop_ad = (ad_pump_state == AD_PMP_IDLE) &&
                          rd_fifo_fwft_valid && core_ad_ready &&
                          (ad_blocks_pumped < ad_total_blocks_q);
    assign rd_fifo_pop = rd_fifo_pop_ad | rd_fifo_pop_payload;

`ifdef FPGA_SYNC_RESET
    always @(posedge clk) begin
`else
    always @(posedge clk or negedge rst_n) begin
`endif
        if (!rst_n) begin
            core_ptext_0            <= 32'h0;
            core_ptext_1            <= 32'h0;
            core_ptext_2            <= 32'h0;
            core_ptext_3            <= 32'h0;
            core_data_valid         <= 1'b0;
            core_start              <= 1'b0;
            core_data_last          <= 1'b0;
            core_data_len           <= 7'd16;
            core_blocks_fed         <= 29'd0;
            payload_hi64            <= 64'h0;
            payload_have_hi         <= 1'b0;
            payload_buf0            <= 128'h0;
            payload_buf1            <= 128'h0;
            payload_last0           <= 1'b0;
            payload_last1           <= 1'b0;
            payload_buf_count       <= 2'd0;
            payload_blocks_buffered <= 29'd0;
            payload_input_done      <= 1'b0;
            payload_len0            <= 7'd16;
            payload_len1            <= 7'd16;
        end else if (dma_soft_rst) begin
            core_ptext_0            <= 32'h0;
            core_ptext_1            <= 32'h0;
            core_ptext_2            <= 32'h0;
            core_ptext_3            <= 32'h0;
            core_data_valid         <= 1'b0;
            core_start              <= 1'b0;
            core_data_last          <= 1'b0;
            core_data_len           <= 7'd16;
            core_blocks_fed         <= 29'd0;
            payload_hi64            <= 64'h0;
            payload_have_hi         <= 1'b0;
            payload_buf0            <= 128'h0;
            payload_buf1            <= 128'h0;
            payload_last0           <= 1'b0;
            payload_last1           <= 1'b0;
            payload_buf_count       <= 2'd0;
            payload_blocks_buffered <= 29'd0;
            payload_input_done      <= 1'b0;
            payload_len0            <= 7'd16;
            payload_len1            <= 7'd16;
        end else begin
            core_start          <= 1'b0;
            core_data_valid     <= 1'b0;
            core_data_last      <= 1'b0;

            if (dma_start) begin
                core_blocks_fed         <= 29'd0;
                payload_blocks_buffered <= 29'd0;
                payload_hi64            <= 64'h0;
                payload_have_hi         <= 1'b0;
                payload_buf0            <= 128'h0;
                payload_buf1            <= 128'h0;
                payload_last0           <= 1'b0;
                payload_last1           <= 1'b0;
                payload_buf_count       <= 2'd0;
                payload_input_done      <= 1'b0;
                payload_len0            <= 7'd16;
                payload_len1            <= 7'd16;
                core_data_valid         <= 1'b0;
                core_data_last          <= 1'b0;
                core_start              <= 1'b1;
            end else if (payload_phase_active) begin
                if (payload_reads_complete)
                    payload_input_done <= 1'b1;
                if (payload_feed_fire) begin
                    core_ptext_0    <= payload_buf0[127:96];
                    core_ptext_1    <= payload_buf0[95:64];
                    core_ptext_2    <= payload_buf0[63:32];
                    core_ptext_3    <= payload_buf0[31:0];
                    core_data_valid        <= 1'b1;
                    core_data_last         <= payload_last0;
                    core_data_len          <= payload_len0;
                    core_blocks_fed        <= core_blocks_fed + 29'd1;

                    payload_buf0      <= payload_buf1;
                    payload_last0     <= payload_last1;
                    payload_len0      <= payload_len1;
                    payload_buf1      <= 128'h0;
                    payload_last1     <= 1'b0;
                    payload_len1      <= 7'd16;
                    payload_buf_count <= payload_buf_count - 2'd1;
                end

                if (payload_pop_fire) begin
                    if (!payload_have_hi) begin
                        payload_hi64    <= rd_fifo_fwft_dout;
                        payload_have_hi <= 1'b1;
                    end else begin
                        payload_have_hi         <= 1'b0;
                        payload_blocks_buffered <= payload_blocks_buffered + 29'd1;

                        if (payload_feed_fire && payload_buf_count == 2'd1) begin
                            payload_buf0      <= {byte_swap32(payload_hi64[31:0]), byte_swap32(payload_hi64[63:32]),
                                                  byte_swap32(rd_fifo_fwft_dout[31:0]), byte_swap32(rd_fifo_fwft_dout[63:32])};
                            payload_last0     <= (payload_blocks_buffered + 29'd1 >= total_blocks_q);
                            payload_len0      <= (payload_blocks_buffered + 29'd1 >= total_blocks_q) ? final_payload_len : 7'd16;
                            payload_buf_count <= 2'd1;
                        end else if (payload_feed_fire && payload_buf_count == 2'd2) begin
                            payload_buf1      <= {byte_swap32(payload_hi64[31:0]), byte_swap32(payload_hi64[63:32]),
                                                  byte_swap32(rd_fifo_fwft_dout[31:0]), byte_swap32(rd_fifo_fwft_dout[63:32])};
                            payload_last1     <= (payload_blocks_buffered + 29'd1 >= total_blocks_q);
                            payload_len1      <= (payload_blocks_buffered + 29'd1 >= total_blocks_q) ? final_payload_len : 7'd16;
                            payload_buf_count <= 2'd2;
                        end else if (payload_buf_count == 2'd0) begin
                            payload_buf0      <= {byte_swap32(payload_hi64[31:0]), byte_swap32(payload_hi64[63:32]),
                                                  byte_swap32(rd_fifo_fwft_dout[31:0]), byte_swap32(rd_fifo_fwft_dout[63:32])};
                            payload_last0     <= (payload_blocks_buffered + 29'd1 >= total_blocks_q);
                            payload_len0      <= (payload_blocks_buffered + 29'd1 >= total_blocks_q) ? final_payload_len : 7'd16;
                            payload_buf_count <= 2'd1;
                        end else begin
                            payload_buf1      <= {byte_swap32(payload_hi64[31:0]), byte_swap32(payload_hi64[63:32]),
                                                  byte_swap32(rd_fifo_fwft_dout[31:0]), byte_swap32(rd_fifo_fwft_dout[63:32])};
                            payload_last1     <= (payload_blocks_buffered + 29'd1 >= total_blocks_q);
                            payload_len1      <= (payload_blocks_buffered + 29'd1 >= total_blocks_q) ? final_payload_len : 7'd16;
                            payload_buf_count <= 2'd2;
                        end
                    end
                end else if (payload_pad_fire) begin
                    payload_have_hi         <= 1'b0;
                    payload_blocks_buffered <= payload_blocks_buffered + 29'd1;

                    if (payload_feed_fire && payload_buf_count == 2'd1) begin
                        payload_buf0      <= {byte_swap32(payload_hi64[31:0]), byte_swap32(payload_hi64[63:32]), 64'h0};
                        payload_last0     <= 1'b1;
                        payload_len0      <= final_payload_len;
                        payload_buf_count <= 2'd1;
                    end else if (payload_buf_count == 2'd0) begin
                        payload_buf0      <= {byte_swap32(payload_hi64[31:0]), byte_swap32(payload_hi64[63:32]), 64'h0};
                        payload_last0     <= 1'b1;
                        payload_len0      <= final_payload_len;
                        payload_buf_count <= 2'd1;
                    end else begin
                        payload_buf1      <= {byte_swap32(payload_hi64[31:0]), byte_swap32(payload_hi64[63:32]), 64'h0};
                        payload_last1     <= 1'b1;
                        payload_len1      <= final_payload_len;
                        payload_buf_count <= 2'd2;
                    end
                end
            end
        end
    end
    // ?????? AD pump pop (separate reg to avoid multi-driver) ??????????????????????????????????????????????????????????????????
    // =========================================================================
    // BLOCK 4: wr_push (CT/Tag ??? WR FIFO) & Overall DMA Status
    // =========================================================================
    reg [2:0]  push_state;
    reg [31:0] latch_ctext_2, latch_ctext_3;
    reg [31:0] latch_tag_0, latch_tag_1, latch_tag_2, latch_tag_3;
    reg        tag_latch_pending;
    reg [28:0] ctext_beats_enqueued;
    // DMA decrypt is fail-closed.  Plaintext is staged locally and is only
    // copied to the write FIFO after the core's constant-time tag check.
    reg [28:0] auth_stage_wr;
    reg [28:0] auth_stage_rd;
    reg        auth_release;
    reg        auth_stage_overflow;
    reg        auth_stage_pending;
    reg        auth_stage_rd_req;
    reg        auth_stage_rd_wait;
    reg [63:0] auth_stage_pending_data;
    localparam AUTH_STAGE_ADDR_W = $clog2(AUTH_STAGE_BEATS);
    wire auth_stage_wr0_en = decrypt && core_data_out_valid &&
                               (auth_stage_wr < AUTH_STAGE_BEATS);
    wire [AUTH_STAGE_ADDR_W-1:0] auth_stage_wr0_addr =
        auth_stage_wr[AUTH_STAGE_ADDR_W-1:0];
    wire [63:0] auth_stage_wr0_data =
        {byte_swap32(core_ctext_1), byte_swap32(core_ctext_0)};
    wire auth_stage_wr1_en = auth_stage_wr0_en &&
                               (auth_stage_wr + 29'd1 < total_rd_beats_q) &&
                               (auth_stage_wr + 29'd1 < AUTH_STAGE_BEATS);
    wire [AUTH_STAGE_ADDR_W-1:0] auth_stage_wr1_addr =
        auth_stage_wr0_addr + {{(AUTH_STAGE_ADDR_W-1){1'b0}}, 1'b1};
    wire [63:0] auth_stage_wr1_data =
        {byte_swap32(core_ctext_3), byte_swap32(core_ctext_2)};
    wire [63:0] auth_stage_rd_data;
    wire        auth_stage_rd_valid;

    // This is intentionally a real 1R1W macro wrapper in ASIC synthesis,
    // rather than an inferred register array.  Its synchronous read is
    // handled below by auth_stage_rd_req/auth_stage_rd_wait.
    h3_auth_stage_sram #(
        .ADDR_W(AUTH_STAGE_ADDR_W)
    ) u_auth_stage_sram (
        .clk        (clk),
        .rst_n      (rst_n),
        .wr0_en_i   (auth_stage_wr0_en),
        .wr0_addr_i (auth_stage_wr0_addr),
        .wr0_data_i (auth_stage_wr0_data),
        .wr1_en_i   (auth_stage_wr1_en),
        .wr1_addr_i (auth_stage_wr1_addr),
        .wr1_data_i (auth_stage_wr1_data),
        .rd_en_i    (auth_stage_rd_req),
        .rd_addr_i  (auth_stage_rd[AUTH_STAGE_ADDR_W-1:0]),
        .rd_data_o  (auth_stage_rd_data),
        .rd_valid_o (auth_stage_rd_valid)
    );

`ifdef FPGA_SYNC_RESET
    always @(posedge clk) begin
`else
    always @(posedge clk or negedge rst_n) begin
`endif
        if (!rst_n) begin
            wr_fifo_push         <= 1'b0;
            wr_fifo_din          <= 64'h0;
            push_state           <= 3'd0;
            wr_beats_done        <= 29'd0;
            status_wr_done       <= 1'b0;
            status_fifo_overflow <= 1'b0;
            dma_busy             <= 1'b0;
            dma_done             <= 1'b0;
            dma_error            <= 1'b0;
            latch_ctext_2        <= 32'h0;
            latch_ctext_3        <= 32'h0;
            latch_tag_0          <= 32'h0;
            latch_tag_1          <= 32'h0;
            latch_tag_2          <= 32'h0;
            latch_tag_3          <= 32'h0;
            tag_latch_pending    <= 1'b0;
            ctext_beats_enqueued <= 29'd0;
            auth_stage_wr        <= 29'd0;
            auth_stage_rd        <= 29'd0;
            auth_release         <= 1'b0;
            auth_stage_overflow  <= 1'b0;
            auth_stage_pending   <= 1'b0;
            auth_stage_rd_req    <= 1'b0;
            auth_stage_rd_wait   <= 1'b0;
            auth_stage_pending_data <= 64'h0;
        end else if (dma_soft_rst) begin
            wr_fifo_push         <= 1'b0;
            wr_fifo_din          <= 64'h0;
            push_state           <= 3'd0;
            wr_beats_done        <= 29'd0;
            status_wr_done       <= 1'b0;
            status_fifo_overflow <= 1'b0;
            dma_busy             <= 1'b0;
            dma_done             <= 1'b0;
            dma_error            <= 1'b0;
            tag_latch_pending    <= 1'b0;
            ctext_beats_enqueued <= 29'd0;
            auth_stage_wr        <= 29'd0;
            auth_stage_rd        <= 29'd0;
            auth_release         <= 1'b0;
            auth_stage_overflow  <= 1'b0;
            auth_stage_pending   <= 1'b0;
            auth_stage_rd_req    <= 1'b0;
            auth_stage_rd_wait   <= 1'b0;
            auth_stage_pending_data <= 64'h0;
        end else begin
            wr_fifo_push <= 1'b0;
            dma_done     <= 1'b0;
            auth_stage_rd_req <= 1'b0;

            if (dma_start) begin
                dma_busy       <= 1'b1;
                dma_error      <= 1'b0;
                status_wr_done <= 1'b0;
                wr_beats_done  <= 29'd0;
                ctext_beats_enqueued <= 29'd0;
                push_state     <= 3'd0;
                auth_stage_wr  <= 29'd0;
                auth_stage_rd  <= 29'd0;
                auth_release   <= 1'b0;
                auth_stage_overflow <= 1'b0;
                auth_stage_pending <= 1'b0;
                auth_stage_rd_wait <= 1'b0;
            end

            if (rd_error || wr_error)
                dma_error <= 1'b1;

            if (decrypt) begin
                // Stage 64-bit plaintext beats.  The lower beat is absent for
                // a final 1..8 byte block, matching total_rd_beats exactly.
                if (core_data_out_valid) begin
                    if (auth_stage_wr >= AUTH_STAGE_BEATS) begin
                        auth_stage_overflow <= 1'b1;
                        dma_error           <= 1'b1;
                    end else begin
                        if (auth_stage_wr + 29'd1 < total_rd_beats_q) begin
                            if (auth_stage_wr + 29'd1 >= AUTH_STAGE_BEATS) begin
                                auth_stage_overflow <= 1'b1;
                                dma_error           <= 1'b1;
                                auth_stage_wr       <= auth_stage_wr + 29'd1;
                            end else begin
                                auth_stage_wr <= auth_stage_wr + 29'd2;
                            end
                        end else begin
                            auth_stage_wr <= auth_stage_wr + 29'd1;
                        end
                    end
                end

                // core_done follows tag_cmp_done by a cycle, so tag_match is
                // stable here.  A failed tag never creates a write transaction.
                if (core_done) begin
                    if (core_tag_match && !auth_stage_overflow) begin
                        auth_release <= 1'b1;
                    end else begin
                        dma_busy  <= 1'b0;
                        dma_done  <= 1'b1;
                        dma_error <= 1'b1;
                    end
                end

                // wr_fifo_push is registered.  Do not retire a staging beat
                // merely because the FIFO was non-full while scheduling it:
                // it can become full before the FIFO samples the push on the
                // following edge.  Keep the beat pending until that sampled
                // push is accepted.
                if (auth_stage_pending) begin
                    if (wr_fifo_push && !wr_fifo_full) begin
                        auth_stage_pending <= 1'b0;
                        auth_stage_rd <= auth_stage_rd + 29'd1;
                    end else begin
                        wr_fifo_din  <= auth_stage_pending_data;
                        wr_fifo_push <= 1'b1;
                    end
                end else if (auth_stage_rd_wait && auth_stage_rd_valid) begin
                    auth_stage_pending_data <= auth_stage_rd_data;
                    auth_stage_pending <= 1'b1;
                    auth_stage_rd_wait <= 1'b0;
                    wr_fifo_din  <= auth_stage_rd_data;
                    wr_fifo_push <= 1'b1;
                end else if (!auth_stage_rd_wait && auth_release && auth_stage_rd < auth_stage_wr) begin
                    auth_stage_rd_req  <= 1'b1;
                    auth_stage_rd_wait <= 1'b1;
                end
            end else if (wr_fifo_full && (core_data_out_valid || core_tag_valid || push_state != 0 || tag_latch_pending)) begin
                status_fifo_overflow <= 1'b1;
                dma_error            <= 1'b1;
            end else begin
                case (push_state)
                    3'd0: begin
                        if (core_data_out_valid) begin
                            wr_fifo_din   <= {
                                byte_swap32(core_ctext_1), byte_swap32(core_ctext_0)};
                            wr_fifo_push  <= 1'b1;
                            ctext_beats_enqueued <= ctext_beats_enqueued + 29'd1;
                            latch_ctext_2 <= core_ctext_2;
                            latch_ctext_3 <= core_ctext_3;
                            if (core_tag_valid) begin
                                tag_latch_pending <= 1'b1;
                                latch_tag_0 <= core_tag_0;
                                latch_tag_1 <= core_tag_1;
                                latch_tag_2 <= core_tag_2;
                                latch_tag_3 <= core_tag_3;
                            end
                            // A 128-bit core result can contain either one or
                            // two 64-bit payload beats.  Do not emit a phantom
                            // lower beat for an 1..8 byte final block.
                            if (ctext_beats_enqueued + 29'd1 < total_rd_beats_q)
                                push_state <= 3'd1;
                            else
                                push_state <= 3'd0;
                        end else if (core_tag_valid) begin
                            wr_fifo_din  <= {
                                byte_swap32(core_tag_1), byte_swap32(core_tag_0)};
                            wr_fifo_push <= 1'b1;
                            latch_tag_2  <= core_tag_2;
                            latch_tag_3  <= core_tag_3;
                            tag_latch_pending <= 1'b0;
                            push_state   <= 3'd2;
                        end else if (tag_latch_pending) begin
                            wr_fifo_din  <= {
                                byte_swap32(latch_tag_1), byte_swap32(latch_tag_0)};
                            wr_fifo_push <= 1'b1;
                            tag_latch_pending <= 1'b0;
                            push_state   <= 3'd2;
                        end
                    end
                    3'd1: begin
                        wr_fifo_din  <= {
                            byte_swap32(latch_ctext_3), byte_swap32(latch_ctext_2)};
                        wr_fifo_push <= 1'b1;
                        ctext_beats_enqueued <= ctext_beats_enqueued + 29'd1;
                        if (core_tag_valid) begin
                            tag_latch_pending <= 1'b1;
                            latch_tag_0 <= core_tag_0;
                            latch_tag_1 <= core_tag_1;
                            latch_tag_2 <= core_tag_2;
                            latch_tag_3 <= core_tag_3;
                        end
                        push_state   <= 3'd0;
                    end
                    3'd2: begin
                        wr_fifo_din  <= {
                            byte_swap32(latch_tag_3), byte_swap32(latch_tag_2)};
                        wr_fifo_push <= 1'b1;
                        push_state   <= 3'd0;
                    end
                    default: push_state <= 3'd0;
                endcase
            end

            if (wr_done) begin
                wr_beats_done <= wr_beats_done + 1'b1;
                if (wr_beats_done + 1'b1 == expected_wr_beats) begin
                    status_wr_done <= 1'b1;
                    dma_busy       <= 1'b0;
                    dma_done       <= 1'b1;
                end
            end
        end
    end

endmodule
