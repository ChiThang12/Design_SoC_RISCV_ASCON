`timescale 1ns/1ps

// ============================================================================
// Module  : ascon_ip_top  (v7 ??? AD DMA + Watchdog + Zeroization + DMA errors)
//
// CHANGES vs v6:
//   P1-AD-DMA : core_ad_in/valid/last nay ???????c multiplexed gi???a CPU-Direct
//               (register bank) v?? DMA mode (t??? ascon_dma.core_ad_*).
//               ascon_dma ???? c?? FSM ????? t??? fetch AD t??? RAM qua AXI Master.
//   P2-WDT    : ascon_watchdog module ???????c instantiate, k???t n???i wdt_cfg/ctrl
//               t??? slave v??o watchdog, output timeout v??o slave STATUS[7].
//   P3-ZEROI  : CTRL[3]=ZEROIZE x??? l?? trong slave (reg bank clear).
//   P3-DMAERR : status_rd_error/wr_error/fifo_overflow/err_addr k???t n???i
//               t??? ascon_dma v??o slave thay v?? b??? tr???ng.
//
// CHANGES vs v5:
//   FIX-BUG-TOP9 : core_tag_received v?? core_ad_* tr?????c ????y b??? hard-code =
//                  128'h0 / 1'b0. Fix: k??o t??? register slave (TAG_IN_0..3 v??
//                  AD_ADDR/AD_LEN). Decrypt AEAD v?? AD injection nay ho???t ?????ng
//                  ????ng chu???n NIST SP 800-232.
//
// CHANGES vs v4:
//   FIX-BUG-TOP5 : X??a ho??n to??n AXI-Stream mode v?? u_axis instantiation.
//                  L?? do: AXIS_WRAPPER kh??ng c???n thi???t cho SoC CPU+DMA.
//                  B??? s_axis_*/m_axis_* kh???i port list.
//
//   FIX-BUG-TOP6 : core_start_mux trong DMA mode tr?????c ????y ch??? d??ng
//                  dma_core_start, kh??ng ki???m tra data_valid.
//                  Race condition: CORE start tr?????c khi DMA FSM n???p ptext.
//                  Fix: core_start_mux = dma_core_start & dma_core_data_valid.
//
//   FIX-BUG-TOP7 : burst_len=8'd1 g??y DMA ph??t 2-beat (128-bit total) qua
//                  width converter 64???32. Converter c???t kh??ng ????ng boundary.
//                  Fix: burst_len=8'd0 ??? 1-beat 64-bit ??? converter c???t 2??32-bit.
//
//   FIX-BUG-TOP8 : o_tag/o_tag_valid/o_busy kh??ng c?? assign trong v4.
//                  Fix: wire tr???c ti???p t??? core_tag_out_w, core_tag_valid_w,
//                  core_busy_w | dma_busy_w.
//
// Hai ch??? ????? ho???t ?????ng (slave_dma_en t??? register CTRL[2]):
//   [1] CPU-Direct mode (dma_en=0):
//       CPU vi???t KEY/NONCE/PT qua AXI4-Full slave ??? ascon_CORE (u_core_cpu)
//       H??? tr??? INCR burst ????? n???p Key/Nonce 128-bit b???ng memcpy (4 beat ?? 32-bit)
//
//   [2] DMA mode (dma_en=1):
//       DMA fetch PT t??? DDR (1-beat 64-bit) ??? ascon_CORE ??? CT/TAG ??? DDR
//
// NOTE v??? compile filelist (KH??NG d??ng `include):
//   1. ascon_INITIALIZATION, ascon_STATE_REGISTER, ascon_DATAPATH,
//      ascon_PERMUTATION, ascon_TAG_GENERATOR, ascon_TAG_COMPARATOR,
//      ascon_CONTROLLER
//   2. ascon_CORE.v
//   3. ascon_axi_slave.v
//   4. ascon_dma + submodules
//   5. ascon_ip_top.v  ??? file n??y, KH??NG `include g?? c???
// ============================================================================
// FIX-BUG-TOP1: X??a t???t c??? `include ??? d??ng compile filelist thay th??? (xem NOTE ??? header)

