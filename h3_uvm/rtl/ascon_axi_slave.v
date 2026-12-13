`timescale 1ns/1ps

// ============================================================================
// Module  : ascon_axi_slave
// Version : 2.6  (H3 context banking + ZEROIZE + WDT_TIMEOUT + DMA granular error reporting)
//
// Changes vs v2.3:
//   FIX-MODE-OVERLAP : reg_mode[0] và core_enc_dec trước đây cùng dùng bit[0]
//                      khiến "chọn variant" và "chọn hướng" xung đột nhau.
//                      Production mode contract: only NIST Ascon-AEAD128.
//                      reg_mode[1] selects direction; reg_mode[0] is zero.
//
// Changes vs v2.2:
//   FIX-INCR-BURST : WR_DATA không tăng wr_addr_lat qua các beat của burst.
//                    Khi CPU dùng memcpy để nạp Key[127:0] hoặc Nonce[127:0],
//                    GCC/CPU phát AXI INCR burst: AWLEN=3, 4 beat × 32-bit.
//                    v2.2 decode tất cả 4 beat vào địa chỉ đầu (KEY_0),
//                    KEY_1/KEY_2/KEY_3 không bao giờ được ghi → key sai.
//                    Fix:
//                      WR_IDLE: set WREADY=1 khi AW handshake (mở kênh W)
//                      WR_DATA: decode mỗi beat WVALID ngay lập tức,
//                               tăng wr_addr_lat += 4 nếu !WLAST,
//                               chuyển WR_RESP chỉ khi WLAST=1.
//
// Changes vs v2.1:
//   FIX-BUG-CTRL2 : core_start bị suppressed khi DMA_EN=1.
//   FIX-BUG-AWREADY : AWREADY=1 chuyển sang WR_DONE (sau BVALID=0).
//   FIX-WLAST       : Thêm wr_wlast_lat, decode khi WLAST=1.
//   FIX-BUG-CTRL    : Tách điều kiện core_start / dma_start.
//
// Changes vs v1.9:
//   FIX-BUG1 : Nâng cấp AXI4-Lite → AXI4-Full, burst read/write.
//   FIX-BUG2 : Thêm register ADDR_DATA_LEN (offset 0x03C).
//
//   ATU-1    : Thêm register ADDR_ATU_BASE/ADDR_ATU_WINDOW cho DMA address
//              translation window ở phía ascon_dma.
//   COH-1    : Thêm register ADDR_DMA_COH_CTRL cho ASCON DMA sideband coherence.
//              bit[0]=read snoop enable, bit[1]=write invalidate enable.
//   H3-1     : Thêm CONTEXT_SEL + 2 context bank cho core-facing state.
// ============================================================================
module ascon_axi_slave #(
    parameter ADDR_WIDTH = 32,
    parameter DATA_WIDTH = 32,
    parameter ID_WIDTH   = 4
) (
    input  wire                    clk,
    input  wire                    rst_n,

    // ── AXI4-Full Write Address Channel
    input  wire [ID_WIDTH-1:0]     S_AXI_AWID,
    /* verilator lint_off UNUSEDSIGNAL */
    input  wire [ADDR_WIDTH-1:0]   S_AXI_AWADDR,   // [31:12] unused (12-bit offset only)
    /* verilator lint_on UNUSEDSIGNAL */
    /* verilator lint_off UNUSEDSIGNAL */
    input  wire [7:0]              S_AXI_AWLEN,    // AXI4-Full port, not decoded (single-reg)
    input  wire [2:0]              S_AXI_AWSIZE,
    input  wire [1:0]              S_AXI_AWBURST,
    input  wire [2:0]              S_AXI_AWPROT,
    /* verilator lint_on UNUSEDSIGNAL */
    input  wire                    S_AXI_AWVALID,
    output reg                     S_AXI_AWREADY,

    // ── AXI4-Full Write Data Channel
    input  wire [DATA_WIDTH-1:0]   S_AXI_WDATA,
    input  wire [DATA_WIDTH/8-1:0] S_AXI_WSTRB,
    input  wire                    S_AXI_WLAST,
    input  wire                    S_AXI_WVALID,
    output reg                     S_AXI_WREADY,

    // ── AXI4-Full Write Response Channel
    output reg  [ID_WIDTH-1:0]     S_AXI_BID,
    output reg  [1:0]              S_AXI_BRESP,
    output reg                     S_AXI_BVALID,
    input  wire                    S_AXI_BREADY,

    // ── AXI4-Full Read Address Channel
    input  wire [ID_WIDTH-1:0]     S_AXI_ARID,
    /* verilator lint_off UNUSEDSIGNAL */
    input  wire [ADDR_WIDTH-1:0]   S_AXI_ARADDR,   // [31:12] unused (12-bit offset only)
    /* verilator lint_on UNUSEDSIGNAL */
    input  wire [7:0]              S_AXI_ARLEN,
    /* verilator lint_off UNUSEDSIGNAL */
    input  wire [2:0]              S_AXI_ARSIZE,   // AXI4-Full port, not decoded (fixed-reg read)
    input  wire [1:0]              S_AXI_ARBURST,
    input  wire [2:0]              S_AXI_ARPROT,
    /* verilator lint_on UNUSEDSIGNAL */
    input  wire                    S_AXI_ARVALID,
    output reg                     S_AXI_ARREADY,

    // ── AXI4-Full Read Data Channel
    output reg  [ID_WIDTH-1:0]     S_AXI_RID,
    output reg  [DATA_WIDTH-1:0]   S_AXI_RDATA,
    output reg  [1:0]              S_AXI_RRESP,
    output reg                     S_AXI_RLAST,
    output reg                     S_AXI_RVALID,
    input  wire                    S_AXI_RREADY,

    // ── Interface to ascon_CORE
    output wire [127:0]            core_key,
    output wire [127:0]            core_nonce,
    output wire [127:0]            core_data_in,
    output wire [6:0]              core_data_len,
    output wire                    core_enc_dec,
    output wire [1:0]              core_mode,
    output reg                     core_start,
    output reg                     core_soft_rst,

    input  wire                    core_busy,
    input  wire                    core_done,
    input  wire                    core_data_out_valid,
    /* verilator lint_off UNUSEDSIGNAL */
    input  wire [127:0]            core_data_out,  // [63:0] zero in ASCON-128 mode
    /* verilator lint_on UNUSEDSIGNAL */
    input  wire [127:0]            core_tag_out,
    input  wire                    core_tag_valid,
    input  wire                    core_tag_match, // FIX-BUG-TOP9: tag comparator result

    // ── Interface to ascon_dma
    output wire [31:0]             dma_src_addr,
    output wire [31:0]             dma_dst_addr,
    output wire [31:0]             dma_length,
    output wire [7:0]              dma_burst_len,
    output wire                    dma_en,
    output reg                     dma_start,
    output reg                     dma_soft_rst,
    output wire [1:0]              dma_coh_ctrl_o,
    output wire [31:0]             atu_base_o,
    output wire [31:0]             atu_window_o,

    input  wire                    dma_busy,
    input  wire                    dma_done,
    input  wire                    dma_error,

    // ── Interrupt
    output wire                    irq,
    output wire                    status_tag_fail_o,
    // New ports for AEAD support
    output wire [31:0]            ad_addr_o,
    output wire [31:0]            ad_len_o,
    output wire [31:0]            tag_in_o_0,
    output wire [31:0]            tag_in_o_1,
    output wire [31:0]            tag_in_o_2,
    output wire [31:0]            tag_in_o_3,
    // Watchdog configuration
    output wire [31:0]            wdt_cfg_o,
    output wire                    wdt_ctrl_o,
    // Watchdog timeout input (v2.5)
    input  wire                    wdt_timeout_i,
    // DMA granular error inputs (v2.5)
    input  wire                    dma_rd_error_i,
    input  wire                    dma_wr_error_i,
    input  wire                    dma_fifo_overflow_i,
    input  wire [31:0]             dma_err_addr_i,
    // Second DMA channel registers
    output wire [31:0]            dma1_src_addr,
    output wire [31:0]            dma1_dst_addr,
    output wire [31:0]            dma1_len,
    output wire [7:0]             dma1_burst_len,
    output wire                    dma1_en,
    output wire                    dma1_start,
    output wire                    dma1_soft_rst,
    // P1 FIX: AD payload outputs (CPU-direct mode, max 128-bit)
    // ascon_top kết nối vào core_ad_in khi slave_ad_len != 0
    output wire [31:0]             ad_data_o_0,
    output wire [31:0]             ad_data_o_1,
    output wire [31:0]             ad_data_o_2,
    output wire [31:0]             ad_data_o_3,
    output wire [0:0]              context_id_o
);

    // =========================================================================
    // Address offset localparams  (12-bit offset from base)
    // =========================================================================
    localparam [11:0]
        ADDR_CTRL      = 12'h020,
        ADDR_STATUS    = 12'h004,
        ADDR_CONTEXT_SEL = 12'h008,
        ADDR_MODE      = 12'h000,
        ADDR_IRQ_EN    = 12'h00C,
        ADDR_KEY_0     = 12'h010,
        ADDR_KEY_1     = 12'h014,
        ADDR_KEY_2     = 12'h018,
        ADDR_KEY_3     = 12'h01C,
        ADDR_NONCE_0   = 12'h024,
        ADDR_NONCE_1   = 12'h028,
        ADDR_NONCE_2   = 12'h02C,
        ADDR_NONCE_3   = 12'h030,
        ADDR_PTEXT_0   = 12'h034,
        ADDR_PTEXT_1   = 12'h038,
        ADDR_DATA_LEN  = 12'h03C,   // Changed
        ADDR_CTEXT_0   = 12'h040,
        ADDR_CTEXT_1   = 12'h044,
        ADDR_TAG_0     = 12'h048,
        ADDR_TAG_1     = 12'h04C,
        ADDR_TAG_2     = 12'h050,
        ADDR_TAG_3     = 12'h054,
        ADDR_DMA_SRC   = 12'h100,
        ADDR_DMA_DST   = 12'h104,
        ADDR_DMA_LEN   = 12'h108,
        ADDR_DMA_BURST = 12'h114,
        // New registers for AEAD and watchdog
        ADDR_AD_ADDR    = 12'h120,
        ADDR_AD_LEN     = 12'h124,
        ADDR_TAG_IN_0   = 12'h128,
        ADDR_TAG_IN_1   = 12'h12C,
        ADDR_TAG_IN_2   = 12'h130,
        ADDR_TAG_IN_3   = 12'h134,
        ADDR_WDT_CFG    = 12'h138,
        ADDR_WDT_CTRL   = 12'h13C,
        // DMA ERR ADDR (v2.5, read-only)
        ADDR_DMA_ERR_ADDR = 12'h11C,
        // Second DMA channel registers
        ADDR_DMA1_SRC   = 12'h140,
        ADDR_DMA1_DST   = 12'h144,
        ADDR_DMA1_LEN   = 12'h148,
        ADDR_DMA1_BURST = 12'h14C,
        ADDR_ATU_BASE   = 12'h150,
        ADDR_ATU_WINDOW = 12'h154,
        ADDR_DMA_COH_CTRL = 12'h158,
        // P1 FIX: CPU-direct AD payload registers (up to 128-bit = 16 bytes)
        // Nằm sau TAG_3 (0x054), không xung đột với bất kỳ offset nào khác
        ADDR_AD_DATA_0  = 12'h058,
        ADDR_AD_DATA_1  = 12'h05C,
        ADDR_AD_DATA_2  = 12'h060,
        ADDR_AD_DATA_3  = 12'h064,
        // CPU-direct upper half of the NIST AEAD128 rate block.
        // Existing software using PTEXT_0/1 remains ABI-compatible.
        ADDR_PTEXT_2    = 12'h068,
        ADDR_PTEXT_3    = 12'h06C;

    localparam [11:0]
        // CPU-direct ciphertext upper/lower second half of a 128-bit block.
        // Kept outside the legacy contiguous result area for ABI compatibility.
        ADDR_CTEXT_2   = 12'h070,
        ADDR_CTEXT_3   = 12'h074;

    // =========================================================================
    // Write FSM states
    // =========================================================================
    localparam [1:0]
        WR_IDLE = 2'b00,
        WR_DATA = 2'b01,
        WR_RESP = 2'b10,
        WR_DONE = 2'b11;

    reg [1:0] wr_state;

    // =========================================================================
    // Read FSM states
    // =========================================================================
    localparam [1:0]
        RD_IDLE  = 2'b00,
        RD_VALID = 2'b01;

    reg [1:0] rd_state;

    // =========================================================================
    // Write channel pipeline registers
    // =========================================================================
    reg [11:0]         wr_addr_lat;
    reg [ID_WIDTH-1:0] wr_id_lat;
    reg [31:0]         wr_data_lat;
    reg [3:0]          wr_strb_lat;
    reg [7:0]          wr_len_lat;
    reg [7:0]          wr_beat_cnt;
    reg [1:0]          wr_burst_lat;
    reg                wr_protocol_error;
    reg                wr_wlast_lat;  // [FIX-WLAST] latch WLAST khi pre-latch W

    // module-level decode wires (combinational, FIX-BLKSEQ: was blocking reg in seq block)
    wire [31:0] wr_exec_data;
    wire [3:0]  wr_exec_strb;
    // Combinational mux: select bus data (case B) or latched data (case A)
    assign wr_exec_data = (S_AXI_WVALID && S_AXI_WREADY) ? S_AXI_WDATA : wr_data_lat;
    assign wr_exec_strb = (S_AXI_WVALID && S_AXI_WREADY) ? S_AXI_WSTRB : wr_strb_lat;
    wire wr_expected_last = (wr_beat_cnt == wr_len_lat);
    // AXI permits W to arrive before AW.  The slave keeps one pre-address
    // single-beat payload and consumes it once the address is available.
    wire wr_beat_from_latch = !S_AXI_WREADY && wr_wlast_lat;
    wire wr_beat_fire = (S_AXI_WVALID && S_AXI_WREADY) || wr_beat_from_latch;
    wire wr_beat_last = (S_AXI_WVALID && S_AXI_WREADY) ? S_AXI_WLAST : wr_wlast_lat;

    // =========================================================================
    // Read channel pipeline registers
    // =========================================================================
    /* verilator lint_off UNUSEDSIGNAL */
    reg [11:0]           rd_addr_lat;  // latched but read via rd_data_lat
    /* verilator lint_on UNUSEDSIGNAL */
    reg [ID_WIDTH-1:0]   rd_id_lat;
    reg [DATA_WIDTH-1:0] rd_data_lat;
    reg [7:0]            rd_len_lat;   // FIX-BUG1: burst length latch
    reg [7:0]            rd_beat_cnt;  // FIX-BUG1: beat counter
    reg                  rd_protocol_error;

    // =========================================================================
    // Storage registers
    // =========================================================================
    reg        reg_context_sel;
    reg        reg_context_active;
    reg        reg_context_active_valid;
    reg [1:0]  reg_mode [0:1];
    reg [2:0]  reg_irq_en;
    reg        reg_dma_en;
    reg [6:0]  reg_data_len [0:1];   // FIX-BUG2: số byte thực của PT

    // H3 context banks for core-facing state
    reg [31:0] reg_key_0   [0:1], reg_key_1   [0:1], reg_key_2   [0:1], reg_key_3   [0:1];
    reg [31:0] reg_nonce_0 [0:1], reg_nonce_1 [0:1], reg_nonce_2 [0:1], reg_nonce_3 [0:1];
    reg [31:0] reg_ptext_0 [0:1], reg_ptext_1 [0:1];
    reg [31:0] reg_ptext_2 [0:1], reg_ptext_3 [0:1];
    reg [31:0] reg_ctext_0 [0:1], reg_ctext_1 [0:1];
    reg [31:0] reg_ctext_2 [0:1], reg_ctext_3 [0:1];
    // CPU-direct decrypt is fail-closed: keep the candidate plaintext here
    // until the final tag comparison completes.
    reg [31:0] reg_plain_pending_0 [0:1], reg_plain_pending_1 [0:1];
    reg [31:0] reg_plain_pending_2 [0:1], reg_plain_pending_3 [0:1];
    reg [31:0] reg_tag_0   [0:1], reg_tag_1   [0:1], reg_tag_2   [0:1], reg_tag_3   [0:1];
    reg [31:0] reg_ad_addr [0:1], reg_ad_len  [0:1];
    reg [31:0] reg_tag_in_0[0:1], reg_tag_in_1[0:1], reg_tag_in_2[0:1], reg_tag_in_3[0:1];
    // Watchdog configuration
    reg [31:0] reg_wdt_cfg;
    reg        reg_wdt_ctrl;
    // Second DMA channel registers
    reg [31:0] reg_dma1_src, reg_dma1_dst, reg_dma1_len;
    reg [7:0]  reg_dma1_burst_len;
    reg [31:0] reg_atu_base, reg_atu_window;
    reg [1:0]  reg_dma_coh_ctrl;
    // Existing DMA registers
    reg [31:0] reg_dma_src, reg_dma_dst, reg_dma_len;
    reg [7:0]  reg_dma_burst_len;
    reg [31:0] reg_ad_data_0[0:1], reg_ad_data_1[0:1], reg_ad_data_2[0:1], reg_ad_data_3[0:1];
    // Transaction snapshot for the core-facing configuration.  Once a
    // transaction owns a context, these registers isolate the deep ASCON
    // datapath from the high-fanout context-bank select muxes in the AXI
    // slave.  Software can still prepare the inactive bank while an
    // operation runs; the active operation sees one immutable image.
    reg [127:0] core_key_snapshot;
    reg [127:0] core_nonce_snapshot;
    reg [127:0] core_data_snapshot;
    reg [6:0]   core_data_len_snapshot;
    reg         core_enc_dec_snapshot;
    reg [31:0]  core_ad_len_snapshot;
    reg [31:0]  core_ad_data_0_snapshot, core_ad_data_1_snapshot;
    reg [31:0]  core_ad_data_2_snapshot, core_ad_data_3_snapshot;
    reg [31:0]  core_tag_in_0_snapshot, core_tag_in_1_snapshot;
    reg [31:0]  core_tag_in_2_snapshot, core_tag_in_3_snapshot;
    // DMA error address capture (v2.5, read-only mirror)
    reg [31:0] reg_dma_err_addr;

    reg        status_done,  status_dma_done;
    reg        status_error, status_dma_error;
    reg        status_tag_mismatch; // TAG_MISMATCH sticky bit (decrypt mode)
    reg        status_timeout;      // v2.5: WDT timeout sticky bit
    reg        status_rd_error;     // v2.5: DMA read error sticky
    reg        status_wr_error;     // v2.5: DMA write error sticky
    reg        status_fifo_ov;      // v2.5: DMA FIFO overflow sticky
    // Fixed NIST AEAD128 boot self-test state. CPU starts this through CTRL[4].
    reg        kat_pending_start;
    reg        kat_active;
    reg [2:0]  kat_start_delay;
    reg        kat_compare_pending;
    reg        status_kat_pass;
    reg        status_kat_fail;
    // Once a transaction is launched, keep every core-facing mux on the
    // latched bank until the completion boundary.  Using core_busy alone is
    // fragile because the core deasserts busy while its final data/tag/done
    // pulses are being observed by this register block.
    wire       core_context_sel = reg_context_active_valid
                                ? reg_context_active
                                : reg_context_sel;

    // =========================================================================
    // Byte-enable helper
    // =========================================================================
    function automatic [31:0] apply_strb;
        input [31:0] old_val, new_val;
        input [3:0]  strb;
        begin
            apply_strb[31:24] = strb[3] ? new_val[31:24] : old_val[31:24];
            apply_strb[23:16] = strb[2] ? new_val[23:16] : old_val[23:16];
            apply_strb[15: 8] = strb[1] ? new_val[15: 8] : old_val[15: 8];
            apply_strb[ 7: 0] = strb[0] ? new_val[ 7: 0] : old_val[ 7: 0];
        end
    endfunction

    // =========================================================================
    // Register read mux
    // =========================================================================
    wire [31:0] status_word = {
        19'h0,
        status_kat_fail,     // [12] fixed NIST KAT failed
        status_kat_pass,     // [11] fixed NIST KAT passed
        status_fifo_ov,      // [10] FIFO overflow
        status_wr_error,     // [9]  DMA write error
        status_rd_error,     // [8]  DMA read error
        status_timeout,      // [7]  WDT timeout
        status_tag_mismatch, // [6]  TAG_MISMATCH (decrypt only)
        status_dma_error,    // [5]  DMA aggregate error
        status_error,        // [4]  Core error
        status_dma_done,     // [3]
        dma_busy,            // [2]
        status_done,         // [1]
        core_busy            // [0]
    };

    function automatic [31:0] reg_read_mux;
        input [11:0] addr;
        begin
            case (addr)
                ADDR_CTRL:     reg_read_mux = {29'h0, reg_dma_en, 1'b0, 1'b0};
                ADDR_STATUS:   reg_read_mux = status_word;
                ADDR_CONTEXT_SEL: reg_read_mux = {31'h0, reg_context_sel};
                ADDR_MODE:     reg_read_mux = {30'h0, reg_mode[reg_context_sel]};
                ADDR_IRQ_EN:   reg_read_mux = {29'h0, reg_irq_en};
                ADDR_DATA_LEN: reg_read_mux = {25'h0, reg_data_len[reg_context_sel]};   // FIX-BUG2
                // Production software can provision a key but cannot recover it.
                ADDR_KEY_0,
                ADDR_KEY_1,
                ADDR_KEY_2,
                ADDR_KEY_3:    reg_read_mux = 32'h0;
                ADDR_NONCE_0:  reg_read_mux = reg_nonce_0[reg_context_sel];
                ADDR_NONCE_1:  reg_read_mux = reg_nonce_1[reg_context_sel];
                ADDR_NONCE_2:  reg_read_mux = reg_nonce_2[reg_context_sel];
                ADDR_NONCE_3:  reg_read_mux = reg_nonce_3[reg_context_sel];
                ADDR_PTEXT_0:  reg_read_mux = reg_ptext_0[reg_context_sel];
                ADDR_PTEXT_1:  reg_read_mux = reg_ptext_1[reg_context_sel];
                ADDR_PTEXT_2:  reg_read_mux = reg_ptext_2[reg_context_sel];
                ADDR_PTEXT_3:  reg_read_mux = reg_ptext_3[reg_context_sel];
                ADDR_CTEXT_0:  reg_read_mux = reg_ctext_0[reg_context_sel];
                ADDR_CTEXT_1:  reg_read_mux = reg_ctext_1[reg_context_sel];
                ADDR_CTEXT_2:  reg_read_mux = reg_ctext_2[reg_context_sel];
                ADDR_CTEXT_3:  reg_read_mux = reg_ctext_3[reg_context_sel];
                ADDR_TAG_0:    reg_read_mux = reg_tag_0[reg_context_sel];
                ADDR_TAG_1:    reg_read_mux = reg_tag_1[reg_context_sel];
                ADDR_TAG_2:    reg_read_mux = reg_tag_2[reg_context_sel];
                ADDR_TAG_3:    reg_read_mux = reg_tag_3[reg_context_sel];
                ADDR_DMA_SRC:    reg_read_mux = reg_dma_src;
                ADDR_DMA_DST:    reg_read_mux = reg_dma_dst;
                ADDR_DMA_LEN:    reg_read_mux = reg_dma_len;
                ADDR_DMA_BURST:  reg_read_mux = {24'h0, reg_dma_burst_len};
                // DMA error address (v2.5, read-only)
                ADDR_DMA_ERR_ADDR: reg_read_mux = reg_dma_err_addr;
                // AEAD registers — readable so firmware can verify writes
                ADDR_AD_ADDR:    reg_read_mux = reg_ad_addr[reg_context_sel];
                ADDR_AD_LEN:     reg_read_mux = reg_ad_len[reg_context_sel];
                ADDR_TAG_IN_0:   reg_read_mux = reg_tag_in_0[reg_context_sel];
                ADDR_TAG_IN_1:   reg_read_mux = reg_tag_in_1[reg_context_sel];
                ADDR_TAG_IN_2:   reg_read_mux = reg_tag_in_2[reg_context_sel];
                ADDR_TAG_IN_3:   reg_read_mux = reg_tag_in_3[reg_context_sel];
                // P1 FIX: AD payload read-back
                ADDR_AD_DATA_0:  reg_read_mux = reg_ad_data_0[reg_context_sel];
                ADDR_AD_DATA_1:  reg_read_mux = reg_ad_data_1[reg_context_sel];
                ADDR_AD_DATA_2:  reg_read_mux = reg_ad_data_2[reg_context_sel];
                ADDR_AD_DATA_3:  reg_read_mux = reg_ad_data_3[reg_context_sel];
                // Watchdog
                ADDR_WDT_CFG:    reg_read_mux = reg_wdt_cfg;
                ADDR_WDT_CTRL:   reg_read_mux = {31'h0, reg_wdt_ctrl};
                // DMA channel 1
                ADDR_DMA1_SRC:   reg_read_mux = reg_dma1_src;
                ADDR_DMA1_DST:   reg_read_mux = reg_dma1_dst;
                ADDR_DMA1_LEN:   reg_read_mux = reg_dma1_len;
                ADDR_DMA1_BURST: reg_read_mux = {24'h0, reg_dma1_burst_len};
                ADDR_ATU_BASE:   reg_read_mux = reg_atu_base;
                ADDR_ATU_WINDOW: reg_read_mux = reg_atu_window;
                ADDR_DMA_COH_CTRL: reg_read_mux = {30'h0, reg_dma_coh_ctrl};
                default:         reg_read_mux = 32'h0;
            endcase
        end
    endfunction

    // =========================================================================
    // WRITE CHANNEL FSM  (FIX-BUG1: AXI4-Full burst support)
    //
    // Burst model: slave hỗ trợ INCR và FIXED burst.
    // Với register-mapped IP, tất cả beat trong burst đều ghi vào cùng
    // địa chỉ wr_addr_lat (simplified). Decode chỉ khi WLAST=1.
    // =========================================================================
    // This bank directly configures the inferred DMA FIFOs.  FPGA RAMB
    // controls require reset assertion to be synchronous with clk.
`ifdef FPGA_SYNC_RESET
    always @(posedge clk) begin
