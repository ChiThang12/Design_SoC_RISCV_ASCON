`timescale 1ns/1ps


module tb_slide_wave1_dma_failclosed;
    localparam CLK_PERIOD = 10;
    localparam MEM_WORDS  = 32768;
    localparam SRC_BASE   = 32'h0000_1000;
    localparam DST_BASE   = 32'h0001_0000;

    reg clk;
    reg rst_n;

    reg  [31:0] src_addr;
    reg  [31:0] dst_addr;
    reg  [31:0] byte_len;
    reg  [7:0]  burst_len;
    reg         decrypt = 1'b0;
    reg  [0:0]  context_id = 1'b0;
    wire [0:0]  context_id_active;
    reg  [127:0] tag_received = 128'h0;
    reg         dma_start;
    reg         dma_soft_rst;

    wire        dma_busy;
    wire        dma_done;
    wire        dma_error;
    wire        status_rd_done;
    wire        status_wr_done;
    wire        status_rd_error;
    wire        status_wr_error;
    wire        status_fifo_overflow;
    wire [31:0] dma_err_addr;

    wire [31:0] core_ptext_0, core_ptext_1, core_ptext_2, core_ptext_3;
    wire        core_data_valid;
    wire        core_data_ready;
    wire        core_start;
    wire        core_data_last;
    wire        core_busy;
    wire        core_done;
    wire        core_data_out_valid;
    wire        core_tag_valid;
    wire [127:0] core_data_out;
    wire [127:0] core_tag_out;
    wire        core_tag_match;
    wire        core_ad_ready;
    wire [127:0] core_ad_in;
    wire        core_ad_valid;
    wire        core_ad_last;

    wire [3:0]  M_AXI_AWID;
    wire [31:0] M_AXI_AWADDR;
    wire [7:0]  M_AXI_AWLEN;
    wire [2:0]  M_AXI_AWSIZE;
    wire [1:0]  M_AXI_AWBURST;
    wire [3:0]  M_AXI_AWCACHE;
    wire [2:0]  M_AXI_AWPROT;
    wire        M_AXI_AWVALID;
    reg         M_AXI_AWREADY;
    wire [63:0] M_AXI_WDATA;
    wire [7:0]  M_AXI_WSTRB;
    wire        M_AXI_WLAST;
    wire        M_AXI_WVALID;
    reg         M_AXI_WREADY;
    reg  [3:0]  M_AXI_BID;
    reg  [1:0]  M_AXI_BRESP;
    reg         M_AXI_BVALID;
    wire        M_AXI_BREADY;
    wire [3:0]  M_AXI_ARID;
    wire [31:0] M_AXI_ARADDR;
    wire [7:0]  M_AXI_ARLEN;
    wire [2:0]  M_AXI_ARSIZE;
    wire [1:0]  M_AXI_ARBURST;
    wire [3:0]  M_AXI_ARCACHE;
    wire [2:0]  M_AXI_ARPROT;
    wire        M_AXI_ARVALID;
    reg         M_AXI_ARREADY;
    reg  [3:0]  M_AXI_RID;
    reg  [63:0] M_AXI_RDATA;
    reg  [1:0]  M_AXI_RRESP;
    reg         M_AXI_RLAST;
    reg         M_AXI_RVALID;
    wire        M_AXI_RREADY;

    reg  [63:0] mem [0:MEM_WORDS-1];

    integer cycle_count;
    integer start_cycle;
    integer done_cycle;
    integer last_b_cycle;
    integer core_out_count;
    integer core_out_first;
    integer core_out_last;
    integer core_out_gap_max;
    integer core_out_gap_cur;
    integer write_beat_count;
    integer i;
    integer pass_count;
    integer fail_count;

    initial clk = 1'b0;
    always #(CLK_PERIOD/2) clk = ~clk;

`ifdef H3_ASIC_FIFO_64_32
    // Match the SoC ASIC candidate.  The stress suite retains the historical
    // deep-FIFO configuration by default for independent throughput studies.
    ascon_dma #(
        .RD_FIFO_DEPTH(64),
        .WR_FIFO_DEPTH(32)
    ) u_dma (
`else
    ascon_dma #(
        .RD_FIFO_DEPTH(512),
        .WR_FIFO_DEPTH(1024)
    ) u_dma (
`endif
        .clk(clk),
        .rst_n(rst_n),
        .src_addr(src_addr),
        .dst_addr(dst_addr),
        .byte_len(byte_len),
        .burst_len(burst_len),
        .ad_src_addr(SRC_BASE),
        .ad_len(32'd16),
        .atu_base(32'h0),
        .atu_window(32'h0),
        .coh_ctrl(2'b00),
        .context_id(context_id),
        .dma_start(dma_start),
        .dma_soft_rst(dma_soft_rst),
        .decrypt(decrypt),
        .core_tag_match(core_tag_match),
        .dma_busy(dma_busy),
        .dma_done(dma_done),
        .dma_error(dma_error),
        .status_rd_done(status_rd_done),
        .status_wr_done(status_wr_done),
        .status_rd_error(status_rd_error),
        .status_wr_error(status_wr_error),
        .status_fifo_overflow(status_fifo_overflow),
        .context_id_active(context_id_active),
        .dma_err_addr(dma_err_addr),
        .core_ptext_0(core_ptext_0),
        .core_ptext_1(core_ptext_1),
        .core_ptext_2(core_ptext_2),
        .core_ptext_3(core_ptext_3),
        .core_data_valid(core_data_valid),
        .core_data_ready(core_data_ready),
        .core_start(core_start),
        .core_data_last(core_data_last),
        .core_busy(core_busy),
        .core_done(core_done),
        .core_data_out_valid(core_data_out_valid),
        .core_tag_valid(core_tag_valid),
        .core_ad_in(core_ad_in),
        .core_ad_valid(core_ad_valid),
        .core_ad_last(core_ad_last),
        .core_ad_ready(core_ad_ready),
        .core_ctext_0(core_data_out[127:96]),
        .core_ctext_1(core_data_out[95:64]),
        .core_ctext_2(core_data_out[63:32]),
        .core_ctext_3(core_data_out[31:0]),
        .core_tag_0(core_tag_out[127:96]),
        .core_tag_1(core_tag_out[95:64]),
        .core_tag_2(core_tag_out[63:32]),
        .core_tag_3(core_tag_out[31:0]),
        .M_AXI_AWID(M_AXI_AWID),
        .M_AXI_AWADDR(M_AXI_AWADDR),
        .M_AXI_AWLEN(M_AXI_AWLEN),
        .M_AXI_AWSIZE(M_AXI_AWSIZE),
        .M_AXI_AWBURST(M_AXI_AWBURST),
        .M_AXI_AWCACHE(M_AXI_AWCACHE),
        .M_AXI_AWPROT(M_AXI_AWPROT),
        .M_AXI_AWVALID(M_AXI_AWVALID),
        .M_AXI_AWREADY(M_AXI_AWREADY),
        .M_AXI_WDATA(M_AXI_WDATA),
        .M_AXI_WSTRB(M_AXI_WSTRB),
        .M_AXI_WLAST(M_AXI_WLAST),
        .M_AXI_WVALID(M_AXI_WVALID),
        .M_AXI_WREADY(M_AXI_WREADY),
        .M_AXI_BID(M_AXI_BID),
        .M_AXI_BRESP(M_AXI_BRESP),
        .M_AXI_BVALID(M_AXI_BVALID),
        .M_AXI_BREADY(M_AXI_BREADY),
        .M_AXI_ARID(M_AXI_ARID),
        .M_AXI_ARADDR(M_AXI_ARADDR),
        .M_AXI_ARLEN(M_AXI_ARLEN),
        .M_AXI_ARSIZE(M_AXI_ARSIZE),
        .M_AXI_ARBURST(M_AXI_ARBURST),
        .M_AXI_ARCACHE(M_AXI_ARCACHE),
        .M_AXI_ARPROT(M_AXI_ARPROT),
        .M_AXI_ARVALID(M_AXI_ARVALID),
        .M_AXI_ARREADY(M_AXI_ARREADY),
        .M_AXI_RID(M_AXI_RID),
        .M_AXI_RDATA(M_AXI_RDATA),
        .M_AXI_RRESP(M_AXI_RRESP),
        .M_AXI_RLAST(M_AXI_RLAST),
        .M_AXI_RVALID(M_AXI_RVALID),
        .M_AXI_RREADY(M_AXI_RREADY),
        .DC_SNOOP_ADDR(),
        .DC_SNOOP_CMD(),
        .DC_SNOOP_REQ_VALID(),
        .DC_SNOOP_REQ_READY(1'b1),
        .DC_SNOOP_RESP_VALID(1'b0),
        .DC_SNOOP_RESP_HIT(1'b0),
        .DC_SNOOP_RESP_DATA(128'h0)
    );

    ascon_CORE #(
        .G_COMB_RND_128(6),
        .G_COMB_RND_128A(4),
        .G_SBOX_PIPELINE(0),
        .G_DUAL_RATE(1),
        .G_AXI_DATA_W(64)
    ) u_core (
        .clk(clk),
        .rst_n(rst_n),
        .start(core_start),
        .mode(2'b00),
        .enc_dec(decrypt),
        .key_in(128'h000102030405060708090A0B0C0D0E0F),
        .nonce_in(128'h101112131415161718191A1B1C1D1E1F),
        .ad_in(core_ad_in),
        .ad_valid(core_ad_valid),
        .ad_last(core_ad_last),
        .data_in({core_ptext_0, core_ptext_1, core_ptext_2, core_ptext_3}),
        .data_valid(core_data_valid),
        .data_last(core_data_last),
        .data_len(7'd16),
        .tag_received(tag_received),
        .data_out(core_data_out),
        .data_out_valid(core_data_out_valid),
        .data_ready(core_data_ready),
        .ad_ready(core_ad_ready),
        .tag_out(core_tag_out),
        .tag_valid(core_tag_valid),
        .tag_match(core_tag_match),
        .done(core_done),
        .busy(core_busy)
    );

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) cycle_count <= 0;
        else cycle_count <= cycle_count + 1;
    end

    reg [31:0] rd_addr;
    reg [7:0]  rd_remaining;
    reg        rd_active;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            M_AXI_ARREADY <= 1'b1;
            M_AXI_RVALID  <= 1'b0;
            M_AXI_RDATA   <= 64'h0;
            M_AXI_RRESP   <= 2'b00;
            M_AXI_RLAST   <= 1'b0;
            M_AXI_RID     <= 4'h0;
            rd_addr       <= 32'h0;
            rd_remaining  <= 8'h0;
            rd_active     <= 1'b0;
        end else begin
            if (M_AXI_ARVALID && M_AXI_ARREADY && !rd_active) begin
                rd_addr      <= M_AXI_ARADDR;
                rd_remaining <= M_AXI_ARLEN;
                rd_active    <= 1'b1;
                M_AXI_RVALID <= 1'b0;
                M_AXI_RLAST  <= 1'b0;
            end else if (rd_active && (!M_AXI_RVALID || M_AXI_RREADY)) begin
                M_AXI_RVALID <= 1'b1;
                M_AXI_RDATA  <= mem[rd_addr[18:3]];
                M_AXI_RRESP  <= 2'b00;
                M_AXI_RID    <= 4'h0;
                M_AXI_RLAST  <= (rd_remaining == 8'd0);
                if (rd_remaining == 8'd0) begin
                    rd_active <= 1'b0;
                end else begin
                    rd_remaining <= rd_remaining - 8'd1;
                    rd_addr      <= rd_addr + 32'd8;
                end
            end else if (M_AXI_RVALID && M_AXI_RREADY) begin
                M_AXI_RVALID <= 1'b0;
                M_AXI_RLAST  <= 1'b0;
            end
        end
    end

    reg [31:0] wr_addr;
    reg [7:0]  wr_remaining;
    reg        wr_active;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            M_AXI_AWREADY <= 1'b1;
            M_AXI_WREADY  <= 1'b1;
            M_AXI_BVALID  <= 1'b0;
            M_AXI_BRESP   <= 2'b00;
            M_AXI_BID     <= 4'h0;
            wr_addr       <= 32'h0;
            wr_remaining  <= 8'h0;
            wr_active     <= 1'b0;
            write_beat_count <= 0;
            last_b_cycle <= -1;
        end else begin
            if (M_AXI_AWVALID && M_AXI_AWREADY) begin
                wr_addr      <= M_AXI_AWADDR;
                wr_remaining <= M_AXI_AWLEN;
                wr_active    <= 1'b1;
            end

            if (M_AXI_WVALID && M_AXI_WREADY) begin
                mem[wr_addr[18:3]] <= M_AXI_WDATA;
                write_beat_count <= write_beat_count + 1;
                if (wr_remaining != 8'd0) begin
                    wr_remaining <= wr_remaining - 8'd1;
                    wr_addr      <= wr_addr + 32'd8;
                end
                if (M_AXI_WLAST) begin
                    wr_active <= 1'b0;
                    M_AXI_BVALID <= 1'b1;
                    last_b_cycle <= cycle_count;
                end
            end

            if (M_AXI_BVALID && M_AXI_BREADY) begin
                M_AXI_BVALID <= 1'b0;
            end
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            core_out_count   <= 0;
            core_out_first   <= -1;
            core_out_last    <= -1;
            core_out_gap_cur <= 0;
            core_out_gap_max <= 0;
        end else begin
            if (core_data_out_valid) begin
                core_out_count <= core_out_count + 1;
                if (core_out_first < 0)
                    core_out_first <= cycle_count;
                if (core_out_last >= 0 && (cycle_count - core_out_last) > core_out_gap_max)
                    core_out_gap_max <= cycle_count - core_out_last;
                core_out_last <= cycle_count;
            end
        end
    end


    task init_mem;
        input integer bytes;
        integer words;
        integer k;
        begin
            words = (bytes + 7) / 8;
            for (k = 0; k < words + 16; k = k + 1)
                mem[(SRC_BASE >> 3) + k] = 64'hA500_0000_0000_0000 ^ k;
        end
    endtask

    task run_case;
        input integer bytes;
        integer timeout;
        integer fair_cycles;
        integer expected_blocks;
        integer expected_write_beats;
        real mbps;
        real core_gap;
        begin
            init_mem(bytes);
            src_addr = SRC_BASE;
            dst_addr = DST_BASE;
            byte_len = bytes[31:0];
            burst_len = 8'd15;
            dma_soft_rst = 1'b0;
            dma_start = 1'b0;
            core_out_count = 0;
            core_out_first = -1;
            core_out_last = -1;
            core_out_gap_max = 0;
            write_beat_count = 0;
            last_b_cycle = -1;

            repeat (4) @(posedge clk);
            start_cycle = cycle_count;
            dma_start = 1'b1;
            @(posedge clk);
            dma_start = 1'b0;

            timeout = 200000;
            while (!dma_done && timeout > 0) begin
                if (0) $display("tmo=%0d phase=%0d tot_blk=%0d rd_start=%b rd_st=%0d ar=%b", timeout, u_dma.u_ctrl_fsm.dma_phase, u_dma.u_ctrl_fsm.total_blocks_q, u_dma.rd_start_w, u_dma.u_rd_engine.state, M_AXI_ARVALID);
                @(posedge clk);
                timeout = timeout - 1;
            end
            done_cycle = cycle_count;

            if (timeout == 0) begin
                $display("[FAIL] timeout bytes=%0d busy=%0d done=%0d err=%0d rd_done=%0d wr_done=%0d rd_err=%0d wr_err=%0d fifo=%0d core_out=%0d core_fed=%0d wr_beats=%0d arvalid=%0d rvalid=%0d awvalid=%0d wvalid=%0d bvalid=%0d rd_count=%0d rd_fwft=%0d phase=%0d bufcnt=%0d buffered=%0d have_hi=%0d core_ready=%0d core_start=%0d core_state=%0d wr_count=%0d wr_push=%0d push_state=%0d wr_beats_done=%0d tag_valid=%0d data_out_valid=%0d core_done=%0d", bytes, dma_busy, dma_done, dma_error, status_rd_done, status_wr_done, status_rd_error, status_wr_error, status_fifo_overflow, core_out_count, u_dma.u_ctrl_fsm.core_blocks_fed, write_beat_count, M_AXI_ARVALID, M_AXI_RVALID, M_AXI_AWVALID, M_AXI_WVALID, M_AXI_BVALID, u_dma.u_rd_fifo.count, u_dma.rd_fifo_fwft_valid, u_dma.u_ctrl_fsm.dma_phase, u_dma.u_ctrl_fsm.payload_buf_count, u_dma.u_ctrl_fsm.payload_blocks_buffered, u_dma.u_ctrl_fsm.payload_have_hi, core_data_ready, core_start, u_core.u_ctrl.state, u_dma.u_wr_fifo.count, u_dma.wr_fifo_push, u_dma.u_ctrl_fsm.push_state, u_dma.u_ctrl_fsm.wr_beats_done, core_tag_valid, core_data_out_valid, core_done);
                fail_count = fail_count + 1;
            end
            if (dma_error) begin
                $display("[FAIL] dma_error bytes=%0d rd=%0d wr=%0d fifo=%0d err=0x%08h", bytes,
                         status_rd_error, status_wr_error, status_fifo_overflow, dma_err_addr);
                fail_count = fail_count + 1;
            end

            fair_cycles = (last_b_cycle >= start_cycle) ? (last_b_cycle - start_cycle) : (done_cycle - start_cycle);
            mbps = (bytes * 8.0 * 100.0) / fair_cycles;
            core_gap = (core_out_count > 1) ? ((core_out_last - core_out_first) * 1.0 / (core_out_count - 1)) : 0.0;

            $display("CSV,%0d,%0d,%0d,%0.2f,%0d,%0d,%0d,%0.2f,%0d",
                     bytes, fair_cycles, done_cycle - start_cycle, mbps,
                     core_out_count, core_out_first, core_out_last, core_gap, core_out_gap_max);

            expected_blocks = (bytes + 15) / 16;
            expected_write_beats = (bytes + 7) / 8 + 2;
            if (!dma_error && timeout != 0 &&
                core_out_count == expected_blocks &&
                write_beat_count == expected_write_beats &&
                !status_fifo_overflow && core_out_gap_max <= 4) begin
                $display("[PASS] stress bytes=%0d blocks=%0d write_beats=%0d", bytes,
                         expected_blocks, expected_write_beats);
                pass_count = pass_count + 1;
            end else begin
                $display("[FAIL] stress invariant bytes=%0d blocks=%0d/%0d writes=%0d/%0d fifo=%0d gap=%0d",
                         bytes, core_out_count, expected_blocks, write_beat_count,
                         expected_write_beats, status_fifo_overflow, core_out_gap_max);
                fail_count = fail_count + 1;
            end
        end
    endtask

    initial begin
        rst_n = 1'b0;
        src_addr = 32'h0;
        dst_addr = 32'h0;
        byte_len = 32'h0;
        burst_len = 8'd15;
        dma_start = 1'b0;
        dma_soft_rst = 1'b0;
        pass_count = 0;
        fail_count = 0;
        for (i = 0; i < MEM_WORDS; i = i + 1)
            mem[i] = 64'h0;
        repeat (10) @(posedge clk);
        rst_n = 1'b1;
        repeat (10) @(posedge clk);

        $display("payload_bytes,fair_cycles,done_cycles,throughput_mbps,core_output_blocks,core_out_first,core_out_last,avg_core_out_gap,max_core_out_gap");
        $dumpfile("sim_outputs/slide_waves/wave1_dma_failclosed.vcd");
        $dumpvars(0, tb_slide_wave1_dma_failclosed);
        context_id = 1'b0; decrypt = 1'b0;
        run_case(128);

        // Now run Context 1 Tampered Decrypt (Fail-Closed!)
        repeat (6) @(posedge clk);
        dma_soft_rst = 1'b1; @(posedge clk); dma_soft_rst = 1'b0;
        repeat (4) @(posedge clk);
        context_id = 1'b1; decrypt = 1'b1;
        tag_received = 128'hDEAD_BEEF_CAFE_BABE_1234_5678_9ABC_DEF0;
        src_addr = DST_BASE;
        dst_addr = 32'h1000_4000;
        byte_len = 32'd128;
        burst_len = 8'd15;
        write_beat_count = 0;
        repeat (4) @(posedge clk);
        dma_start = 1'b1; @(posedge clk); dma_start = 1'b0;
        begin : w_fc
            integer tmo;
            for (tmo = 0; tmo < 5000; tmo = tmo + 1) begin
                @(posedge clk);
                if (dma_error) begin $display("[WAVE1] FAIL-CLOSED ERROR ASSERTED at tmo=%0d!", tmo); disable w_fc; end
            end
        end
        repeat (10) @(posedge clk);
        $display("[WAVE1] Tampered Decrypt: dma_done=%b dma_error=%b tag_match=%b write_beat_count=%0d cstate=%0d phase=%0d ctagv=%b cdone=%b",
                 dma_done, dma_error, core_tag_match, write_beat_count, u_core.u_ctrl.state, u_dma.u_ctrl_fsm.dma_phase, core_tag_valid, core_done);
        if (write_beat_count !== 0) fail_count = fail_count + 1;
        $display("=== DMA stress regression: %0d PASS, %0d FAIL ===", pass_count, fail_count);
        if (fail_count != 0) $fatal;
        $finish;
    end
endmodule