module ascon_ip_top #(
    // ---- Spec Section 2.2 ----
    parameter G_COMB_RND_128  = 6,
    parameter G_COMB_RND_128A = 4,
    parameter G_SBOX_PIPELINE = 0,  // PERMUTATION v8 ch??? h??? tr??? =0 (combinational)
    parameter G_DUAL_RATE     = 1,
    parameter G_AXI_DATA_W    = 64,
    // ---- AXI4-Full Slave (CPU) ----
    parameter S_ADDR_WIDTH = 32,
    parameter S_DATA_WIDTH = 32,
    parameter S_ID_WIDTH   = 4,
    // ---- AXI4-Full Master (DMA) ----
    parameter M_ADDR_WIDTH  = 32,
    parameter M_DATA_WIDTH  = 64,
    parameter M_ID_WIDTH    = 4,
    // ---- DMA FIFO ----
    // FPGA defaults are intentionally modest. Large FWFT FIFOs / auth staging
    // buffers can otherwise be expanded into LUT/FF resources by Vivado.
    parameter RD_FIFO_DEPTH = 64,
    parameter WR_FIFO_DEPTH = 128,
    // One 64-bit staging beat per ciphertext beat.  An 8 KiB authenticated
    // decrypt therefore needs 1024 beats; smaller values fail closed but
    // cannot satisfy the firmware long-frame contract.
    parameter AUTH_STAGE_BEATS = 1024
) (
    input  wire  clk,
    input  wire  rst_n,

    // =========================================================================
    // AXI4-Full Slave Interface (from CPU)
    // FIX-BUG1: t???t c??? t??n hi???u AXI4-Full ???????c k???t n???i ?????y ????? v??o u_slave
    // =========================================================================
    input  wire [S_ID_WIDTH-1:0]     S_AXI_AWID,
    input  wire [S_ADDR_WIDTH-1:0]   S_AXI_AWADDR,
    input  wire [7:0]                S_AXI_AWLEN,
    input  wire [2:0]                S_AXI_AWSIZE,
    input  wire [1:0]                S_AXI_AWBURST,
    input  wire [2:0]                S_AXI_AWPROT,
    input  wire                      S_AXI_AWVALID,
    output wire                      S_AXI_AWREADY,

    input  wire [S_DATA_WIDTH-1:0]   S_AXI_WDATA,
    input  wire [S_DATA_WIDTH/8-1:0] S_AXI_WSTRB,
    input  wire                      S_AXI_WLAST,
    input  wire                      S_AXI_WVALID,
    output wire                      S_AXI_WREADY,

    output wire [S_ID_WIDTH-1:0]     S_AXI_BID,
    output wire [1:0]                S_AXI_BRESP,
    output wire                      S_AXI_BVALID,
    input  wire                      S_AXI_BREADY,

    input  wire [S_ID_WIDTH-1:0]     S_AXI_ARID,
    input  wire [S_ADDR_WIDTH-1:0]   S_AXI_ARADDR,
    input  wire [7:0]                S_AXI_ARLEN,
    input  wire [2:0]                S_AXI_ARSIZE,
    input  wire [1:0]                S_AXI_ARBURST,
    input  wire [2:0]                S_AXI_ARPROT,
    input  wire                      S_AXI_ARVALID,
    output wire                      S_AXI_ARREADY,

    output wire [S_ID_WIDTH-1:0]     S_AXI_RID,
    output wire [S_DATA_WIDTH-1:0]   S_AXI_RDATA,
    output wire [1:0]                S_AXI_RRESP,
    output wire                      S_AXI_RLAST,
    output wire                      S_AXI_RVALID,
    input  wire                      S_AXI_RREADY,

    // =========================================================================
    // AXI4-Full Master Interface (DMA ??? DDR)
    // =========================================================================
    output wire [M_ID_WIDTH-1:0]       M_AXI_AWID,
    output wire [M_ADDR_WIDTH-1:0]     M_AXI_AWADDR,
    output wire [7:0]                  M_AXI_AWLEN,
    output wire [2:0]                  M_AXI_AWSIZE,
    output wire [1:0]                  M_AXI_AWBURST,
    output wire [3:0]                  M_AXI_AWCACHE,
    output wire [2:0]                  M_AXI_AWPROT,
    output wire                        M_AXI_AWVALID,
    input  wire                        M_AXI_AWREADY,

    output wire [M_DATA_WIDTH-1:0]     M_AXI_WDATA,
    output wire [M_DATA_WIDTH/8-1:0]   M_AXI_WSTRB,
    output wire                        M_AXI_WLAST,
    output wire                        M_AXI_WVALID,
    input  wire                        M_AXI_WREADY,

    input  wire [M_ID_WIDTH-1:0]       M_AXI_BID,
    input  wire [1:0]                  M_AXI_BRESP,
    input  wire                        M_AXI_BVALID,
    output wire                        M_AXI_BREADY,

    output wire [M_ID_WIDTH-1:0]       M_AXI_ARID,
    output wire [M_ADDR_WIDTH-1:0]     M_AXI_ARADDR,
    output wire [7:0]                  M_AXI_ARLEN,
    output wire [2:0]                  M_AXI_ARSIZE,
    output wire [1:0]                  M_AXI_ARBURST,
    output wire [3:0]                  M_AXI_ARCACHE,
    output wire [2:0]                  M_AXI_ARPROT,
    output wire                        M_AXI_ARVALID,
    input  wire                        M_AXI_ARREADY,

    input  wire [M_ID_WIDTH-1:0]       M_AXI_RID,
    input  wire [M_DATA_WIDTH-1:0]     M_AXI_RDATA,
    input  wire [1:0]                  M_AXI_RRESP,
    input  wire                        M_AXI_RLAST,
    input  wire                        M_AXI_RVALID,
    output wire                        M_AXI_RREADY,

    // Optional sideband snoop interface for hardware-coherent DMA
    output wire [M_ADDR_WIDTH-1:0]      DC_SNOOP_ADDR,
    output wire [1:0]                   DC_SNOOP_CMD,
    output wire                         DC_SNOOP_REQ_VALID,
    input  wire                         DC_SNOOP_REQ_READY,
    input  wire                         DC_SNOOP_RESP_VALID,
    input  wire                         DC_SNOOP_RESP_HIT,
    input  wire [127:0]                 DC_SNOOP_RESP_DATA,

    // Tag output (parallel)
    output wire [127:0]               o_tag,
    output wire                       o_tag_valid,
    output wire                       o_busy,
    output wire                       o_done,
    output wire                       o_tag_fail,
    output wire                       o_context_id,

    // =========================================================================
    // Interrupt
    // =========================================================================
    output wire  irq
);

    // =========================================================================
    // Internal wires: ascon_axi_slave ??? ascon_CORE (CPU-Direct / DMA mode)
    // =========================================================================
    wire [127:0] slave_core_key;
    wire [127:0] slave_core_nonce;
    wire [127:0] slave_core_data_in;
    wire [6:0]   slave_core_data_len;   // FIX-BUG2: t??? register
    wire         slave_core_enc_dec;
    wire [1:0]   slave_core_mode;
    wire         slave_core_start;
    /* verilator lint_off UNUSEDSIGNAL */
    wire         slave_core_soft_rst;  // output of slave, not forwarded
    /* verilator lint_on UNUSEDSIGNAL */  // connected to slave but not forwarded (intentional)

    wire         core_busy_w;
    wire         core_done_w;
    wire         core_data_out_valid_w;
    wire [127:0] core_data_out_w;
    wire         core_tag_match_w;
    wire [127:0] core_tag_out_w;
    wire         core_tag_valid_w;
    wire         tag_fail_w;
    wire         core_data_valid_w; // NEW
    wire         core_data_ready_w; // NEW

    // =========================================================================
    // Internal wires: slave ??? DMA
    // =========================================================================
    wire [31:0]  slave_dma_src_addr;
    wire [31:0]  slave_dma_dst_addr;
    wire [31:0]  slave_dma_length;
    wire [31:0]  slave_atu_base;
    wire [31:0]  slave_atu_window;
    wire [1:0]   slave_dma_coh_ctrl;
    wire [7:0]   slave_dma_burst_len; // NEW
    wire         slave_dma_en;
    wire         slave_dma_start;
    wire         slave_dma_soft_rst;

    wire         dma_busy_w;
    wire         dma_done_w;
    wire         dma_error_w;
    wire [0:0]   dma_context_id_active_w;

    // =========================================================================
    // Internal wires: DMA ??? CORE
    // =========================================================================
    wire [31:0]  dma_core_ptext_0;
    wire [31:0]  dma_core_ptext_1;
    wire [31:0]  dma_core_ptext_2;
    wire [31:0]  dma_core_ptext_3;
    wire         dma_core_data_valid;  // DMA???CORE data valid; gated v???i dma_core_start trong core_start_mux
    wire         dma_core_data_ready;
    wire         dma_core_start;
    wire         dma_core_data_last; // NEW
    wire [6:0]   dma_core_data_len;
    wire [6:0]   dma_core_ad_len;
    wire         core_ad_ready_w;    // NEW: CONTROLLER in S_AD_LOAD ??? DMA AD pump gate

    wire [31:0]  core_dma_ctext_0;
    wire [31:0]  core_dma_ctext_1;
    wire [31:0]  core_dma_ctext_2;
    wire [31:0]  core_dma_ctext_3;
    wire [31:0]  core_dma_tag_0;
    wire [31:0]  core_dma_tag_1;
    wire [31:0]  core_dma_tag_2;
    wire [31:0]  core_dma_tag_3;

    // =========================================================================
    // Internal wires: slave AEAD outputs (tag_received + AD DMA channel)
    // =========================================================================
    wire [31:0]  slave_tag_in_0, slave_tag_in_1;
    wire [31:0]  slave_tag_in_2, slave_tag_in_3;
    wire [31:0]  slave_ad_addr,  slave_ad_len;
    wire [0:0]   slave_context_id;
    // P1 FIX: AD payload data registers from slave (up to 128-bit)
    wire [31:0]  slave_ad_data_0, slave_ad_data_1;
    wire [31:0]  slave_ad_data_2, slave_ad_data_3;
    // Watchdog / DMA1 (reserved ??? not connected to engine yet)
    /* verilator lint_off UNUSEDSIGNAL */
    wire [31:0]  slave_wdt_cfg;
    wire         slave_wdt_ctrl;
    wire [31:0]  slave_dma1_src, slave_dma1_dst, slave_dma1_len;
    wire [7:0]   slave_dma1_burst_len;
    wire         slave_dma1_en, slave_dma1_start, slave_dma1_soft_rst;
    /* verilator lint_on UNUSEDSIGNAL */

    // =========================================================================
    // Watchdog internal wires
    // =========================================================================
    wire wdt_timeout_w;  // timeout sticky ??? slave STATUS[7]

    // =========================================================================
    // DMA granular error wires
    // =========================================================================
    wire        dma_rd_error_w;
    wire        dma_wr_error_w;
    wire        dma_fifo_ov_w;
    wire [31:0] dma_err_addr_w;

    // =========================================================================
    // [FIX] B??? AXI-Stream mode. core_start_mux:
    //   CPU-Direct: slave_core_start_pulse (rising-edge c???a slave_core_start)
    //               ??? ?????m b???o CORE nh???n ????ng 1-cycle pulse, kh??ng b??? restart
    //                 li??n t???c n???u AXI slave gi??? core_start HIGH nhi???u cycle
    //   DMA mode:   dma_core_start starts CORE early; CORE then waits in
    //               S_DATA_LOAD until dma_core_data_valid asserts.
    // =========================================================================
    // Edge-detect: t???o 1-cycle pulse t??? slave_core_start (c?? th??? l?? level)
    reg slave_core_start_d;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) slave_core_start_d <= 1'b0;
        else        slave_core_start_d <= slave_core_start;
    end
    wire slave_core_start_pulse = slave_core_start & ~slave_core_start_d;

    wire dma_mode_active = slave_dma_en | slave_dma_start;

    wire core_start_mux = dma_mode_active
        ? dma_core_start
        : slave_core_start_pulse;

    // DMA cung c???p 2x32-bit word (ptext_0=upper, ptext_1=lower) ??? gh??p 64-bit
    // ?????t v??o upper 64-bit c???a 128-bit data_in, lower 64-bit zero-pad
    // DATAPATH s??? d??ng data_len ????? bi???t ch??? l???y bao nhi??u byte th???c t???
    wire [127:0] core_data_in_mux = dma_mode_active
        ? {dma_core_ptext_0, dma_core_ptext_1, dma_core_ptext_2, dma_core_ptext_3}
        : slave_core_data_in;

    wire core_data_last = dma_mode_active ? dma_core_data_last : 1'b1;
    wire core_data_valid = dma_mode_active ? dma_core_data_valid : 1'b1;
    wire [6:0] core_data_len_mux = dma_mode_active ? dma_core_data_len : slave_core_data_len;

    // =========================================================================
    // AD input mux:
    //   CPU-Direct (dma_en=0): l???y t??? register bank (slave_ad_data_0..3)
    //   DMA mode   (dma_en=1): l???y t??? DMA engine (dma_ad_in_w/valid/last)
    //   DMA engine t??? fetch AD t??? RAM theo phase AD, FSM trong ascon_dma.
    // =========================================================================
    // DMA AD output wires
    wire [127:0] dma_ad_in_w;
    wire         dma_ad_valid_w;
    wire         dma_ad_last_w;

    wire [127:0] core_ad_in    = dma_mode_active ? dma_ad_in_w
                                              : {slave_ad_data_0, slave_ad_data_1,
                                                 slave_ad_data_2, slave_ad_data_3};
    wire         core_ad_valid = dma_mode_active ? dma_ad_valid_w
                                              : (slave_ad_len != 32'h0);
    // core_ad_last semantics:
    //   last=1, valid=0 ??? "no AD at all" ??? CONTROLLER skips to DOM_SEP
    //   last=1, valid=1 ??? last AD block
    //   last=0, valid=0 ??? AD expected but not ready yet ??? CONTROLLER holds in S_AD_LOAD
    wire         core_ad_last  = dma_mode_active
                                    ? ((slave_ad_len == 32'h0) ? 1'b1 : dma_ad_last_w)
                                    : ((slave_ad_len == 32'h0) ? 1'b1 : core_ad_valid);
    wire [6:0]   core_ad_len_mux = dma_mode_active ? dma_core_ad_len : slave_ad_len[6:0];

    // FIX-BUG-TOP9: k???t n???i tag_received t??? register slave thay v?? hard-code 0.
    // CPU ghi TAG_IN_0..3 (0x128..0x134) tr?????c khi decrypt ??? CORE so s??nh ????ng.
    wire [127:0] core_tag_received = {
        slave_tag_in_0, slave_tag_in_1,
        slave_tag_in_2, slave_tag_in_3
    };

    // Slice core output for DMA
    assign core_dma_ctext_0 = core_data_out_w[127:96];
    assign core_dma_ctext_1 = core_data_out_w[95:64];
    assign core_dma_ctext_2 = core_data_out_w[63:32];
    assign core_dma_ctext_3 = core_data_out_w[31:0];
    assign core_dma_tag_0   = core_tag_out_w[127:96];
    assign core_dma_tag_1   = core_tag_out_w[95:64];
    assign core_dma_tag_2   = core_tag_out_w[63:32];
    assign core_dma_tag_3   = core_tag_out_w[31:0];

    assign dma_core_data_ready = core_data_ready_w; // properly route ready

    // =========================================================================
    // u_slave : ascon_axi_slave v2.0 (AXI4-Full)
    // FIX-BUG1: t???t c??? AXI4-Full ports ???????c k???t n???i
    // =========================================================================
    ascon_axi_slave #(
        .ADDR_WIDTH(S_ADDR_WIDTH),
        .DATA_WIDTH(S_DATA_WIDTH),
        .ID_WIDTH  (S_ID_WIDTH)
    ) u_slave (
        .clk                (clk),
        .rst_n              (rst_n),

        // FIX-BUG1: Write Address Channel ??? ?????y ????? AXI4-Full
        .S_AXI_AWID         (S_AXI_AWID),
        .S_AXI_AWADDR       (S_AXI_AWADDR),
        .S_AXI_AWLEN        (S_AXI_AWLEN),
        .S_AXI_AWSIZE       (S_AXI_AWSIZE),
        .S_AXI_AWBURST      (S_AXI_AWBURST),
        .S_AXI_AWPROT       (S_AXI_AWPROT),
        .S_AXI_AWVALID      (S_AXI_AWVALID),
        .S_AXI_AWREADY      (S_AXI_AWREADY),

        .S_AXI_WDATA        (S_AXI_WDATA),
        .S_AXI_WSTRB        (S_AXI_WSTRB),
        .S_AXI_WLAST        (S_AXI_WLAST),
        .S_AXI_WVALID       (S_AXI_WVALID),
        .S_AXI_WREADY       (S_AXI_WREADY),

        .S_AXI_BID          (S_AXI_BID),
        .S_AXI_BRESP        (S_AXI_BRESP),
        .S_AXI_BVALID       (S_AXI_BVALID),
        .S_AXI_BREADY       (S_AXI_BREADY),

        // FIX-BUG1: Read Address Channel ??? ?????y ????? AXI4-Full
        .S_AXI_ARID         (S_AXI_ARID),
        .S_AXI_ARADDR       (S_AXI_ARADDR),
        .S_AXI_ARLEN        (S_AXI_ARLEN),
        .S_AXI_ARSIZE       (S_AXI_ARSIZE),
        .S_AXI_ARBURST      (S_AXI_ARBURST),
        .S_AXI_ARPROT       (S_AXI_ARPROT),
        .S_AXI_ARVALID      (S_AXI_ARVALID),
        .S_AXI_ARREADY      (S_AXI_ARREADY),

        .S_AXI_RID          (S_AXI_RID),
        .S_AXI_RDATA        (S_AXI_RDATA),
        .S_AXI_RRESP        (S_AXI_RRESP),
        .S_AXI_RLAST        (S_AXI_RLAST),
        .S_AXI_RVALID       (S_AXI_RVALID),
        .S_AXI_RREADY       (S_AXI_RREADY),

        .core_key           (slave_core_key),
        .core_nonce         (slave_core_nonce),
        .core_data_in       (slave_core_data_in),
        .core_data_len      (slave_core_data_len),  // FIX-BUG2: t??? register
        .core_enc_dec       (slave_core_enc_dec),
        .core_mode          (slave_core_mode),
        .core_start         (slave_core_start),
        .core_soft_rst      (slave_core_soft_rst),

        .core_busy          (core_busy_w),
        .core_done          (core_done_w),
        .core_data_out_valid(core_data_out_valid_w),
        .core_data_out      (core_data_out_w),
        .core_tag_out       (core_tag_out_w),
        .core_tag_valid     (core_tag_valid_w),
        .core_tag_match     (core_tag_match_w), // FIX-BUG-TOP9: tag comparator ??? STATUS[6]

        .dma_src_addr       (slave_dma_src_addr),
        .dma_dst_addr       (slave_dma_dst_addr),
        .dma_length         (slave_dma_length),
        .dma_burst_len      (slave_dma_burst_len), // NEW
        .dma_en             (slave_dma_en),
        .dma_start          (slave_dma_start),
        .dma_soft_rst       (slave_dma_soft_rst),
        .dma_coh_ctrl_o     (slave_dma_coh_ctrl),
        .atu_base_o         (slave_atu_base),
        .atu_window_o       (slave_atu_window),

        .dma_busy           (dma_busy_w),
        .dma_done           (dma_done_w),
        .dma_error          (dma_error_w),

        .irq                (irq),
        .status_tag_fail_o  (tag_fail_w),

        // AEAD outputs
        .ad_addr_o          (slave_ad_addr),
        .ad_len_o           (slave_ad_len),
        .tag_in_o_0         (slave_tag_in_0),
        .tag_in_o_1         (slave_tag_in_1),
        .tag_in_o_2         (slave_tag_in_2),
        .tag_in_o_3         (slave_tag_in_3),

        // P1 FIX: AD payload data
        .ad_data_o_0        (slave_ad_data_0),
        .ad_data_o_1        (slave_ad_data_1),
        .ad_data_o_2        (slave_ad_data_2),
        .ad_data_o_3        (slave_ad_data_3),
        .context_id_o       (slave_context_id),

        // Watchdog outputs
        .wdt_cfg_o          (slave_wdt_cfg),
        .wdt_ctrl_o         (slave_wdt_ctrl),

        // Watchdog timeout input (v7 P2)
        .wdt_timeout_i      (wdt_timeout_w),

        // DMA granular error inputs (v7 P3)
        .dma_rd_error_i     (dma_rd_error_w),
        .dma_wr_error_i     (dma_wr_error_w),
        .dma_fifo_overflow_i(dma_fifo_ov_w),
        .dma_err_addr_i     (dma_err_addr_w),

        // DMA channel 1 outputs (reserved)
        .dma1_src_addr      (slave_dma1_src),
        .dma1_dst_addr      (slave_dma1_dst),
        .dma1_len           (slave_dma1_len),
        .dma1_burst_len     (slave_dma1_burst_len),
        .dma1_en            (slave_dma1_en),
        .dma1_start         (slave_dma1_start),
        .dma1_soft_rst      (slave_dma1_soft_rst)
    );

    // =========================================================================
    // u_core_cpu : ascon_CORE cho CPU-Direct / DMA mode
    // core_start_mux:
    //   CPU-Direct (dma_en=0): slave_core_start (1-cycle pulse t??? slave)
    //   DMA mode   (dma_en=1): dma_core_start & dma_core_data_valid
    // mode[0] ch???n ASCON-128 (0) vs ASCON-128a (1)
    // =========================================================================
    // tag_match: k???t qu??? so s??nh tag trong decrypt mode
    // FIX-PINCONNECTEMPTY: k???t n???i v??o wire thay v?? b??? tr???ng

    // Slave soft-reset is itself a registered one-cycle synchronous pulse.
    // Combine it only with a registered watchdog edge pulse; neither source is
    // combinational MMIO.  This preserves the established reset timing while
    // making watchdog timeout an actual abort, not merely a sticky status bit.
    reg wdt_timeout_d;
    wire watchdog_abort_pulse = wdt_timeout_w & ~wdt_timeout_d;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wdt_timeout_d   <= 1'b0;
        end else begin
            wdt_timeout_d   <= wdt_timeout_w;
        end
    end
    wire core_abort = slave_core_soft_rst | watchdog_abort_pulse;
    wire dma_abort  = slave_dma_soft_rst | watchdog_abort_pulse;
    wire core_rst_n = rst_n & ~core_abort;

    ascon_CORE #(
        .G_COMB_RND_128 (G_COMB_RND_128),
        .G_COMB_RND_128A(G_COMB_RND_128A),
        .G_SBOX_PIPELINE(G_SBOX_PIPELINE),
        .G_DUAL_RATE    (G_DUAL_RATE),
        .G_AXI_DATA_W   (G_AXI_DATA_W)
    ) u_core_cpu (
        .clk          (clk),
        .rst_n        (core_rst_n),
        .start        (core_start_mux),
        .mode         (slave_core_mode),     // mode[0]: 0=128, 1=128a
        .enc_dec      (slave_core_enc_dec),
        .key_in       (slave_core_key),
        .nonce_in     (slave_core_nonce),
        .ad_in        (core_ad_in),
        .ad_valid     (core_ad_valid),
        .ad_last      (core_ad_last),
        .ad_len       (core_ad_len_mux),
        .data_in      (core_data_in_mux),
        .data_valid   (core_data_valid), // NEW
        .data_last    (core_data_last),
        .data_len     (core_data_len_mux),
        .tag_received (core_tag_received),
        .data_out     (core_data_out_w),
        .data_out_valid(core_data_out_valid_w),
        .data_ready   (core_data_ready_w), // NEW
        .ad_ready     (core_ad_ready_w),   // NEW: for DMA AD pump synchronization
        .tag_out      (core_tag_out_w),
        .tag_valid    (core_tag_valid_w),
        .tag_match    (core_tag_match_w),
        .done         (core_done_w),
        .busy         (core_busy_w)
    );

    // =========================================================================
    // u_dma : ascon_dma (AXI4-Full Master)
    // burst_len=8'd0 ??? 1-beat 64-bit. C???u h??nh linh ho???t qua register DMA_BURST_LEN.
    // =========================================================================
    ascon_dma #(
        .ADDR_WIDTH    (M_ADDR_WIDTH),
        .AXI_DATA_WIDTH(M_DATA_WIDTH),
        .AXI_ID_WIDTH  (M_ID_WIDTH),
        .RD_FIFO_DEPTH (RD_FIFO_DEPTH),
        .WR_FIFO_DEPTH (WR_FIFO_DEPTH),
        .AUTH_STAGE_BEATS (AUTH_STAGE_BEATS)
    ) u_dma (
        .clk                  (clk),
        .rst_n                (rst_n),

        .src_addr             (slave_dma_src_addr),
        .dst_addr             (slave_dma_dst_addr),
        .byte_len             (slave_dma_length),
        .burst_len            (slave_dma_burst_len),
        // AD parameters (v7 P1)
        .ad_src_addr          (slave_ad_addr),
        .ad_len               (slave_ad_len),
        .atu_base             (slave_atu_base),
        .atu_window           (slave_atu_window),
        .coh_ctrl             (slave_dma_coh_ctrl),
        .context_id           (slave_context_id),

        .dma_start            (slave_dma_start),
        .dma_soft_rst         (dma_abort),
        .decrypt              (slave_core_enc_dec),
        .core_tag_match       (core_tag_match_w),

        .dma_busy             (dma_busy_w),
        .dma_done             (dma_done_w),
        .dma_error            (dma_error_w),
        .context_id_active    (dma_context_id_active_w),

        // DMA granular errors (v7 P3) ??? k???t n???i ?????y ????? thay v?? b??? tr???ng
        .status_rd_done       (),
        .status_wr_done       (),
        .status_rd_error      (dma_rd_error_w),
        .status_wr_error      (dma_wr_error_w),
        .status_fifo_overflow (dma_fifo_ov_w),
        .dma_err_addr         (dma_err_addr_w),

        .core_ptext_0         (dma_core_ptext_0),
        .core_ptext_1         (dma_core_ptext_1),
        .core_ptext_2         (dma_core_ptext_2),
        .core_ptext_3         (dma_core_ptext_3),
        .core_data_valid      (dma_core_data_valid),
        .core_data_ready      (dma_core_data_ready),
        .core_start           (dma_core_start),
        .core_data_last       (dma_core_data_last),
        .core_data_len        (dma_core_data_len),
        .core_busy            (core_busy_w),
        .core_done            (core_done_w),
        .core_data_out_valid  (core_data_out_valid_w),
        .core_tag_valid       (core_tag_valid_w),
        // AD outputs (v7 P1)
        .core_ad_in           (dma_ad_in_w),
        .core_ad_valid        (dma_ad_valid_w),
        .core_ad_last         (dma_ad_last_w),
        .core_ad_len          (dma_core_ad_len),
        .core_ad_ready        (core_ad_ready_w),   // CONTROLLER in S_AD_LOAD ??? gate AD pump

        .core_ctext_0         (core_dma_ctext_0),
        .core_ctext_1         (core_dma_ctext_1),
        .core_ctext_2         (core_dma_ctext_2),
        .core_ctext_3         (core_dma_ctext_3),
        .core_tag_0           (core_dma_tag_0),
        .core_tag_1           (core_dma_tag_1),
        .core_tag_2           (core_dma_tag_2),
        .core_tag_3           (core_dma_tag_3),

        .M_AXI_AWID           (M_AXI_AWID),
        .M_AXI_AWADDR         (M_AXI_AWADDR),
        .M_AXI_AWLEN          (M_AXI_AWLEN),
        .M_AXI_AWSIZE         (M_AXI_AWSIZE),
        .M_AXI_AWBURST        (M_AXI_AWBURST),
        .M_AXI_AWCACHE        (M_AXI_AWCACHE),
        .M_AXI_AWPROT         (M_AXI_AWPROT),
        .M_AXI_AWVALID        (M_AXI_AWVALID),
        .M_AXI_AWREADY        (M_AXI_AWREADY),

        .M_AXI_WDATA          (M_AXI_WDATA),
        .M_AXI_WSTRB          (M_AXI_WSTRB),
        .M_AXI_WLAST          (M_AXI_WLAST),
        .M_AXI_WVALID         (M_AXI_WVALID),
        .M_AXI_WREADY         (M_AXI_WREADY),

        .M_AXI_BID            (M_AXI_BID),
        .M_AXI_BRESP          (M_AXI_BRESP),
        .M_AXI_BVALID         (M_AXI_BVALID),
        .M_AXI_BREADY         (M_AXI_BREADY),

        .M_AXI_ARID           (M_AXI_ARID),
        .M_AXI_ARADDR         (M_AXI_ARADDR),
        .M_AXI_ARLEN          (M_AXI_ARLEN),
        .M_AXI_ARSIZE         (M_AXI_ARSIZE),
        .M_AXI_ARBURST        (M_AXI_ARBURST),
        .M_AXI_ARCACHE        (M_AXI_ARCACHE),
        .M_AXI_ARPROT         (M_AXI_ARPROT),
        .M_AXI_ARVALID        (M_AXI_ARVALID),
        .M_AXI_ARREADY        (M_AXI_ARREADY),

        .M_AXI_RID            (M_AXI_RID),
        .M_AXI_RDATA          (M_AXI_RDATA),
        .M_AXI_RRESP          (M_AXI_RRESP),
        .M_AXI_RLAST          (M_AXI_RLAST),
        .M_AXI_RVALID         (M_AXI_RVALID),
        .M_AXI_RREADY         (M_AXI_RREADY),
        .DC_SNOOP_ADDR        (DC_SNOOP_ADDR),
        .DC_SNOOP_CMD         (DC_SNOOP_CMD),
        .DC_SNOOP_REQ_VALID   (DC_SNOOP_REQ_VALID),
        .DC_SNOOP_REQ_READY   (DC_SNOOP_REQ_READY),
        .DC_SNOOP_RESP_VALID  (DC_SNOOP_RESP_VALID),
        .DC_SNOOP_RESP_HIT    (DC_SNOOP_RESP_HIT),
        .DC_SNOOP_RESP_DATA   (DC_SNOOP_RESP_DATA)
    );

    // =========================================================================
    // u_wdt : ascon_watchdog (P2)
    // clear khi core_done ho???c soft_rst
    // =========================================================================
    ascon_watchdog u_wdt (
        .clk    (clk),
        .rst_n  (rst_n),
        .cfg    (slave_wdt_cfg),
        .enable (slave_wdt_ctrl),
        .busy   (core_busy_w | dma_busy_w),
        .clear  (core_done_w | slave_core_soft_rst),
        .timeout(wdt_timeout_w)
    );

    // =========================================================================
    // Output assigns
    // =========================================================================
    assign o_tag       = core_tag_out_w;
    assign o_tag_valid = core_tag_valid_w;
    assign o_busy      = core_busy_w | dma_busy_w;  // ph???n ??nh tr???ng th??i c??? Core v?? DMA
    assign o_done      = core_done_w | dma_done_w;
    assign o_tag_fail  = tag_fail_w;
    assign o_context_id = slave_context_id;

endmodule