`else
    always @(posedge clk or negedge rst_n) begin
`endif
        if (!rst_n) begin
            wr_state      <= WR_IDLE;
            S_AXI_AWREADY <= 1'b1;
            S_AXI_WREADY  <= 1'b1;
            S_AXI_BVALID  <= 1'b0;
            S_AXI_BRESP   <= 2'b00;
            S_AXI_BID     <= {ID_WIDTH{1'b0}};
            wr_addr_lat   <= 12'h0;
            wr_id_lat     <= {ID_WIDTH{1'b0}};
            wr_data_lat   <= 32'h0;
            wr_strb_lat   <= 4'h0;
            wr_len_lat    <= 8'h0;
            wr_beat_cnt   <= 8'h0;
            wr_burst_lat  <= 2'b01;
            wr_protocol_error <= 1'b0;
            wr_wlast_lat  <= 1'b0;
            // Storage registers
            reg_context_sel <= 1'b0;
            reg_context_active <= 1'b0;
            reg_context_active_valid <= 1'b0;
            reg_irq_en    <= 3'h0;
            reg_dma_en    <= 1'b0;
            reg_mode[0]      <= 2'h0; reg_mode[1]      <= 2'h0;
            reg_data_len[0]  <= 7'd8; reg_data_len[1]  <= 7'd8;   // default 8 bytes
            reg_key_0[0]     <= 32'h0; reg_key_0[1]     <= 32'h0;
            reg_key_1[0]     <= 32'h0; reg_key_1[1]     <= 32'h0;
            reg_key_2[0]     <= 32'h0; reg_key_2[1]     <= 32'h0;
            reg_key_3[0]     <= 32'h0; reg_key_3[1]     <= 32'h0;
            reg_nonce_0[0]   <= 32'h0; reg_nonce_0[1]   <= 32'h0;
            reg_nonce_1[0]   <= 32'h0; reg_nonce_1[1]   <= 32'h0;
            reg_nonce_2[0]   <= 32'h0; reg_nonce_2[1]   <= 32'h0;
            reg_nonce_3[0]   <= 32'h0; reg_nonce_3[1]   <= 32'h0;
            reg_ptext_0[0]   <= 32'h0; reg_ptext_0[1]   <= 32'h0;
            reg_ptext_1[0]   <= 32'h0; reg_ptext_1[1]   <= 32'h0;
            reg_ptext_2[0]   <= 32'h0; reg_ptext_2[1]   <= 32'h0;
            reg_ptext_3[0]   <= 32'h0; reg_ptext_3[1]   <= 32'h0;
            reg_ad_addr[0]   <= 32'h0; reg_ad_addr[1]   <= 32'h0;
            reg_ad_len[0]    <= 32'h0; reg_ad_len[1]    <= 32'h0;
            reg_tag_in_0[0]  <= 32'h0; reg_tag_in_0[1]  <= 32'h0;
            reg_tag_in_1[0]  <= 32'h0; reg_tag_in_1[1]  <= 32'h0;
            reg_tag_in_2[0]  <= 32'h0; reg_tag_in_2[1]  <= 32'h0;
            reg_tag_in_3[0]  <= 32'h0; reg_tag_in_3[1]  <= 32'h0;
            reg_ad_data_0[0] <= 32'h0; reg_ad_data_0[1] <= 32'h0;
            reg_ad_data_1[0] <= 32'h0; reg_ad_data_1[1] <= 32'h0;
            reg_ad_data_2[0] <= 32'h0; reg_ad_data_2[1] <= 32'h0;
            reg_ad_data_3[0] <= 32'h0; reg_ad_data_3[1] <= 32'h0;
            core_key_snapshot      <= 128'h0;
            core_nonce_snapshot    <= 128'h0;
            core_data_snapshot     <= 128'h0;
            core_data_len_snapshot <= 7'd0;
            core_enc_dec_snapshot  <= 1'b0;
            core_ad_len_snapshot   <= 32'h0;
            core_ad_data_0_snapshot <= 32'h0; core_ad_data_1_snapshot <= 32'h0;
            core_ad_data_2_snapshot <= 32'h0; core_ad_data_3_snapshot <= 32'h0;
            core_tag_in_0_snapshot <= 32'h0; core_tag_in_1_snapshot <= 32'h0;
            core_tag_in_2_snapshot <= 32'h0; core_tag_in_3_snapshot <= 32'h0;
            reg_dma_src   <= 32'h0;
            reg_dma_dst   <= 32'h0;
            reg_dma_len   <= 32'd8;
            reg_dma_burst_len <= 8'h0;
            reg_wdt_cfg   <= 32'h0;
            reg_wdt_ctrl  <= 1'b0;
            reg_dma1_src  <= 32'h0;
            reg_dma1_dst  <= 32'h0;
            reg_dma1_len  <= 32'h0;
            reg_dma1_burst_len <= 8'h0;
            reg_atu_base  <= 32'h0000_0000;
            reg_atu_window<= 32'h0000_0000;
            reg_dma_coh_ctrl <= 2'b00;
            core_start    <= 1'b0;
            core_soft_rst <= 1'b0;
            dma_start     <= 1'b0;
            dma_soft_rst  <= 1'b0;
            kat_pending_start <= 1'b0;
            kat_active        <= 1'b0;
            kat_start_delay   <= 3'd0;
        end else begin
            // Default: deassert 1-cycle control pulses every cycle
            core_start    <= 1'b0;
            core_soft_rst <= 1'b0;
            dma_start     <= 1'b0;
            dma_soft_rst  <= 1'b0;

            // CTRL.KAT_START configures the vector in one AXI transaction.
            // Give the register bank four full fabric cycles to settle before
            // issuing the core pulse. This explicit boundary is important for
            // physical FPGA bring-up, where the core is in another deep RTL
            // hierarchy rather than a zero-delay simulation abstraction.
            if (kat_pending_start && !core_busy) begin
                if (kat_start_delay != 3'd0) begin
                    kat_start_delay <= kat_start_delay - 3'd1;
                end else begin
                    core_start        <= 1'b1;
                    kat_pending_start <= 1'b0;
                    core_key_snapshot      <= {reg_key_0[0], reg_key_1[0], reg_key_2[0], reg_key_3[0]};
                    core_nonce_snapshot    <= {reg_nonce_0[0], reg_nonce_1[0], reg_nonce_2[0], reg_nonce_3[0]};
                    core_data_snapshot     <= {reg_ptext_0[0], reg_ptext_1[0], reg_ptext_2[0], reg_ptext_3[0]};
                    core_data_len_snapshot <= reg_data_len[0];
                    core_enc_dec_snapshot  <= reg_mode[0][1];
                    core_ad_len_snapshot   <= reg_ad_len[0];
                    core_ad_data_0_snapshot <= reg_ad_data_0[0]; core_ad_data_1_snapshot <= reg_ad_data_1[0];
                    core_ad_data_2_snapshot <= reg_ad_data_2[0]; core_ad_data_3_snapshot <= reg_ad_data_3[0];
                    core_tag_in_0_snapshot <= reg_tag_in_0[0]; core_tag_in_1_snapshot <= reg_tag_in_1[0];
                    core_tag_in_2_snapshot <= reg_tag_in_2[0]; core_tag_in_3_snapshot <= reg_tag_in_3[0];
                end
            end
            if (core_done && kat_active) begin
                kat_active <= 1'b0;
            end
            if (core_done || dma_done)
                reg_context_active_valid <= 1'b0;

            // [BUG3-FIX] Clear reg_dma_en on soft_rst (moved here from status block
            // to avoid multiple-driver conflict on reg_dma_en).
            if (core_soft_rst)
                reg_dma_en <= 1'b0;

            case (wr_state)

                // ── WR_IDLE ──────────────────────────────────────────────────
                // Accept AW. Pre-latch W nếu đến cùng cycle (AXI4 chuẩn).
                // WREADY=1 tại đây (từ reset hoặc sau WR_DONE).
                WR_IDLE: begin
                    // Pre-latch W nếu valid trước hoặc cùng lúc AW
                    if (S_AXI_WVALID && S_AXI_WREADY) begin
                        wr_data_lat  <= S_AXI_WDATA;
                        wr_strb_lat  <= S_AXI_WSTRB;
                        wr_wlast_lat <= S_AXI_WLAST;  // [FIX-WLAST]
                        S_AXI_WREADY <= 1'b0;   // đã latch W, không nhận thêm
                    end
                    if (S_AXI_AWVALID && S_AXI_AWREADY) begin
                        wr_addr_lat   <= S_AXI_AWADDR[11:0];
                        wr_id_lat     <= S_AXI_AWID;
                        wr_len_lat    <= S_AXI_AWLEN;
                        wr_beat_cnt   <= 8'h0;
                        wr_burst_lat  <= S_AXI_AWBURST;
                        wr_protocol_error <= (S_AXI_AWADDR[1:0] != 2'b00) ||
                                             (S_AXI_AWSIZE != 3'b010) ||
                                             ((S_AXI_AWBURST != 2'b01) && (S_AXI_AWBURST != 2'b00));
                        S_AXI_AWREADY <= 1'b0;
                        // Do not discard a legal single W beat accepted before
                        // AW.  Otherwise open W for the addressed transfer.
                        if (!(S_AXI_WVALID && S_AXI_WREADY) && !wr_wlast_lat)
                            S_AXI_WREADY <= 1'b1;
                        wr_state      <= WR_DATA;
                    end
                end

                // ── WR_DATA ──────────────────────────────────────────────────
                // [FIX-INCR-BURST] Hỗ trợ INCR burst từ CPU memcpy (nạp Key/Nonce).
                // Mỗi beat WVALID ghi vào wr_addr_lat, sau đó tăng địa chỉ +4 byte.
                // Chỉ chuyển sang WR_RESP khi WLAST=1 (beat cuối của burst).
                // Pre-latch path (WREADY=0, wr_wlast_lat=1): đường A như cũ.
                WR_DATA: begin
                    if (wr_beat_fire) begin

                        // Decode only AXI-legal beats.  A malformed transfer
                        // still drains through WLAST and receives SLVERR.
                        if (!wr_protocol_error && (wr_beat_last == wr_expected_last)) begin
                        case (wr_addr_lat)
                            ADDR_CTRL: begin
`ifdef DEBUG_ASCON_REG_TRACE
                                $display("[%0t] [ASCON-REG] CTRL write data=%08h strb=%04b core_busy=%0b dma_busy=%0b",
                                         $time, wr_exec_data, wr_exec_strb, core_busy, dma_busy);
`endif
                                if (wr_exec_strb[0]) begin
                                    if (wr_exec_data[1]) begin
                                        core_soft_rst <= 1'b1;
                                        dma_soft_rst  <= 1'b1;
                                        reg_context_active <= 1'b0;
                                        reg_context_active_valid <= 1'b0;
                                    end
                                    if (wr_exec_data[3]) begin
                                        // ZEROIZE (v2.5): xóa tất cả sensitive registers
                                        reg_key_0[0]   <= 32'h0; reg_key_0[1]   <= 32'h0;
                                        reg_key_1[0]   <= 32'h0; reg_key_1[1]   <= 32'h0;
                                        reg_key_2[0]   <= 32'h0; reg_key_2[1]   <= 32'h0;
                                        reg_key_3[0]   <= 32'h0; reg_key_3[1]   <= 32'h0;
                                        reg_nonce_0[0] <= 32'h0; reg_nonce_0[1] <= 32'h0;
                                        reg_nonce_1[0] <= 32'h0; reg_nonce_1[1] <= 32'h0;
                                        reg_nonce_2[0] <= 32'h0; reg_nonce_2[1] <= 32'h0;
                                        reg_nonce_3[0] <= 32'h0; reg_nonce_3[1] <= 32'h0;
                                        reg_ptext_0[0] <= 32'h0; reg_ptext_0[1] <= 32'h0;
                                        reg_ptext_1[0] <= 32'h0; reg_ptext_1[1] <= 32'h0;
                                        reg_ptext_2[0] <= 32'h0; reg_ptext_2[1] <= 32'h0;
                                        reg_ptext_3[0] <= 32'h0; reg_ptext_3[1] <= 32'h0;
                                        reg_ad_data_0[0] <= 32'h0; reg_ad_data_0[1] <= 32'h0;
                                        reg_ad_data_1[0] <= 32'h0; reg_ad_data_1[1] <= 32'h0;
                                        reg_ad_data_2[0] <= 32'h0; reg_ad_data_2[1] <= 32'h0;
                                        reg_ad_data_3[0] <= 32'h0; reg_ad_data_3[1] <= 32'h0;
                                        reg_tag_in_0[0] <= 32'h0; reg_tag_in_0[1] <= 32'h0;
                                        reg_tag_in_1[0] <= 32'h0; reg_tag_in_1[1] <= 32'h0;
                                        reg_tag_in_2[0] <= 32'h0; reg_tag_in_2[1] <= 32'h0;
                                        reg_tag_in_3[0] <= 32'h0; reg_tag_in_3[1] <= 32'h0;
                                        reg_ad_addr[0] <= 32'h0; reg_ad_addr[1] <= 32'h0;
                                        reg_ad_len[0]  <= 32'h0; reg_ad_len[1]  <= 32'h0;
                                        reg_mode[0]    <= 2'h0; reg_mode[1]    <= 2'h0;
                                        reg_data_len[0] <= 7'd8; reg_data_len[1] <= 7'd8;
                                        // ZEROIZE is an abort boundary: no in-flight core
                                        // or DMA state may continue using the cleared bank.
                                        core_soft_rst <= 1'b1;
                                        dma_soft_rst  <= 1'b1;
                                        reg_dma_en <= 1'b0;
                                        reg_context_active <= 1'b0;
                                        reg_context_active_valid <= 1'b0;
                                    end
                                    if (wr_exec_data[4] && !core_busy && !dma_busy) begin
                                        // NIST Ascon-AEAD128 smoke vector, no AD, 16 B PT.
                                        // This is deliberately register-local: boot firmware
                                        // performs one command rather than a fragile sequence
                                        // of many MMIO writes before proving the accelerator.
                                        reg_context_sel    <= 1'b0;
                                        reg_context_active <= 1'b0;
                                        reg_context_active_valid <= 1'b1;
                                        reg_dma_en         <= 1'b0;
                                        reg_mode[0]        <= 2'b00;
                                        reg_data_len[0]    <= 7'd16;
                                        reg_key_0[0]       <= 32'h00010203;
                                        reg_key_1[0]       <= 32'h04050607;
                                        reg_key_2[0]       <= 32'h08090A0B;
                                        reg_key_3[0]       <= 32'h0C0D0E0F;
                                        reg_nonce_0[0]     <= 32'h10111213;
                                        reg_nonce_1[0]     <= 32'h14151617;
                                        reg_nonce_2[0]     <= 32'h18191A1B;
                                        reg_nonce_3[0]     <= 32'h1C1D1E1F;
                                        reg_ptext_0[0]     <= 32'h00010203;
                                        reg_ptext_1[0]     <= 32'h04050607;
                                        reg_ptext_2[0]     <= 32'h08090A0B;
                                        reg_ptext_3[0]     <= 32'h0C0D0E0F;
                                        reg_ad_len[0]      <= 32'h0;
                                        kat_pending_start   <= 1'b1;
                                        kat_active          <= 1'b1;
                                        kat_start_delay     <= 3'd4;
                                    end
                                    if (wr_exec_data[0]) begin
                                        // Sử dụng trực tiếp bit 2 của dữ liệu đang ghi để quyết định start core hay dma
                                        if (!core_busy && !wr_exec_data[2]) begin
                                            core_start <= 1'b1;
                                            reg_context_active <= reg_context_sel;
                                            reg_context_active_valid <= 1'b1;
                                            core_key_snapshot      <= {reg_key_0[reg_context_sel], reg_key_1[reg_context_sel], reg_key_2[reg_context_sel], reg_key_3[reg_context_sel]};
                                            core_nonce_snapshot    <= {reg_nonce_0[reg_context_sel], reg_nonce_1[reg_context_sel], reg_nonce_2[reg_context_sel], reg_nonce_3[reg_context_sel]};
                                            core_data_snapshot     <= {reg_ptext_0[reg_context_sel], reg_ptext_1[reg_context_sel], reg_ptext_2[reg_context_sel], reg_ptext_3[reg_context_sel]};
                                            core_data_len_snapshot <= reg_data_len[reg_context_sel];
                                            core_enc_dec_snapshot  <= reg_mode[reg_context_sel][1];
                                            core_ad_len_snapshot   <= reg_ad_len[reg_context_sel];
                                            core_ad_data_0_snapshot <= reg_ad_data_0[reg_context_sel]; core_ad_data_1_snapshot <= reg_ad_data_1[reg_context_sel];
                                            core_ad_data_2_snapshot <= reg_ad_data_2[reg_context_sel]; core_ad_data_3_snapshot <= reg_ad_data_3[reg_context_sel];
                                            core_tag_in_0_snapshot <= reg_tag_in_0[reg_context_sel]; core_tag_in_1_snapshot <= reg_tag_in_1[reg_context_sel];
                                            core_tag_in_2_snapshot <= reg_tag_in_2[reg_context_sel]; core_tag_in_3_snapshot <= reg_tag_in_3[reg_context_sel];
                                        end
                                        
                                        if (wr_exec_data[2] && !dma_busy) begin
                                            dma_start <= 1'b1;
                                            reg_context_active <= reg_context_sel;
                                            reg_context_active_valid <= 1'b1;
                                            core_key_snapshot      <= {reg_key_0[reg_context_sel], reg_key_1[reg_context_sel], reg_key_2[reg_context_sel], reg_key_3[reg_context_sel]};
                                            core_nonce_snapshot    <= {reg_nonce_0[reg_context_sel], reg_nonce_1[reg_context_sel], reg_nonce_2[reg_context_sel], reg_nonce_3[reg_context_sel]};
                                            core_data_snapshot     <= {reg_ptext_0[reg_context_sel], reg_ptext_1[reg_context_sel], reg_ptext_2[reg_context_sel], reg_ptext_3[reg_context_sel]};
                                            core_data_len_snapshot <= reg_data_len[reg_context_sel];
                                            core_enc_dec_snapshot  <= reg_mode[reg_context_sel][1];
                                            core_ad_len_snapshot   <= reg_ad_len[reg_context_sel];
                                            core_ad_data_0_snapshot <= reg_ad_data_0[reg_context_sel]; core_ad_data_1_snapshot <= reg_ad_data_1[reg_context_sel];
                                            core_ad_data_2_snapshot <= reg_ad_data_2[reg_context_sel]; core_ad_data_3_snapshot <= reg_ad_data_3[reg_context_sel];
                                            core_tag_in_0_snapshot <= reg_tag_in_0[reg_context_sel]; core_tag_in_1_snapshot <= reg_tag_in_1[reg_context_sel];
                                            core_tag_in_2_snapshot <= reg_tag_in_2[reg_context_sel]; core_tag_in_3_snapshot <= reg_tag_in_3[reg_context_sel];
                                        end
                                    end
                                    reg_dma_en <= wr_exec_data[2];
                                end
                            end
                            // Keep the existing SoC register offset and direction bit,
                            // but expose exactly one AEAD variant to software.
                            ADDR_MODE:     if (wr_exec_strb[0]) reg_mode[reg_context_sel]     <= {wr_exec_data[1], 1'b0};
                            ADDR_CONTEXT_SEL: if (wr_exec_strb[0]) reg_context_sel <= wr_exec_data[0];
                            ADDR_IRQ_EN:   if (wr_exec_strb[0]) reg_irq_en   <= wr_exec_data[2:0];
                            ADDR_DATA_LEN: if (wr_exec_strb[0]) reg_data_len[reg_context_sel] <= wr_exec_data[6:0];
                            // Key & nonce
                            ADDR_KEY_0:    reg_key_0[reg_context_sel]   <= apply_strb(reg_key_0[reg_context_sel],   wr_exec_data, wr_exec_strb);
                            ADDR_KEY_1:    reg_key_1[reg_context_sel]   <= apply_strb(reg_key_1[reg_context_sel],   wr_exec_data, wr_exec_strb);
                            ADDR_KEY_2:    reg_key_2[reg_context_sel]   <= apply_strb(reg_key_2[reg_context_sel],   wr_exec_data, wr_exec_strb);
                            ADDR_KEY_3:    reg_key_3[reg_context_sel]   <= apply_strb(reg_key_3[reg_context_sel],   wr_exec_data, wr_exec_strb);
                            ADDR_NONCE_0:  reg_nonce_0[reg_context_sel] <= apply_strb(reg_nonce_0[reg_context_sel], wr_exec_data, wr_exec_strb);
                            ADDR_NONCE_1:  reg_nonce_1[reg_context_sel] <= apply_strb(reg_nonce_1[reg_context_sel], wr_exec_data, wr_exec_strb);
                            ADDR_NONCE_2:  reg_nonce_2[reg_context_sel] <= apply_strb(reg_nonce_2[reg_context_sel], wr_exec_data, wr_exec_strb);
                            ADDR_NONCE_3:  reg_nonce_3[reg_context_sel] <= apply_strb(reg_nonce_3[reg_context_sel], wr_exec_data, wr_exec_strb);
                            // Plaintext
                            ADDR_PTEXT_0:  reg_ptext_0[reg_context_sel] <= apply_strb(reg_ptext_0[reg_context_sel], wr_exec_data, wr_exec_strb);
                            ADDR_PTEXT_1:  reg_ptext_1[reg_context_sel] <= apply_strb(reg_ptext_1[reg_context_sel], wr_exec_data, wr_exec_strb);
                            ADDR_PTEXT_2:  reg_ptext_2[reg_context_sel] <= apply_strb(reg_ptext_2[reg_context_sel], wr_exec_data, wr_exec_strb);
                            ADDR_PTEXT_3:  reg_ptext_3[reg_context_sel] <= apply_strb(reg_ptext_3[reg_context_sel], wr_exec_data, wr_exec_strb);
                            // Ciphertext registers remain read‑only
                            // DMA channel 0 registers
                            ADDR_DMA_SRC:  reg_dma_src <= apply_strb(reg_dma_src, wr_exec_data, wr_exec_strb);
                            ADDR_DMA_DST:  reg_dma_dst <= apply_strb(reg_dma_dst, wr_exec_data, wr_exec_strb);
                            ADDR_DMA_LEN:  reg_dma_len <= apply_strb(reg_dma_len, wr_exec_data, wr_exec_strb);
                            ADDR_DMA_BURST: begin
                                if (wr_exec_strb[0]) reg_dma_burst_len <= wr_exec_data[7:0];
                            end
                            // New AEAD registers
                            ADDR_AD_ADDR:  reg_ad_addr[reg_context_sel] <= apply_strb(reg_ad_addr[reg_context_sel], wr_exec_data, wr_exec_strb);
                            ADDR_AD_LEN:   reg_ad_len[reg_context_sel]  <= apply_strb(reg_ad_len[reg_context_sel],  wr_exec_data, wr_exec_strb);
                            ADDR_TAG_IN_0: reg_tag_in_0[reg_context_sel] <= apply_strb(reg_tag_in_0[reg_context_sel], wr_exec_data, wr_exec_strb);
                            ADDR_TAG_IN_1: reg_tag_in_1[reg_context_sel] <= apply_strb(reg_tag_in_1[reg_context_sel], wr_exec_data, wr_exec_strb);
                            ADDR_TAG_IN_2: reg_tag_in_2[reg_context_sel] <= apply_strb(reg_tag_in_2[reg_context_sel], wr_exec_data, wr_exec_strb);
                            ADDR_TAG_IN_3: reg_tag_in_3[reg_context_sel] <= apply_strb(reg_tag_in_3[reg_context_sel], wr_exec_data, wr_exec_strb);
                            // P1 FIX: AD payload write
                            ADDR_AD_DATA_0: reg_ad_data_0[reg_context_sel] <= apply_strb(reg_ad_data_0[reg_context_sel], wr_exec_data, wr_exec_strb);
                            ADDR_AD_DATA_1: reg_ad_data_1[reg_context_sel] <= apply_strb(reg_ad_data_1[reg_context_sel], wr_exec_data, wr_exec_strb);
                            ADDR_AD_DATA_2: reg_ad_data_2[reg_context_sel] <= apply_strb(reg_ad_data_2[reg_context_sel], wr_exec_data, wr_exec_strb);
                            ADDR_AD_DATA_3: reg_ad_data_3[reg_context_sel] <= apply_strb(reg_ad_data_3[reg_context_sel], wr_exec_data, wr_exec_strb);
                            // Watchdog registers
                            ADDR_WDT_CFG:  reg_wdt_cfg <= apply_strb(reg_wdt_cfg, wr_exec_data, wr_exec_strb);
                            ADDR_WDT_CTRL: reg_wdt_ctrl <= wr_exec_data[0]; // bit0 = enable/start
                            // Second DMA channel registers
                            ADDR_DMA1_SRC:  reg_dma1_src <= apply_strb(reg_dma1_src, wr_exec_data, wr_exec_strb);
                            ADDR_DMA1_DST:  reg_dma1_dst <= apply_strb(reg_dma1_dst, wr_exec_data, wr_exec_strb);
                            ADDR_DMA1_LEN:  reg_dma1_len <= apply_strb(reg_dma1_len, wr_exec_data, wr_exec_strb);
                            ADDR_DMA1_BURST: begin
                                if (wr_exec_strb[0]) reg_dma1_burst_len <= wr_exec_data[7:0];
                            end
                            ADDR_ATU_BASE:   reg_atu_base <= apply_strb(reg_atu_base, wr_exec_data, wr_exec_strb);
                            ADDR_ATU_WINDOW: reg_atu_window <= apply_strb(reg_atu_window, wr_exec_data, wr_exec_strb);
                            ADDR_DMA_COH_CTRL: begin
                                if (wr_exec_strb[0]) reg_dma_coh_ctrl <= wr_exec_data[1:0];
                            end
                            default: ;
                        endcase
                        end

                        // 2. Xử lý AXI Burst
                        if (wr_beat_last) begin
                            // Beat cuối: phát response
                            S_AXI_BID    <= wr_id_lat;
                            S_AXI_BRESP  <= (wr_protocol_error || !wr_expected_last) ? 2'b10 : 2'b00;
                            S_AXI_BVALID <= 1'b1;
                            S_AXI_WREADY <= 1'b0;
                            wr_state     <= WR_RESP;
                        end else begin
                            // Còn beat tiếp: tăng địa chỉ +4 (32-bit bus = 4 byte/beat)
                            // WHY: CPU memcpy phát INCR burst liên tiếp để nạp Key[127:0]
                            //      (4 word × 4 byte = 16 byte). Không tăng địa chỉ →
                            //      tất cả 4 beat đều ghi vào KEY_0, bỏ mất KEY_1/2/3.
                            if (wr_burst_lat == 2'b01)
                                wr_addr_lat <= wr_addr_lat + 12'h4;
                            wr_beat_cnt <= wr_beat_cnt + 8'h1;
                            if (wr_expected_last)
                                wr_protocol_error <= 1'b1;
                            S_AXI_WREADY <= 1'b1;
                            wr_state     <= WR_DATA;
                        end

                    end
                end

                // ── WR_RESP ───────────────────────────────────────────────────
                // [FIX-BUG-AWREADY] KHÔNG set AWREADY tại đây.
                // Nếu AWREADY=1 trong khi BVALID=1 còn chưa clear (WR_DONE cycle),
                // master có thể handshake AW nhưng WR_DONE không latch → transaction LOST.
                // AWREADY=1 được chuyển sang WR_DONE sau khi BVALID đã clear.
                WR_RESP: begin
                    if (S_AXI_BREADY) begin
                        S_AXI_WREADY  <= 1'b1;
                        wr_state      <= WR_DONE;
                    end
                end

                // ── WR_DONE ───────────────────────────────────────────────────
                // [FIX-BUG-AWREADY] BVALID clear TRƯỚC khi AWREADY=1.
                // Đảm bảo master không thể handshake AW mới trong cycle này
                // vì AWREADY chỉ vừa được set → master sẽ thấy AWREADY=1 ở cycle SAU.
                WR_DONE: begin
                    S_AXI_BVALID  <= 1'b0;
                    S_AXI_AWREADY <= 1'b1;   // [FIX] set sau khi BVALID=0
                    wr_state      <= WR_IDLE;
                end

                default: begin
                    wr_state      <= WR_IDLE;
                    S_AXI_AWREADY <= 1'b1;
                    S_AXI_WREADY  <= 1'b1;
                end
            endcase
        end
    end

    // =========================================================================
    // Status sticky bits + ctext/tag capture + v2.5 new sticky bits
    // =========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            status_done        <= 1'b0; status_dma_done  <= 1'b0;
            status_error       <= 1'b0; status_dma_error <= 1'b0;
            status_tag_mismatch<= 1'b0;
            status_timeout     <= 1'b0;  // v2.5
            status_rd_error    <= 1'b0;  // v2.5
            status_wr_error    <= 1'b0;  // v2.5
            status_fifo_ov     <= 1'b0;  // v2.5
            status_kat_pass    <= 1'b0;
            status_kat_fail    <= 1'b0;
            kat_compare_pending <= 1'b0;
            reg_dma_err_addr   <= 32'h0; // v2.5
            reg_ctext_0[0] <= 32'h0; reg_ctext_0[1] <= 32'h0;
            reg_ctext_1[0] <= 32'h0; reg_ctext_1[1] <= 32'h0;
            reg_ctext_2[0] <= 32'h0; reg_ctext_2[1] <= 32'h0;
            reg_ctext_3[0] <= 32'h0; reg_ctext_3[1] <= 32'h0;
            reg_plain_pending_0[0] <= 32'h0; reg_plain_pending_0[1] <= 32'h0;
            reg_plain_pending_1[0] <= 32'h0; reg_plain_pending_1[1] <= 32'h0;
            reg_plain_pending_2[0] <= 32'h0; reg_plain_pending_2[1] <= 32'h0;
            reg_plain_pending_3[0] <= 32'h0; reg_plain_pending_3[1] <= 32'h0;
            reg_tag_0[0]   <= 32'h0; reg_tag_0[1]   <= 32'h0;
            reg_tag_1[0]   <= 32'h0; reg_tag_1[1]   <= 32'h0;
            reg_tag_2[0]   <= 32'h0; reg_tag_2[1]   <= 32'h0;
            reg_tag_3[0]   <= 32'h0; reg_tag_3[1]   <= 32'h0;
        end else begin
            if (core_soft_rst) begin
                // Reset có ưu tiên cao nhất, xóa tất cả các bit sticky
                status_done        <= 1'b0;
                status_dma_done    <= 1'b0;
                status_error       <= 1'b0;
                status_dma_error   <= 1'b0;
                status_tag_mismatch<= 1'b0;
                status_timeout     <= 1'b0;  // v2.5
                status_rd_error    <= 1'b0;  // v2.5
                status_wr_error    <= 1'b0;  // v2.5
                status_fifo_ov     <= 1'b0;  // v2.5
                status_kat_pass    <= 1'b0;
                status_kat_fail    <= 1'b0;
                kat_compare_pending <= 1'b0;
                reg_ctext_0[0] <= 32'h0; reg_ctext_0[1] <= 32'h0;
                reg_ctext_1[0] <= 32'h0; reg_ctext_1[1] <= 32'h0;
                reg_ctext_2[0] <= 32'h0; reg_ctext_2[1] <= 32'h0;
                reg_ctext_3[0] <= 32'h0; reg_ctext_3[1] <= 32'h0;
                reg_tag_0[0]   <= 32'h0; reg_tag_0[1]   <= 32'h0;
                reg_tag_1[0]   <= 32'h0; reg_tag_1[1]   <= 32'h0;
                reg_tag_2[0]   <= 32'h0; reg_tag_2[1]   <= 32'h0;
                reg_tag_3[0]   <= 32'h0; reg_tag_3[1]   <= 32'h0;
                reg_plain_pending_0[0] <= 32'h0; reg_plain_pending_0[1] <= 32'h0;
                reg_plain_pending_1[0] <= 32'h0; reg_plain_pending_1[1] <= 32'h0;
                reg_plain_pending_2[0] <= 32'h0; reg_plain_pending_2[1] <= 32'h0;
                reg_plain_pending_3[0] <= 32'h0; reg_plain_pending_3[1] <= 32'h0;
            end else begin
                // A new register-direct operation owns a fresh completion
                // boundary.  Without this clear, STATUS.DONE from a prior
                // packet would make polling firmware consume stale output.
                if (core_start) begin
                    status_done         <= 1'b0;
                    status_tag_mismatch <= 1'b0;
                end
                // DMA completion/error bits are sticky for software polling,
                // but a launch must establish a fresh completion boundary.
                if (dma_start) begin
                    status_dma_done     <= 1'b0;
                    status_dma_error    <= 1'b0;
                    status_tag_mismatch <= 1'b0;
                    status_rd_error     <= 1'b0;
                    status_wr_error     <= 1'b0;
                    status_fifo_ov      <= 1'b0;
                end
                if (kat_pending_start) begin
                    status_kat_pass <= 1'b0;
                    status_kat_fail <= 1'b0;
                end

                // Encryption can expose ciphertext immediately.  Candidate
                // plaintext is kept private until core_done/tag_match.
                if (core_data_out_valid) begin
                    if (reg_mode[core_context_sel][1]) begin
                        reg_plain_pending_0[core_context_sel] <= core_data_out[127:96];
                        reg_plain_pending_1[core_context_sel] <= core_data_out[95:64];
                        reg_plain_pending_2[core_context_sel] <= core_data_out[63:32];
                        reg_plain_pending_3[core_context_sel] <= core_data_out[31:0];
                    end else begin
                        reg_ctext_0[core_context_sel] <= core_data_out[127:96];
                        reg_ctext_1[core_context_sel] <= core_data_out[95:64];
                        reg_ctext_2[core_context_sel] <= core_data_out[63:32];
                        reg_ctext_3[core_context_sel] <= core_data_out[31:0];
                    end
                end
                if (core_tag_valid) begin
                    reg_tag_0[core_context_sel] <= core_tag_out[127:96];
                    reg_tag_1[core_context_sel] <= core_tag_out[95:64];
                    reg_tag_2[core_context_sel] <= core_tag_out[63:32];
                    reg_tag_3[core_context_sel] <= core_tag_out[31:0];
                end

                // Latch trạng thái (Sticky Bits) - Chỉ set, không tự động clear
                if (core_done)  status_done      <= 1'b1;
                if (core_done && kat_active)
                    kat_compare_pending <= 1'b1;
                // Compare the captured register values one clock after DONE.
                // data_out_valid/tag_valid can precede DONE, so comparing the
                // live buses on the DONE edge is an unnecessary timing risk.
                if (kat_compare_pending) begin
                    kat_compare_pending <= 1'b0;
                    if ({reg_ctext_0[0], reg_ctext_1[0], reg_ctext_2[0], reg_ctext_3[0]} ==
                            128'hc8e3fece044ce5cac3c8521118b7829b &&
                        {reg_tag_0[0], reg_tag_1[0], reg_tag_2[0], reg_tag_3[0]} ==
                            128'h97ccde364201c1fc0291d9591d27eca0)
                        status_kat_pass <= 1'b1;
                    else
                        status_kat_fail <= 1'b1;
                end
                if (dma_done)   status_dma_done  <= 1'b1;
                if (dma_error)  status_dma_error <= 1'b1;
                // TAG_MISMATCH (decrypt mode only)
                if (core_done && reg_mode[core_context_sel][1] && !core_tag_match)
                    status_tag_mismatch <= 1'b1;
                if (core_done && reg_mode[core_context_sel][1]) begin
                    if (core_tag_match) begin
                        reg_ctext_0[core_context_sel] <= reg_plain_pending_0[core_context_sel];
                        reg_ctext_1[core_context_sel] <= reg_plain_pending_1[core_context_sel];
                        reg_ctext_2[core_context_sel] <= reg_plain_pending_2[core_context_sel];
                        reg_ctext_3[core_context_sel] <= reg_plain_pending_3[core_context_sel];
                    end else begin
                        reg_ctext_0[core_context_sel] <= 32'h0;
                        reg_ctext_1[core_context_sel] <= 32'h0;
                        reg_ctext_2[core_context_sel] <= 32'h0;
                        reg_ctext_3[core_context_sel] <= 32'h0;
                    end
                    reg_plain_pending_0[core_context_sel] <= 32'h0;
                    reg_plain_pending_1[core_context_sel] <= 32'h0;
                    reg_plain_pending_2[core_context_sel] <= 32'h0;
                    reg_plain_pending_3[core_context_sel] <= 32'h0;
                end
                // v2.5: Watchdog timeout sticky
                if (wdt_timeout_i)
                    status_timeout <= 1'b1;
                // v2.5: DMA granular error stickies
                if (dma_rd_error_i) begin
                    status_rd_error  <= 1'b1;
                    reg_dma_err_addr <= dma_err_addr_i;
                end
                if (dma_wr_error_i)
                    status_wr_error  <= 1'b1;
                if (dma_fifo_overflow_i)
                    status_fifo_ov   <= 1'b1;
            end
        end
    end

    // =========================================================================
    // READ CHANNEL FSM  (FIX-BUG1: AXI4-Full burst support)
    //
    // Burst model: phát (ARLEN+1) beat, tất cả cùng dữ liệu từ rd_data_lat
    // (register-read pattern — địa chỉ không increment cho register-mapped IP).
    // RLAST = 1 tại beat cuối.
    // =========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rd_state      <= RD_IDLE;
            S_AXI_ARREADY <= 1'b1;
            S_AXI_RVALID  <= 1'b0;
            S_AXI_RLAST   <= 1'b0;
            S_AXI_RDATA   <= {DATA_WIDTH{1'b0}};
            S_AXI_RRESP   <= 2'b00;
            S_AXI_RID     <= {ID_WIDTH{1'b0}};
            rd_addr_lat   <= 12'h0;
            rd_id_lat     <= {ID_WIDTH{1'b0}};
            rd_data_lat   <= {DATA_WIDTH{1'b0}};
            rd_len_lat    <= 8'h0;
            rd_beat_cnt   <= 8'h0;
            rd_protocol_error <= 1'b0;
        end else begin
            case (rd_state)
                RD_IDLE: begin
                    if (S_AXI_ARVALID && S_AXI_ARREADY) begin
                        rd_addr_lat   <= S_AXI_ARADDR[11:0];
                        rd_id_lat     <= S_AXI_ARID;
                        rd_data_lat   <= reg_read_mux(S_AXI_ARADDR[11:0]);
                        rd_len_lat    <= S_AXI_ARLEN;   // FIX-BUG1
                        rd_beat_cnt   <= 8'h0;
                        rd_protocol_error <= (S_AXI_ARADDR[1:0] != 2'b00) ||
                                             (S_AXI_ARSIZE != 3'b010) ||
                                             ((S_AXI_ARBURST != 2'b01) && (S_AXI_ARBURST != 2'b00));
                        S_AXI_ARREADY <= 1'b0;
                        rd_state      <= RD_VALID;
                    end
                end

                RD_VALID: begin
                    if (!S_AXI_RVALID) begin
                        S_AXI_RVALID <= 1'b1;
                        S_AXI_RDATA  <= rd_protocol_error ? 32'h0 : rd_data_lat;
                        S_AXI_RRESP  <= rd_protocol_error ? 2'b10 : 2'b00;
                        S_AXI_RID    <= rd_id_lat;
                        // FIX-BUG1: set RLAST=1 when this is the last beat
                        S_AXI_RLAST  <= (rd_beat_cnt == rd_len_lat) ? 1'b1 : 1'b0;
`ifdef DEBUG_ASCON_REG_TRACE
                        if (rd_addr_lat == ADDR_STATUS)
                            $display("[%0t] [ASCON-REG] STATUS read data=%08h dma_busy=%0b dma_done_sticky=%0b core_done_sticky=%0b",
                                     $time, rd_data_lat, dma_busy, status_dma_done, status_done);
`endif
                    end else if (S_AXI_RREADY) begin
                        if (rd_beat_cnt == rd_len_lat) begin
                            // Last beat acknowledged
                            S_AXI_RVALID  <= 1'b0;
                            S_AXI_RLAST   <= 1'b0;
                            S_AXI_ARREADY <= 1'b1;
                            rd_state      <= RD_IDLE;
                        end else begin
                            // More beats to send
                            rd_beat_cnt  <= rd_beat_cnt + 8'h1;
                            S_AXI_RDATA  <= rd_data_lat;  // same register data
                            S_AXI_RLAST  <= (rd_beat_cnt + 8'h1 == rd_len_lat) ? 1'b1 : 1'b0;
                        end
                    end
                end

                default: begin
                    rd_state      <= RD_IDLE;
                    S_AXI_ARREADY <= 1'b1;
                    S_AXI_RLAST   <= 1'b0;
                end
            endcase
        end
    end

    // =========================================================================
    // Output wires to ascon_CORE
    // =========================================================================
    // Core inputs are transaction snapshots.  The core only consumes them
    // after a launch, where every field is captured atomically above.  Driving
    // them directly avoids a live context-select mux spanning slave and core
    // placement regions on the high-frequency FPGA build.
    assign core_key      = core_key_snapshot;
    assign core_nonce    = core_nonce_snapshot;
    assign core_data_in  = core_data_snapshot;
    assign core_data_len = core_data_len_snapshot;
    // The software-visible MODE register exposes one canonical profile only:
    // NIST Ascon-AEAD128. Bit 1 selects direction, not an internal core mode.
    // Passing reg_mode[1] through here would select the core's hash IV on
    // decrypt (MODE=2), so keep the internal variant fixed at AEAD128.
    assign core_enc_dec  = core_enc_dec_snapshot;
    assign core_mode     = 2'b00;

    // =========================================================================
    // Output wires to ascon_dma (channel 0)
    // =========================================================================
    assign dma_src_addr = reg_dma_src;
    assign dma_dst_addr = reg_dma_dst;
    assign dma_length   = reg_dma_len;
    assign dma_burst_len= reg_dma_burst_len;
    assign dma_en       = reg_dma_en;
    assign dma_coh_ctrl_o = reg_dma_coh_ctrl;

    // =========================================================================
    // Output wires: AEAD (AD address/length + tag_received)
    // =========================================================================
    assign ad_addr_o   = reg_ad_addr[core_context_sel];
    assign ad_len_o    = core_ad_len_snapshot;
    assign tag_in_o_0  = core_tag_in_0_snapshot;
    assign tag_in_o_1  = core_tag_in_1_snapshot;
    assign tag_in_o_2  = core_tag_in_2_snapshot;
    assign tag_in_o_3  = core_tag_in_3_snapshot;

    // =========================================================================
    // Output wires: Watchdog
    // =========================================================================
    assign wdt_cfg_o   = reg_wdt_cfg;
    assign wdt_ctrl_o  = reg_wdt_ctrl;

    // =========================================================================
    // Output wires: DMA channel 1
    // =========================================================================
    assign dma1_src_addr  = reg_dma1_src;
    assign dma1_dst_addr  = reg_dma1_dst;
    assign dma1_len       = reg_dma1_len;
    assign dma1_burst_len = reg_dma1_burst_len;
    assign dma1_en        = 1'b0;       // reserved: DMA-1 not yet wired to engine
    assign atu_base_o     = reg_atu_base;
    assign atu_window_o   = reg_atu_window;
    assign dma1_start     = 1'b0;
    assign dma1_soft_rst  = 1'b0;

    // =========================================================================
    // P1 FIX: AD payload output wires
    // =========================================================================
    assign ad_data_o_0 = core_ad_data_0_snapshot;
    assign ad_data_o_1 = core_ad_data_1_snapshot;
    assign ad_data_o_2 = core_ad_data_2_snapshot;
    assign ad_data_o_3 = core_ad_data_3_snapshot;

    assign context_id_o = reg_context_sel;

    // =========================================================================
    // Interrupt (v2.5: thêm WDT timeout trigger)
    // =========================================================================
    assign irq = (status_done      & reg_irq_en[0]) |
                 (status_dma_done  & reg_irq_en[1]) |
                 (status_error     & reg_irq_en[2]) |
                 (status_dma_error & reg_irq_en[2]) |
                 (status_timeout   & reg_irq_en[2]);  // WDT timeout triggers error IRQ
    assign status_tag_fail_o = status_tag_mismatch;

endmodule
