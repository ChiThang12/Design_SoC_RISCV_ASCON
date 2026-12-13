`timescale 1ns/1ps

// ============================================================================
// soc_top.v  —  Streamlined Dual-Core Multi-Context ASCON SoC Top-Level
// Package     : H3 Green Secure Edge Gateway
//
// Topology Bus (3 Masters x 6 Slaves):
//   Masters:
//     M0 = ICache (Mux CPU0 / CPU1 ICache)
//     M1 = DCache (Mux CPU0 / CPU1 DCache + MESI Snoop Bus)
//     M2 = ASCON DMA (64b -> 32b width converter)
//   Slaves:
//     S0 = IMEM       (0x0000_0000, 64 KB)
//     S1 = DMEM       (0x1000_0000, 64 KB)
//     S2 = ASCON IP   (0x2000_0000, 4 KB)
//     S3 = SoC Ctrl   (0x3000_0000, 4 KB)
//     S4 = CLINT      (0x4000_0000, 64 KB)
//     S5 = UART       (0x5000_0000, 4 KB)
// ============================================================================


module h3_soc_top #(
    parameter ENABLE_CPU1     = 0,
    parameter USE_ICACHE      = 0,
    parameter DATA_WIDTH      = 32,
    parameter ADDR_WIDTH      = 32,
    parameter ID_WIDTH        = 4,
    parameter IMEM_SIZE       = 65536,  // 64 KB
    parameter DMEM_SIZE       = 65536,  // 64 KB
    parameter IMEM_INIT_FILE  = "memory/program.hex",
    // Hardware/ASIC is the canonical top-level configuration. Testbenches
    // that need accelerated UART timing and a deep receive queue must opt in
    // explicitly with SIM_MODE=1; synthesis must never inherit that setting.
    parameter SIM_MODE        = 0,
    // 200-MHz ASIC candidate: iterative four-round permutation. Mode 0 keeps
    // the legacy twelve-round combinational path; mode 1 is the full pipeline.
    parameter ASCON_PERM_ARCH = 2,
    parameter ASCON_ROUNDS_PER_CYCLE = 4,
    // Canonical ASIC defaults are tied to the 200-MHz target. Simulation and
    // FPGA wrappers override these values for their actual clocks.
    parameter integer MTIME_TICK_DIV = 200,
    parameter [15:0] UART_BAUD_DIV = 16'd1735,
    parameter integer BOOT_CLK_FREQ = 200_000_000,
    parameter integer BOOT_BAUD_RATE = 115200,
    // Stage B candidate: only CPU0 pipeline clock may gate after WFI. Keep
    // off by default until the explicit low-power configuration is selected.
    parameter ENABLE_CPU_WFI_ICG =
`ifdef H3_ENABLE_CPU_WFI_ICG
        1,
`else
        0,
`endif
    parameter CPU_ICG_SCAN_ENABLE = 0,

    // Slave base addresses and masks
    parameter [31:0] S0_BASE  = 32'h0000_0000, parameter [31:0] S0_MASK = 32'hFFFF_0000, // IMEM
    parameter [31:0] S1_BASE  = 32'h1000_0000, parameter [31:0] S1_MASK = 32'hFFFF_0000, // DMEM
    parameter [31:0] S2_BASE  = 32'h2000_0000, parameter [31:0] S2_MASK = 32'hFFFF_F000, // ASCON
    parameter [31:0] S3_BASE  = 32'h3000_0000, parameter [31:0] S3_MASK = 32'hFFFF_F000, // SoC Ctrl
    parameter [31:0] S4_BASE  = 32'h4000_0000, parameter [31:0] S4_MASK = 32'hFFFF_0000, // CLINT
    parameter [31:0] S5_BASE  = 32'h5000_0000, parameter [31:0] S5_MASK = 32'hFFFF_F000  // UART
)(
    input  wire clk,
    input  wire por_n,
    input  wire ext_rst_n,

    // UART IO
    output wire uart_tx,
    input  wire uart_rx,

    // Board-visible observability for ECO/PERF and security demonstrations.
    output wire ascon_busy_o,
    output wire ascon_done_o,
    output wire tag_fail_o,
    output wire ascon_context_id_o,
    output wire cpu_wfi_o,
    output wire uart_active_o,

    // AON Stage-A observability.  These outputs do not alter the board
    // interface when left unconnected, but make wake/reset ordering traceable
    // in simulation, FPGA ILA wrappers and post-synthesis debug.
    output wire aon_wake_req_o,
    output wire aon_wake_ack_o,
    output wire aon_wake_pending_o,
    output wire aon_reset_released_o,
    output wire cpu_gate_request_o,
    output wire cpu_clock_enabled_o
);

    // ========================================================================
    // 1. Synchronous Reset Generation
    // ========================================================================
    wire      soft_rst_pulse;
    wire      clk_aon;
    wire      clk_cpu;
    wire      aon_rst_n;
    wire      fabric_rst_n;
    wire      uart_wake_req;
    wire      uart_wake_ack;
    wire      aon_wake_pending;
    wire      aon_reset_released;
    wire      cpu_gate_request;
    wire      cpu_clock_enabled;
    wire boot_done;
    wire imem_boot_we;
    wire [31:0] imem_boot_addr;
    wire [31:0] imem_boot_wdata;

`ifdef ASIC_SRAM_MACRO
    // ASIC SRAM has no $readmemh initialization.  Load it through the raw UART
    // receiver and hold the CPU in reset until every IMEM word is written.
    uart_boot_ctrl #(
        .CLK_FREQ   (BOOT_CLK_FREQ),
        .BAUD_RATE  (BOOT_BAUD_RATE),
        .PROG_WORDS (IMEM_SIZE / 4),
        .SIM_MODE   (0),
        .BOOT_FILE  (IMEM_INIT_FILE)
    ) u_uart_boot (
        .clk(clk), .rst_n(fabric_rst_n), .uart_rx(uart_rx),
        .boot_we(imem_boot_we), .boot_addr(imem_boot_addr),
        .boot_wdata(imem_boot_wdata), .boot_done(boot_done)
    );
`else
    // FPGA/simulation continues to use inst_mem's behavioral $readmemh model.
    assign boot_done       = 1'b1;
    assign imem_boot_we    = 1'b0;
    assign imem_boot_addr  = 32'd0;
    assign imem_boot_wdata = 32'd0;
`endif

    wire cpu_rst_n    = fabric_rst_n & boot_done;
    wire cpu_rst      = ~cpu_rst_n;
    wire cpu1_rst     = cpu_rst | (ENABLE_CPU1 == 0);

    // ========================================================================
    // 2. CLINT Prescaler (fabric clock -> 1 MHz mtime_tick)
    // ========================================================================
    localparam integer MTIME_DIV_W =
        (MTIME_TICK_DIV <= 1) ? 1 : $clog2(MTIME_TICK_DIV);
    // Keep this as a sized localparam assignment rather than SystemVerilog's
    // parameterized cast syntax (MTIME_DIV_W'(...)). Vivado 2021.2 parses the
    // canonical RTL as Verilog and rejects that cast, while the assignment has
    // the same intentional truncation to the prescaler counter width.
    localparam [MTIME_DIV_W-1:0] MTIME_DIV_LAST = MTIME_TICK_DIV - 1;
    reg [MTIME_DIV_W-1:0] prescaler_cnt;
    reg       mtime_tick;

    always @(posedge clk or negedge fabric_rst_n) begin
        if (!fabric_rst_n) begin
            prescaler_cnt <= {MTIME_DIV_W{1'b0}};
            mtime_tick    <= 1'b0;
        end else begin
            if (prescaler_cnt == MTIME_DIV_LAST) begin
                prescaler_cnt <= {MTIME_DIV_W{1'b0}};
                mtime_tick    <= 1'b1;
            end else begin
                prescaler_cnt <= prescaler_cnt + 7'd1;
                mtime_tick    <= 1'b0;
            end
        end
    end

    // ========================================================================
    // 3. CPU Core Wires
    // ========================================================================
    wire [31:0] cpu0_imem_addr,  cpu1_imem_addr;
    wire        cpu0_imem_valid, cpu1_imem_valid;
    wire [31:0] icache0_rdata,   icache1_rdata;
    wire        icache0_ready,   icache1_ready;
    wire [31:0] direct_imem_data;
    wire        direct_imem_valid;
    wire        direct_imem_req;
    wire [31:0] direct_imem_addr;
    wire [31:0] direct_cpu_rdata;
    wire        direct_cpu_ready;
    wire [31:0] cpu0_imem_rdata;
    wire        cpu0_imem_ready;

    wire [31:0] cpu0_dcache_addr,  cpu1_dcache_addr;
    wire [31:0] cpu0_dcache_wdata, cpu1_dcache_wdata;
    wire [3:0]  cpu0_dcache_wstrb, cpu1_dcache_wstrb;
    wire        cpu0_dcache_req,   cpu1_dcache_req;
    wire        cpu0_dcache_we,    cpu1_dcache_we;
    wire [31:0] dcache0_rdata,     dcache1_rdata;
    wire        dcache0_ready,     dcache1_ready;
    wire [1:0]  cpu0_fence_type,   cpu1_fence_type;

    wire timer_irq, sw_irq, ascon_irq, uart_irq;
    wire uart_active, uart_rx_pending;
    wire external_irq = ascon_irq | uart_irq;
    wire power_eco_mode, power_counter_clear, power_counter_enable, power_eco_idle;
    wire [31:0] power_active_cycles, power_idle_cycles;
    wire [31:0] power_ascon_busy_cycles, power_wake_count;

    wire cpu0_wfi, cpu1_wfi;
    wire cpu0_perf_stall, cpu1_perf_stall;
    wire cpu0_perf_instr_ret, cpu1_perf_instr_ret;
    wire cpu0_gate_ext_irq_enable, cpu0_gate_timer_irq_enable;
    wire cpu0_gate_sw_irq_enable;
    // IFU/direct-IMEM requests are level-held across WFI. The bridge and IMEM
    // remain on the root clock and can retire that fetch safely while CPU is
    // stopped. A D-cache request, by contrast, carries CPU-side load/store
    // completion semantics, so it is the blocking quiescence condition.
    wire cpu_gate_quiescent = !cpu0_dcache_req;
    // All sources are synchronous to clk in Stage B. A future independent AON
    // oscillator must replace these direct paths with synchronizers.
    wire cpu_wake_event = uart_rx_pending | uart_wake_req | aon_wake_pending |
                          (external_irq & cpu0_gate_ext_irq_enable) |
                          (timer_irq & cpu0_gate_timer_irq_enable) |
                          (sw_irq & cpu0_gate_sw_irq_enable);
    // Preserve the accepted single-clock firmware behavior when Stage B is
    // disabled. Raw AON start-bit wake is required only to reopen an actually
    // stopped CPU clock; feeding it into the legacy always-running WFI path
    // changes UART/ECO timing without yielding a power benefit.
    // While the CPU is running, retain the firmware's FIFO-level wake policy
    // so UART data-bit transitions cannot prevent a later WFI entry. Once WFI
    // is active, raw AON wake becomes eligible and can reopen the ICG before
    // the UART receiver has assembled a full byte.
    wire cpu_wfi_wake_event = ((ENABLE_CPU_WFI_ICG != 0) && cpu0_wfi) ?
                              cpu_wake_event : uart_rx_pending;

    h3_aon_clock_reset_ctrl u_aon_clock_reset_ctrl (
        .clk_in(clk), .por_n(por_n), .ext_rst_n(ext_rst_n),
        .soft_rst_pulse(soft_rst_pulse), .uart_wake_req(uart_wake_req),
        .enable_cpu_gate_i(ENABLE_CPU_WFI_ICG != 0),
        .cpu_sleep_i(cpu0_wfi), .cpu_quiescent_i(cpu_gate_quiescent),
        .cpu_wake_i(cpu_wake_event), .cpu_wake_ack_i(!cpu0_wfi),
        .scan_enable_i(CPU_ICG_SCAN_ENABLE != 0),
        .clk_aon(clk_aon), .clk_cpu(clk_cpu), .aon_rst_n(aon_rst_n),
        .fabric_rst_n(fabric_rst_n), .uart_wake_ack(uart_wake_ack),
        .wake_pending(aon_wake_pending), .wake_ack_pulse(),
        .reset_released(aon_reset_released),
        .cpu_gate_request(cpu_gate_request), .cpu_clock_enabled(cpu_clock_enabled)
    );

    // CPU 0 (Hart ID 0)
    riscv_cpu_core #(.HART_ID(32'd0)) u_cpu0 (
        .clk(clk_cpu), .rst(cpu_rst),
        .imem_addr(cpu0_imem_addr), .imem_valid(cpu0_imem_valid), .imem_rdata(cpu0_imem_rdata), .imem_ready(cpu0_imem_ready),
        .dcache_addr(cpu0_dcache_addr), .dcache_wdata(cpu0_dcache_wdata), .dcache_wstrb(cpu0_dcache_wstrb),
        .dcache_req(cpu0_dcache_req), .dcache_we(cpu0_dcache_we), .dcache_rdata(dcache0_rdata), .dcache_ready(dcache0_ready),
        .dcache_fence_type(cpu0_fence_type),
        .external_irq(external_irq), .timer_irq(timer_irq), .sw_irq(sw_irq),
        .wfi_wake_event(cpu_wfi_wake_event),
        .debug_haltreq(1'b0), .debug_resumereq(1'b0), .debug_halted(), .debug_running(),
        .cpu_wfi_o(cpu0_wfi), .perf_stall_o(cpu0_perf_stall), .perf_instr_ret_o(cpu0_perf_instr_ret),
        .gate_ext_irq_enable_o(cpu0_gate_ext_irq_enable),
        .gate_timer_irq_enable_o(cpu0_gate_timer_irq_enable),
        .gate_sw_irq_enable_o(cpu0_gate_sw_irq_enable)
    );

    h3_imem_fetch_bridge u_cpu0_imem_bridge (
        .clk(clk), .rst_n(cpu_rst_n),
        .cpu_addr(cpu0_imem_addr), .cpu_req(cpu0_imem_valid),
        .cpu_rdata(direct_cpu_rdata), .cpu_ready(direct_cpu_ready),
        .mem_fetch_req(direct_imem_req), .mem_fetch_addr(direct_imem_addr),
        .mem_fetch_data(direct_imem_data), .mem_fetch_valid(direct_imem_valid)
    );

    assign cpu0_imem_rdata = (USE_ICACHE != 0) ? icache0_rdata : direct_cpu_rdata;
    assign cpu0_imem_ready = (USE_ICACHE != 0) ? icache0_ready : direct_cpu_ready;

    // CPU1 is physically absent from the final single-core gateway build.
    // Keeping the optional branch preserves the dual-core research variant
    // without paying for a second pipeline in the PYNQ-Z2 default bitstream.
    generate
        if (ENABLE_CPU1) begin : g_cpu1_enabled
            riscv_cpu_core #(.HART_ID(32'd1)) u_cpu1 (
                .clk(clk), .rst(cpu1_rst),
                .imem_addr(cpu1_imem_addr), .imem_valid(cpu1_imem_valid), .imem_rdata(icache1_rdata), .imem_ready(icache1_ready),
                .dcache_addr(cpu1_dcache_addr), .dcache_wdata(cpu1_dcache_wdata), .dcache_wstrb(cpu1_dcache_wstrb),
                .dcache_req(cpu1_dcache_req), .dcache_we(cpu1_dcache_we), .dcache_rdata(dcache1_rdata), .dcache_ready(dcache1_ready),
                .dcache_fence_type(cpu1_fence_type),
                .external_irq(external_irq), .timer_irq(timer_irq), .sw_irq(sw_irq),
                .wfi_wake_event(uart_rx_pending),
                .debug_haltreq(1'b0), .debug_resumereq(1'b0), .debug_halted(), .debug_running(),
                .cpu_wfi_o(cpu1_wfi), .perf_stall_o(cpu1_perf_stall), .perf_instr_ret_o(cpu1_perf_instr_ret)
            );
        end else begin : g_cpu1_disabled
            assign cpu1_imem_addr      = 32'd0;
            assign cpu1_imem_valid     = 1'b0;
            assign cpu1_dcache_addr    = 32'd0;
            assign cpu1_dcache_wdata   = 32'd0;
            assign cpu1_dcache_wstrb   = 4'd0;
            assign cpu1_dcache_req     = 1'b0;
            assign cpu1_dcache_we      = 1'b0;
            assign cpu1_fence_type     = 2'd0;
            assign cpu1_wfi            = 1'b1;
            assign cpu1_perf_stall     = 1'b0;
            assign cpu1_perf_instr_ret = 1'b0;
        end
    endgenerate

    // ========================================================================
    // 4. L1 ICache Subsystem -> Master M0
    // ========================================================================
    // Explicit declarations avoid the token-pasting macro unsupported by
    // Genus's Verilog preprocessor.
    `define DECL_AXI_BUS_I0 \
        wire [ID_WIDTH-1:0] i0_arid, i0_awid, i0_bid, i0_rid; \
        wire [ADDR_WIDTH-1:0] i0_araddr, i0_awaddr; wire [7:0] i0_arlen, i0_awlen; \
        wire [2:0] i0_arsize, i0_awsize, i0_arprot, i0_awprot; wire [1:0] i0_arburst, i0_awburst, i0_rresp, i0_bresp; \
        wire i0_arvalid, i0_arready, i0_awvalid, i0_awready, i0_rlast, i0_wlast, i0_rvalid, i0_rready, i0_wvalid, i0_wready, i0_bvalid, i0_bready; \
        wire [DATA_WIDTH-1:0] i0_rdata, i0_wdata; wire [DATA_WIDTH/8-1:0] i0_wstrb;
    `define DECL_AXI_BUS_I1 \
        wire [ID_WIDTH-1:0] i1_arid, i1_awid, i1_bid, i1_rid; \
        wire [ADDR_WIDTH-1:0] i1_araddr, i1_awaddr; wire [7:0] i1_arlen, i1_awlen; \
        wire [2:0] i1_arsize, i1_awsize, i1_arprot, i1_awprot; wire [1:0] i1_arburst, i1_awburst, i1_rresp, i1_bresp; \
        wire i1_arvalid, i1_arready, i1_awvalid, i1_awready, i1_rlast, i1_wlast, i1_rvalid, i1_rready, i1_wvalid, i1_wready, i1_bvalid, i1_bready; \
        wire [DATA_WIDTH-1:0] i1_rdata, i1_wdata; wire [DATA_WIDTH/8-1:0] i1_wstrb;
    `define DECL_AXI_BUS_M0 \
        wire [ID_WIDTH-1:0] m0_arid, m0_awid, m0_bid, m0_rid; \
        wire [ADDR_WIDTH-1:0] m0_araddr, m0_awaddr; wire [7:0] m0_arlen, m0_awlen; \
        wire [2:0] m0_arsize, m0_awsize, m0_arprot, m0_awprot; wire [1:0] m0_arburst, m0_awburst, m0_rresp, m0_bresp; \
        wire m0_arvalid, m0_arready, m0_awvalid, m0_awready, m0_rlast, m0_wlast, m0_rvalid, m0_rready, m0_wvalid, m0_wready, m0_bvalid, m0_bready; \
        wire [DATA_WIDTH-1:0] m0_rdata, m0_wdata; wire [DATA_WIDTH/8-1:0] m0_wstrb;
    `DECL_AXI_BUS_I0
    `DECL_AXI_BUS_I1
    `DECL_AXI_BUS_M0

    wire [31:0] icache0_stat_hits, icache0_stat_misses;
    wire [31:0] icache1_stat_hits, icache1_stat_misses;

    // Do not merely hold disabled caches in reset.  SRAM macros are library
    // black boxes, so Genus can retain their physical instances even when the
    // cache output is selected away.  Generate the cache only when the build
    // can use it; otherwise present an idle AXI master to the existing mux.
    generate
        if (USE_ICACHE) begin : g_icache0_enabled
            icache_top u_icache0 (
                .clk(clk), .rst_n(cpu_rst_n),
                .cpu_addr(cpu0_imem_addr), .cpu_req(cpu0_imem_valid), .cpu_rdata(icache0_rdata), .cpu_ready(icache0_ready), .flush(1'b0),
                .mem_arid(i0_arid), .mem_araddr(i0_araddr), .mem_arlen(i0_arlen), .mem_arsize(i0_arsize), .mem_arburst(i0_arburst), .mem_arprot(i0_arprot), .mem_arvalid(i0_arvalid), .mem_arready(i0_arready),
                .mem_rid(i0_rid), .mem_rdata(i0_rdata), .mem_rresp(i0_rresp), .mem_rlast(i0_rlast), .mem_rvalid(i0_rvalid), .mem_rready(i0_rready),
                .mem_awid(i0_awid), .mem_awaddr(i0_awaddr), .mem_awlen(i0_awlen), .mem_awsize(i0_awsize), .mem_awburst(i0_awburst), .mem_awprot(i0_awprot), .mem_awvalid(i0_awvalid), .mem_awready(i0_awready),
                .mem_wdata(i0_wdata), .mem_wstrb(i0_wstrb), .mem_wlast(i0_wlast), .mem_wvalid(i0_wvalid), .mem_wready(i0_wready),
                .mem_bid(i0_bid), .mem_bresp(i0_bresp), .mem_bvalid(i0_bvalid), .mem_bready(i0_bready),
                .stat_hits(icache0_stat_hits), .stat_misses(icache0_stat_misses)
            );
        end else begin : g_icache0_disabled
            assign icache0_rdata      = 32'd0;
            assign icache0_ready      = 1'b0;
            assign icache0_stat_hits  = 32'd0;
            assign icache0_stat_misses= 32'd0;
            assign i0_arid = {ID_WIDTH{1'b0}}; assign i0_araddr = {ADDR_WIDTH{1'b0}};
            assign i0_arlen = 8'd0; assign i0_arsize = 3'd0; assign i0_arburst = 2'd0;
            assign i0_arprot = 3'd0; assign i0_arvalid = 1'b0; assign i0_rready = 1'b0;
            assign i0_awid = {ID_WIDTH{1'b0}}; assign i0_awaddr = {ADDR_WIDTH{1'b0}};
            assign i0_awlen = 8'd0; assign i0_awsize = 3'd0; assign i0_awburst = 2'd0;
            assign i0_awprot = 3'd0; assign i0_awvalid = 1'b0;
            assign i0_wdata = {DATA_WIDTH{1'b0}}; assign i0_wstrb = {(DATA_WIDTH/8){1'b0}};
            assign i0_wlast = 1'b0; assign i0_wvalid = 1'b0; assign i0_bready = 1'b0;
        end

        if (ENABLE_CPU1) begin : g_icache1_enabled
            // The optional research CPU1 currently uses its I-cache fetch path.
            icache_top u_icache1 (
                .clk(clk), .rst_n(fabric_rst_n),
                .cpu_addr(cpu1_imem_addr), .cpu_req(cpu1_imem_valid), .cpu_rdata(icache1_rdata), .cpu_ready(icache1_ready), .flush(1'b0),
                .mem_arid(i1_arid), .mem_araddr(i1_araddr), .mem_arlen(i1_arlen), .mem_arsize(i1_arsize), .mem_arburst(i1_arburst), .mem_arprot(i1_arprot), .mem_arvalid(i1_arvalid), .mem_arready(i1_arready),
                .mem_rid(i1_rid), .mem_rdata(i1_rdata), .mem_rresp(i1_rresp), .mem_rlast(i1_rlast), .mem_rvalid(i1_rvalid), .mem_rready(i1_rready),
                .mem_awid(i1_awid), .mem_awaddr(i1_awaddr), .mem_awlen(i1_awlen), .mem_awsize(i1_awsize), .mem_awburst(i1_awburst), .mem_awprot(i1_awprot), .mem_awvalid(i1_awvalid), .mem_awready(i1_awready),
                .mem_wdata(i1_wdata), .mem_wstrb(i1_wstrb), .mem_wlast(i1_wlast), .mem_wvalid(i1_wvalid), .mem_wready(i1_wready),
                .mem_bid(i1_bid), .mem_bresp(i1_bresp), .mem_bvalid(i1_bvalid), .mem_bready(i1_bready),
                .stat_hits(icache1_stat_hits), .stat_misses(icache1_stat_misses)
            );
        end else begin : g_icache1_disabled
            assign icache1_rdata      = 32'd0;
            assign icache1_ready      = 1'b0;
            assign icache1_stat_hits  = 32'd0;
            assign icache1_stat_misses= 32'd0;
            assign i1_arid = {ID_WIDTH{1'b0}}; assign i1_araddr = {ADDR_WIDTH{1'b0}};
            assign i1_arlen = 8'd0; assign i1_arsize = 3'd0; assign i1_arburst = 2'd0;
            assign i1_arprot = 3'd0; assign i1_arvalid = 1'b0; assign i1_rready = 1'b0;
            assign i1_awid = {ID_WIDTH{1'b0}}; assign i1_awaddr = {ADDR_WIDTH{1'b0}};
            assign i1_awlen = 8'd0; assign i1_awsize = 3'd0; assign i1_awburst = 2'd0;
            assign i1_awprot = 3'd0; assign i1_awvalid = 1'b0;
            assign i1_wdata = {DATA_WIDTH{1'b0}}; assign i1_wstrb = {(DATA_WIDTH/8){1'b0}};
            assign i1_wlast = 1'b0; assign i1_wvalid = 1'b0; assign i1_bready = 1'b0;
        end
    endgenerate

    axi4_master_mux_2m #(.ID_WIDTH(ID_WIDTH), .DATA_WIDTH(DATA_WIDTH), .ADDR_WIDTH(ADDR_WIDTH)) u_icache_mux (
        .clk(clk), .rst_n(fabric_rst_n),
        .m0_arid(i0_arid), .m0_araddr(i0_araddr), .m0_arlen(i0_arlen), .m0_arsize(i0_arsize), .m0_arburst(i0_arburst), .m0_arprot(i0_arprot), .m0_arvalid(i0_arvalid), .m0_arready(i0_arready),
        .m0_rid(i0_rid), .m0_rdata(i0_rdata), .m0_rresp(i0_rresp), .m0_rlast(i0_rlast), .m0_rvalid(i0_rvalid), .m0_rready(i0_rready),
        .m0_awid(i0_awid), .m0_awaddr(i0_awaddr), .m0_awlen(i0_awlen), .m0_awsize(i0_awsize), .m0_awburst(i0_awburst), .m0_awprot(i0_awprot), .m0_awvalid(i0_awvalid), .m0_awready(i0_awready),
        .m0_wdata(i0_wdata), .m0_wstrb(i0_wstrb), .m0_wlast(i0_wlast), .m0_wvalid(i0_wvalid), .m0_wready(i0_wready),
        .m0_bid(i0_bid), .m0_bresp(i0_bresp), .m0_bvalid(i0_bvalid), .m0_bready(i0_bready),
        .m1_arid(i1_arid), .m1_araddr(i1_araddr), .m1_arlen(i1_arlen), .m1_arsize(i1_arsize), .m1_arburst(i1_arburst), .m1_arprot(i1_arprot), .m1_arvalid(i1_arvalid), .m1_arready(i1_arready),
        .m1_rid(i1_rid), .m1_rdata(i1_rdata), .m1_rresp(i1_rresp), .m1_rlast(i1_rlast), .m1_rvalid(i1_rvalid), .m1_rready(i1_rready),
        .m1_awid(i1_awid), .m1_awaddr(i1_awaddr), .m1_awlen(i1_awlen), .m1_awsize(i1_awsize), .m1_awburst(i1_awburst), .m1_awprot(i1_awprot), .m1_awvalid(i1_awvalid), .m1_awready(i1_awready),
        .m1_wdata(i1_wdata), .m1_wstrb(i1_wstrb), .m1_wlast(i1_wlast), .m1_wvalid(i1_wvalid), .m1_wready(i1_wready),
        .m1_bid(i1_bid), .m1_bresp(i1_bresp), .m1_bvalid(i1_bvalid), .m1_bready(i1_bready),
        .s_arid(m0_arid), .s_araddr(m0_araddr), .s_arlen(m0_arlen), .s_arsize(m0_arsize), .s_arburst(m0_arburst), .s_arprot(m0_arprot), .s_arvalid(m0_arvalid), .s_arready(m0_arready),
        .s_rid(m0_rid), .s_rdata(m0_rdata), .s_rresp(m0_rresp), .s_rlast(m0_rlast), .s_rvalid(m0_rvalid), .s_rready(m0_rready),
        .s_awid(m0_awid), .s_awaddr(m0_awaddr), .s_awlen(m0_awlen), .s_awsize(m0_awsize), .s_awburst(m0_awburst), .s_awprot(m0_awprot), .s_awvalid(m0_awvalid), .s_awready(m0_awready),
        .s_wdata(m0_wdata), .s_wstrb(m0_wstrb), .s_wlast(m0_wlast), .s_wvalid(m0_wvalid), .s_wready(m0_wready),
        .s_bid(m0_bid), .s_bresp(m0_bresp), .s_bvalid(m0_bvalid), .s_bready(m0_bready)
    );

    // ========================================================================
    // 5. L1 DCache MESI Subsystem + Snoop Bus -> Master M1
    // ========================================================================
    `define DECL_AXI_BUS_D0 \
        wire [ID_WIDTH-1:0] d0_arid, d0_awid, d0_bid, d0_rid; wire [ADDR_WIDTH-1:0] d0_araddr, d0_awaddr; wire [7:0] d0_arlen, d0_awlen; \
        wire [2:0] d0_arsize, d0_awsize, d0_arprot, d0_awprot; wire [1:0] d0_arburst, d0_awburst, d0_rresp, d0_bresp; \
        wire d0_arvalid, d0_arready, d0_awvalid, d0_awready, d0_rlast, d0_wlast, d0_rvalid, d0_rready, d0_wvalid, d0_wready, d0_bvalid, d0_bready; wire [DATA_WIDTH-1:0] d0_rdata, d0_wdata; wire [DATA_WIDTH/8-1:0] d0_wstrb;
    `define DECL_AXI_BUS_D1 \
        wire [ID_WIDTH-1:0] d1_arid, d1_awid, d1_bid, d1_rid; wire [ADDR_WIDTH-1:0] d1_araddr, d1_awaddr; wire [7:0] d1_arlen, d1_awlen; \
        wire [2:0] d1_arsize, d1_awsize, d1_arprot, d1_awprot; wire [1:0] d1_arburst, d1_awburst, d1_rresp, d1_bresp; \
        wire d1_arvalid, d1_arready, d1_awvalid, d1_awready, d1_rlast, d1_wlast, d1_rvalid, d1_rready, d1_wvalid, d1_wready, d1_bvalid, d1_bready; wire [DATA_WIDTH-1:0] d1_rdata, d1_wdata; wire [DATA_WIDTH/8-1:0] d1_wstrb;
    `define DECL_AXI_BUS_M1 \
        wire [ID_WIDTH-1:0] m1_arid, m1_awid, m1_bid, m1_rid; wire [ADDR_WIDTH-1:0] m1_araddr, m1_awaddr; wire [7:0] m1_arlen, m1_awlen; \
        wire [2:0] m1_arsize, m1_awsize, m1_arprot, m1_awprot; wire [1:0] m1_arburst, m1_awburst, m1_rresp, m1_bresp; \
        wire m1_arvalid, m1_arready, m1_awvalid, m1_awready, m1_rlast, m1_wlast, m1_rvalid, m1_rready, m1_wvalid, m1_wready, m1_bvalid, m1_bready; wire [DATA_WIDTH-1:0] m1_rdata, m1_wdata; wire [DATA_WIDTH/8-1:0] m1_wstrb;
    `DECL_AXI_BUS_D0
    `DECL_AXI_BUS_D1
    `DECL_AXI_BUS_M1

    // Snoop bus wires
    wire [31:0] dc_snoop_addr;       wire [1:0]   dc_snoop_cmd;
    wire        dc_snoop_req_valid;  wire         dc_snoop_req_ready;
    wire        dc_snoop_resp_valid; wire         dc_snoop_resp_hit;
    wire [127:0] dc_snoop_resp_data;

    wire [31:0] dc0_snoop_addr;      wire [1:0]   dc0_snoop_cmd;
    wire        dc0_snoop_req_valid; wire         dc0_snoop_req_ready;
    wire        dc0_snoop_resp_valid;wire         dc0_snoop_resp_hit;
    wire [127:0] dc0_snoop_resp_data;

    wire [31:0] dc1_snoop_addr;      wire [1:0]   dc1_snoop_cmd;
    wire        dc1_snoop_req_valid; wire         dc1_snoop_req_ready;
    wire        dc1_snoop_resp_valid;wire         dc1_snoop_resp_hit;
    wire [127:0] dc1_snoop_resp_data;

    wire [31:0] dc_bus_snoop_addr;   wire [1:0]   dc_bus_snoop_cmd;
    wire        dc_bus_snoop_req_valid; wire      dc_bus_snoop_req_ready;
    wire        dc_bus_snoop_resp_valid;wire      dc_bus_snoop_resp_hit;
    wire [127:0] dc_bus_snoop_resp_data;

    wire [31:0] cpu0_miss_snoop_addr; wire [1:0]  cpu0_miss_snoop_cmd;
    wire        cpu0_miss_snoop_req_valid; wire   cpu0_miss_snoop_req_ready;
    wire        cpu0_miss_snoop_resp_valid;wire   cpu0_miss_snoop_resp_hit;
    wire [127:0] cpu0_miss_snoop_resp_data;

    wire [31:0] cpu1_miss_snoop_addr; wire [1:0]  cpu1_miss_snoop_cmd;
    wire        cpu1_miss_snoop_req_valid; wire   cpu1_miss_snoop_req_ready;
    wire        cpu1_miss_snoop_resp_valid;wire   cpu1_miss_snoop_resp_hit;
    wire [127:0] cpu1_miss_snoop_resp_data;

    wire [31:0] dcache0_stat_hits, dcache0_stat_misses, dcache0_stat_writes;
    wire [31:0] dcache1_stat_hits, dcache1_stat_misses, dcache1_stat_writes;

    wire [31:0] dcache0_stat_peer_snoop_reqs, dcache0_stat_peer_snoop_hits;
    wire [31:0] dcache0_stat_c2c_forwards, dcache0_stat_c2c_fill_cycles, dcache0_stat_mem_refills;
    wire [31:0] dcache1_stat_peer_snoop_reqs, dcache1_stat_peer_snoop_hits;
    wire [31:0] dcache1_stat_c2c_forwards, dcache1_stat_c2c_fill_cycles, dcache1_stat_mem_refills;
    wire        cpu_dcache_req  = cpu0_dcache_req;

    dcache_top u_dcache0 (
        .clk(clk), .rst_n(fabric_rst_n),
        .cpu_addr(cpu0_dcache_addr), .cpu_wdata(cpu0_dcache_wdata), .cpu_wstrb(cpu0_dcache_wstrb),
        .cpu_req(cpu0_dcache_req), .cpu_we(cpu0_dcache_we), .cpu_rdata(dcache0_rdata), .cpu_ready(dcache0_ready),
        .fence_type(cpu0_fence_type), .miss_snoop_enable(1'b1),
        .current_addr(), .current_data(), .current_valid(),
        .mem_arid(d0_arid), .mem_araddr(d0_araddr), .mem_arlen(d0_arlen), .mem_arsize(d0_arsize), .mem_arburst(d0_arburst), .mem_arprot(d0_arprot), .mem_arvalid(d0_arvalid), .mem_arready(d0_arready),
        .mem_rid(d0_rid), .mem_rdata(d0_rdata), .mem_rresp(d0_rresp), .mem_rlast(d0_rlast), .mem_rvalid(d0_rvalid), .mem_rready(d0_rready),
        .mem_awid(d0_awid), .mem_awaddr(d0_awaddr), .mem_awlen(d0_awlen), .mem_awsize(d0_awsize), .mem_awburst(d0_awburst), .mem_awprot(d0_awprot), .mem_awvalid(d0_awvalid), .mem_awready(d0_awready),
        .mem_wdata(d0_wdata), .mem_wstrb(d0_wstrb), .mem_wlast(d0_wlast), .mem_wvalid(d0_wvalid), .mem_wready(d0_wready),
        .mem_bid(d0_bid), .mem_bresp(d0_bresp), .mem_bvalid(d0_bvalid), .mem_bready(d0_bready),
        .dc_snoop_addr(dc0_snoop_addr), .dc_snoop_cmd(dc0_snoop_cmd), .dc_snoop_req_valid(dc0_snoop_req_valid), .dc_snoop_req_ready(dc0_snoop_req_ready), .dc_snoop_resp_valid(dc0_snoop_resp_valid), .dc_snoop_resp_hit(dc0_snoop_resp_hit), .dc_snoop_resp_data(dc0_snoop_resp_data),
        .miss_snoop_addr(cpu0_miss_snoop_addr), .miss_snoop_cmd(cpu0_miss_snoop_cmd), .miss_snoop_req_valid(cpu0_miss_snoop_req_valid), .miss_snoop_req_ready(cpu0_miss_snoop_req_ready), .miss_snoop_resp_valid(cpu0_miss_snoop_resp_valid), .miss_snoop_resp_hit(cpu0_miss_snoop_resp_hit), .miss_snoop_resp_data(cpu0_miss_snoop_resp_data),
        .stat_hits(dcache0_stat_hits), .stat_misses(dcache0_stat_misses), .stat_writes(dcache0_stat_writes),
        .stat_peer_snoop_reqs(dcache0_stat_peer_snoop_reqs), .stat_peer_snoop_hits(dcache0_stat_peer_snoop_hits), .stat_c2c_forwards(dcache0_stat_c2c_forwards), .stat_c2c_fill_cycles(dcache0_stat_c2c_fill_cycles), .stat_mem_refills(dcache0_stat_mem_refills)
    );

    generate
        if (ENABLE_CPU1) begin : g_dcache1_enabled
            dcache_top u_dcache1 (
                .clk(clk), .rst_n(fabric_rst_n),
                .cpu_addr(cpu1_dcache_addr), .cpu_wdata(cpu1_dcache_wdata), .cpu_wstrb(cpu1_dcache_wstrb),
                .cpu_req(cpu1_dcache_req), .cpu_we(cpu1_dcache_we), .cpu_rdata(dcache1_rdata), .cpu_ready(dcache1_ready),
                .fence_type(cpu1_fence_type), .miss_snoop_enable(1'b1),
                .current_addr(), .current_data(), .current_valid(),
                .mem_arid(d1_arid), .mem_araddr(d1_araddr), .mem_arlen(d1_arlen), .mem_arsize(d1_arsize), .mem_arburst(d1_arburst), .mem_arprot(d1_arprot), .mem_arvalid(d1_arvalid), .mem_arready(d1_arready),
                .mem_rid(d1_rid), .mem_rdata(d1_rdata), .mem_rresp(d1_rresp), .mem_rlast(d1_rlast), .mem_rvalid(d1_rvalid), .mem_rready(d1_rready),
                .mem_awid(d1_awid), .mem_awaddr(d1_awaddr), .mem_awlen(d1_awlen), .mem_awsize(d1_awsize), .mem_awburst(d1_awburst), .mem_awprot(d1_awprot), .mem_awvalid(d1_awvalid), .mem_awready(d1_awready),
                .mem_wdata(d1_wdata), .mem_wstrb(d1_wstrb), .mem_wlast(d1_wlast), .mem_wvalid(d1_wvalid), .mem_wready(d1_wready),
                .mem_bid(d1_bid), .mem_bresp(d1_bresp), .mem_bvalid(d1_bvalid), .mem_bready(d1_bready),
                .dc_snoop_addr(dc1_snoop_addr), .dc_snoop_cmd(dc1_snoop_cmd), .dc_snoop_req_valid(dc1_snoop_req_valid), .dc_snoop_req_ready(dc1_snoop_req_ready), .dc_snoop_resp_valid(dc1_snoop_resp_valid), .dc_snoop_resp_hit(dc1_snoop_resp_hit), .dc_snoop_resp_data(dc1_snoop_resp_data),
                .miss_snoop_addr(cpu1_miss_snoop_addr), .miss_snoop_cmd(cpu1_miss_snoop_cmd), .miss_snoop_req_valid(cpu1_miss_snoop_req_valid), .miss_snoop_req_ready(cpu1_miss_snoop_req_ready), .miss_snoop_resp_valid(cpu1_miss_snoop_resp_valid), .miss_snoop_resp_hit(cpu1_miss_snoop_resp_hit), .miss_snoop_resp_data(cpu1_miss_snoop_resp_data),
                .stat_hits(dcache1_stat_hits), .stat_misses(dcache1_stat_misses), .stat_writes(dcache1_stat_writes),
                .stat_peer_snoop_reqs(dcache1_stat_peer_snoop_reqs), .stat_peer_snoop_hits(dcache1_stat_peer_snoop_hits), .stat_c2c_forwards(dcache1_stat_c2c_forwards), .stat_c2c_fill_cycles(dcache1_stat_c2c_fill_cycles), .stat_mem_refills(dcache1_stat_mem_refills)
            );
        end else begin : g_dcache1_disabled
            reg dc1_nohit_valid_r;
            always @(posedge clk or negedge fabric_rst_n) begin
                if (!fabric_rst_n)
                    dc1_nohit_valid_r <= 1'b0;
                else
                    dc1_nohit_valid_r <= dc1_snoop_req_valid;
            end

            assign dcache1_rdata = 32'd0; assign dcache1_ready = 1'b0;
            assign d1_arid = {ID_WIDTH{1'b0}}; assign d1_araddr = {ADDR_WIDTH{1'b0}};
            assign d1_arlen = 8'd0; assign d1_arsize = 3'd0; assign d1_arburst = 2'd0;
            assign d1_arprot = 3'd0; assign d1_arvalid = 1'b0; assign d1_rready = 1'b0;
            assign d1_awid = {ID_WIDTH{1'b0}}; assign d1_awaddr = {ADDR_WIDTH{1'b0}};
            assign d1_awlen = 8'd0; assign d1_awsize = 3'd0; assign d1_awburst = 2'd0;
            assign d1_awprot = 3'd0; assign d1_awvalid = 1'b0;
            assign d1_wdata = {DATA_WIDTH{1'b0}}; assign d1_wstrb = {(DATA_WIDTH/8){1'b0}};
            assign d1_wlast = 1'b0; assign d1_wvalid = 1'b0; assign d1_bready = 1'b0;
            assign dc1_snoop_req_ready = 1'b1;
            assign dc1_snoop_resp_valid = dc1_nohit_valid_r;
            assign dc1_snoop_resp_hit = 1'b0;
            assign dc1_snoop_resp_data = 128'd0;
            assign cpu1_miss_snoop_addr = 32'd0; assign cpu1_miss_snoop_cmd = 2'd0;
            assign cpu1_miss_snoop_req_valid = 1'b0;
            assign dcache1_stat_hits = 32'd0; assign dcache1_stat_misses = 32'd0;
            assign dcache1_stat_writes = 32'd0; assign dcache1_stat_peer_snoop_reqs = 32'd0;
            assign dcache1_stat_peer_snoop_hits = 32'd0; assign dcache1_stat_c2c_forwards = 32'd0;
            assign dcache1_stat_c2c_fill_cycles = 32'd0; assign dcache1_stat_mem_refills = 32'd0;
        end
    endgenerate

    axi4_master_mux_2m #(.ID_WIDTH(ID_WIDTH), .DATA_WIDTH(DATA_WIDTH), .ADDR_WIDTH(ADDR_WIDTH)) u_dcache_mux (
        .clk(clk), .rst_n(fabric_rst_n),
        .m0_arid(d0_arid), .m0_araddr(d0_araddr), .m0_arlen(d0_arlen), .m0_arsize(d0_arsize), .m0_arburst(d0_arburst), .m0_arprot(d0_arprot), .m0_arvalid(d0_arvalid), .m0_arready(d0_arready),
        .m0_rid(d0_rid), .m0_rdata(d0_rdata), .m0_rresp(d0_rresp), .m0_rlast(d0_rlast), .m0_rvalid(d0_rvalid), .m0_rready(d0_rready),
        .m0_awid(d0_awid), .m0_awaddr(d0_awaddr), .m0_awlen(d0_awlen), .m0_awsize(d0_awsize), .m0_awburst(d0_awburst), .m0_awprot(d0_awprot), .m0_awvalid(d0_awvalid), .m0_awready(d0_awready),
        .m0_wdata(d0_wdata), .m0_wstrb(d0_wstrb), .m0_wlast(d0_wlast), .m0_wvalid(d0_wvalid), .m0_wready(d0_wready),
        .m0_bid(d0_bid), .m0_bresp(d0_bresp), .m0_bvalid(d0_bvalid), .m0_bready(d0_bready),
        .m1_arid(d1_arid), .m1_araddr(d1_araddr), .m1_arlen(d1_arlen), .m1_arsize(d1_arsize), .m1_arburst(d1_arburst), .m1_arprot(d1_arprot), .m1_arvalid(d1_arvalid), .m1_arready(d1_arready),
        .m1_rid(d1_rid), .m1_rdata(d1_rdata), .m1_rresp(d1_rresp), .m1_rlast(d1_rlast), .m1_rvalid(d1_rvalid), .m1_rready(d1_rready),
        .m1_awid(d1_awid), .m1_awaddr(d1_awaddr), .m1_awlen(d1_awlen), .m1_awsize(d1_awsize), .m1_awburst(d1_awburst), .m1_awprot(d1_awprot), .m1_awvalid(d1_awvalid), .m1_awready(d1_awready),
        .m1_wdata(d1_wdata), .m1_wstrb(d1_wstrb), .m1_wlast(d1_wlast), .m1_wvalid(d1_wvalid), .m1_wready(d1_wready),
        .m1_bid(d1_bid), .m1_bresp(d1_bresp), .m1_bvalid(d1_bvalid), .m1_bready(d1_bready),
        .s_arid(m1_arid), .s_araddr(m1_araddr), .s_arlen(m1_arlen), .s_arsize(m1_arsize), .s_arburst(m1_arburst), .s_arprot(m1_arprot), .s_arvalid(m1_arvalid), .s_arready(m1_arready),
        .s_rid(m1_rid), .s_rdata(m1_rdata), .s_rresp(m1_rresp), .s_rlast(m1_rlast), .s_rvalid(m1_rvalid), .s_rready(m1_rready),
        .s_awid(m1_awid), .s_awaddr(m1_awaddr), .s_awlen(m1_awlen), .s_awsize(m1_awsize), .s_awburst(m1_awburst), .s_awprot(m1_awprot), .s_awvalid(m1_awvalid), .s_awready(m1_awready),
        .s_wdata(m1_wdata), .s_wstrb(m1_wstrb), .s_wlast(m1_wlast), .s_wvalid(m1_wvalid), .s_wready(m1_wready),
        .s_bid(m1_bid), .s_bresp(m1_bresp), .s_bvalid(m1_bvalid), .s_bready(m1_bready)
    );

    dcache_snoop_arb_3to1 #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(128)) u_dcache_snoop_arb (
        .clk(clk), .rst_n(fabric_rst_n),
        .req0_addr(cpu0_miss_snoop_addr), .req0_cmd(cpu0_miss_snoop_cmd), .req0_valid(cpu0_miss_snoop_req_valid), .req0_ready(cpu0_miss_snoop_req_ready), .req0_resp_valid(cpu0_miss_snoop_resp_valid), .req0_resp_hit(cpu0_miss_snoop_resp_hit), .req0_resp_data(cpu0_miss_snoop_resp_data),
        .req1_addr(cpu1_miss_snoop_addr), .req1_cmd(cpu1_miss_snoop_cmd), .req1_valid(cpu1_miss_snoop_req_valid), .req1_ready(cpu1_miss_snoop_req_ready), .req1_resp_valid(cpu1_miss_snoop_resp_valid), .req1_resp_hit(cpu1_miss_snoop_resp_hit), .req1_resp_data(cpu1_miss_snoop_resp_data),
        .req2_addr(dc_snoop_addr), .req2_cmd(dc_snoop_cmd), .req2_valid(dc_snoop_req_valid), .req2_ready(dc_snoop_req_ready), .req2_resp_valid(dc_snoop_resp_valid), .req2_resp_hit(dc_snoop_resp_hit), .req2_resp_data(dc_snoop_resp_data),
        .up_addr(dc_bus_snoop_addr), .up_cmd(dc_bus_snoop_cmd), .up_valid(dc_bus_snoop_req_valid), .up_ready(dc_bus_snoop_req_ready), .up_resp_valid(dc_bus_snoop_resp_valid), .up_resp_hit(dc_bus_snoop_resp_hit), .up_resp_data(dc_bus_snoop_resp_data)
    );

    dcache_snoop_bus_2way #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(128)) u_dcache_snoop_bus (
        .clk(clk), .rst_n(fabric_rst_n),
        .up_snoop_addr(dc_bus_snoop_addr), .up_snoop_cmd(dc_bus_snoop_cmd), .up_snoop_req_valid(dc_bus_snoop_req_valid), .up_snoop_req_ready(dc_bus_snoop_req_ready), .up_snoop_resp_valid(dc_bus_snoop_resp_valid), .up_snoop_resp_hit(dc_bus_snoop_resp_hit), .up_snoop_resp_data(dc_bus_snoop_resp_data),
        .dc0_snoop_addr(dc0_snoop_addr), .dc0_snoop_cmd(dc0_snoop_cmd), .dc0_snoop_req_valid(dc0_snoop_req_valid), .dc0_snoop_req_ready(dc0_snoop_req_ready), .dc0_snoop_resp_valid(dc0_snoop_resp_valid), .dc0_snoop_resp_hit(dc0_snoop_resp_hit), .dc0_snoop_resp_data(dc0_snoop_resp_data),
        .dc1_snoop_addr(dc1_snoop_addr), .dc1_snoop_cmd(dc1_snoop_cmd), .dc1_snoop_req_valid(dc1_snoop_req_valid), .dc1_snoop_req_ready(dc1_snoop_req_ready), .dc1_snoop_resp_valid(dc1_snoop_resp_valid), .dc1_snoop_resp_hit(dc1_snoop_resp_hit), .dc1_snoop_resp_data(dc1_snoop_resp_data)
    );

    // ========================================================================
    // 6. ASCON Multi-Context Accelerator (Slave S2 + DMA Master M2)
    // ========================================================================
    `define DECL_AXI_BUS_S2 \
        wire [ID_WIDTH-1:0] s2_arid, s2_awid, s2_bid, s2_rid; wire [ADDR_WIDTH-1:0] s2_araddr, s2_awaddr; wire [7:0] s2_arlen, s2_awlen; \
        wire [2:0] s2_arsize, s2_awsize, s2_arprot, s2_awprot; wire [1:0] s2_arburst, s2_awburst, s2_rresp, s2_bresp; \
        wire s2_arvalid, s2_arready, s2_awvalid, s2_awready, s2_rlast, s2_wlast, s2_rvalid, s2_rready, s2_wvalid, s2_wready, s2_bvalid, s2_bready; wire [DATA_WIDTH-1:0] s2_rdata, s2_wdata; wire [DATA_WIDTH/8-1:0] s2_wstrb;
    `define DECL_AXI_BUS_M2 \
        wire [ID_WIDTH-1:0] m2_arid, m2_awid, m2_bid, m2_rid; wire [ADDR_WIDTH-1:0] m2_araddr, m2_awaddr; wire [7:0] m2_arlen, m2_awlen; \
        wire [2:0] m2_arsize, m2_awsize, m2_arprot, m2_awprot; wire [1:0] m2_arburst, m2_awburst, m2_rresp, m2_bresp; \
        wire m2_arvalid, m2_arready, m2_awvalid, m2_awready, m2_rlast, m2_wlast, m2_rvalid, m2_rready, m2_wvalid, m2_wready, m2_bvalid, m2_bready; wire [DATA_WIDTH-1:0] m2_rdata, m2_wdata; wire [DATA_WIDTH/8-1:0] m2_wstrb;
    `DECL_AXI_BUS_S2
    `DECL_AXI_BUS_M2

    // 64-bit DMA master wires
    wire [ID_WIDTH-1:0]   dma_awid,    dma_arid,    dma_bid,    dma_rid;
    wire [ADDR_WIDTH-1:0] dma_awaddr,  dma_araddr;
    wire [7:0]            dma_awlen,   dma_arlen;
    wire [2:0]            dma_awsize,  dma_arsize;
    wire [1:0]            dma_awburst, dma_arburst;
    wire [3:0]            dma_awcache, dma_arcache;
    wire [2:0]            dma_awprot,  dma_arprot;
    wire                  dma_awvalid, dma_awready;
    wire                  dma_arvalid, dma_arready;
    wire [63:0]           dma_wdata;
    wire [7:0]            dma_wstrb;
    wire                  dma_wlast,   dma_wvalid,  dma_wready;
    wire [1:0]            dma_bresp,   dma_rresp;
    wire                  dma_bvalid,  dma_bready;
    wire [63:0]           dma_rdata;
    wire                  dma_rlast,   dma_rvalid,  dma_rready;

    ascon_ip_top #(
        .G_COMB_RND_128 (ASCON_ROUNDS_PER_CYCLE),
        .G_COMB_RND_128A(ASCON_ROUNDS_PER_CYCLE),
        .G_SBOX_PIPELINE(ASCON_PERM_ARCH)
    ) u_ascon (
        .clk(clk), .rst_n(fabric_rst_n),
        // AXI4-Full Slave (S2)
        .S_AXI_AWID(s2_awid), .S_AXI_AWADDR(s2_awaddr), .S_AXI_AWLEN(s2_awlen), .S_AXI_AWSIZE(s2_awsize), .S_AXI_AWBURST(s2_awburst), .S_AXI_AWPROT(s2_awprot), .S_AXI_AWVALID(s2_awvalid), .S_AXI_AWREADY(s2_awready),
        .S_AXI_WDATA(s2_wdata), .S_AXI_WSTRB(s2_wstrb), .S_AXI_WLAST(s2_wlast), .S_AXI_WVALID(s2_wvalid), .S_AXI_WREADY(s2_wready),
        .S_AXI_BID(s2_bid), .S_AXI_BRESP(s2_bresp), .S_AXI_BVALID(s2_bvalid), .S_AXI_BREADY(s2_bready),
        .S_AXI_ARID(s2_arid), .S_AXI_ARADDR(s2_araddr), .S_AXI_ARLEN(s2_arlen), .S_AXI_ARSIZE(s2_arsize), .S_AXI_ARBURST(s2_arburst), .S_AXI_ARPROT(s2_arprot), .S_AXI_ARVALID(s2_arvalid), .S_AXI_ARREADY(s2_arready),
        .S_AXI_RID(s2_rid), .S_AXI_RDATA(s2_rdata), .S_AXI_RRESP(s2_rresp), .S_AXI_RLAST(s2_rlast), .S_AXI_RVALID(s2_rvalid), .S_AXI_RREADY(s2_rready),
        // AXI4-Full Master 64-bit
        .M_AXI_AWID(dma_awid), .M_AXI_AWADDR(dma_awaddr), .M_AXI_AWLEN(dma_awlen), .M_AXI_AWSIZE(dma_awsize), .M_AXI_AWBURST(dma_awburst), .M_AXI_AWCACHE(dma_awcache), .M_AXI_AWPROT(dma_awprot), .M_AXI_AWVALID(dma_awvalid), .M_AXI_AWREADY(dma_awready),
        .M_AXI_WDATA(dma_wdata), .M_AXI_WSTRB(dma_wstrb), .M_AXI_WLAST(dma_wlast), .M_AXI_WVALID(dma_wvalid), .M_AXI_WREADY(dma_wready),
        .M_AXI_BID(dma_bid), .M_AXI_BRESP(dma_bresp), .M_AXI_BVALID(dma_bvalid), .M_AXI_BREADY(dma_bready),
        .M_AXI_ARID(dma_arid), .M_AXI_ARADDR(dma_araddr), .M_AXI_ARLEN(dma_arlen), .M_AXI_ARSIZE(dma_arsize), .M_AXI_ARBURST(dma_arburst), .M_AXI_ARCACHE(dma_arcache), .M_AXI_ARPROT(dma_arprot), .M_AXI_ARVALID(dma_arvalid), .M_AXI_ARREADY(dma_arready),
        .M_AXI_RID(dma_rid), .M_AXI_RDATA(dma_rdata), .M_AXI_RRESP(dma_rresp), .M_AXI_RLAST(dma_rlast), .M_AXI_RVALID(dma_rvalid), .M_AXI_RREADY(dma_rready),
        // Snoop connection
        .DC_SNOOP_ADDR(dc_snoop_addr), .DC_SNOOP_CMD(dc_snoop_cmd), .DC_SNOOP_REQ_VALID(dc_snoop_req_valid), .DC_SNOOP_REQ_READY(dc_snoop_req_ready), .DC_SNOOP_RESP_VALID(dc_snoop_resp_valid), .DC_SNOOP_RESP_HIT(dc_snoop_resp_hit), .DC_SNOOP_RESP_DATA(dc_snoop_resp_data),
        .o_tag(), .o_tag_valid(), .o_busy(ascon_busy_o),
        .o_done(ascon_done_o), .o_tag_fail(tag_fail_o), .o_context_id(ascon_context_id_o), .irq(ascon_irq)
    );

    // 64-bit to 32-bit Width Converter -> Master M2
    axi_width_converter_64to32 u_width_conv (
        .clk(clk), .rst_n(fabric_rst_n),
        .M_AXI_AWID(dma_awid), .M_AXI_AWADDR(dma_awaddr), .M_AXI_AWLEN(dma_awlen), .M_AXI_AWSIZE(dma_awsize), .M_AXI_AWBURST(dma_awburst), .M_AXI_AWCACHE(dma_awcache), .M_AXI_AWPROT(dma_awprot), .M_AXI_AWVALID(dma_awvalid), .M_AXI_AWREADY(dma_awready),
        .M_AXI_WDATA(dma_wdata), .M_AXI_WSTRB(dma_wstrb), .M_AXI_WLAST(dma_wlast), .M_AXI_WVALID(dma_wvalid), .M_AXI_WREADY(dma_wready),
        .M_AXI_BID(dma_bid), .M_AXI_BRESP(dma_bresp), .M_AXI_BVALID(dma_bvalid), .M_AXI_BREADY(dma_bready),
        .M_AXI_ARID(dma_arid), .M_AXI_ARADDR(dma_araddr), .M_AXI_ARLEN(dma_arlen), .M_AXI_ARSIZE(dma_arsize), .M_AXI_ARBURST(dma_arburst), .M_AXI_ARCACHE(dma_arcache), .M_AXI_ARPROT(dma_arprot), .M_AXI_ARVALID(dma_arvalid), .M_AXI_ARREADY(dma_arready),
        .M_AXI_RID(dma_rid), .M_AXI_RDATA(dma_rdata), .M_AXI_RRESP(dma_rresp), .M_AXI_RLAST(dma_rlast), .M_AXI_RVALID(dma_rvalid), .M_AXI_RREADY(dma_rready),
        .S_AXI_AWID(m2_awid), .S_AXI_AWADDR(m2_awaddr), .S_AXI_AWLEN(m2_awlen), .S_AXI_AWSIZE(m2_awsize), .S_AXI_AWBURST(m2_awburst), .S_AXI_AWPROT(m2_awprot), .S_AXI_AWVALID(m2_awvalid), .S_AXI_AWREADY(m2_awready),
        .S_AXI_WDATA(m2_wdata), .S_AXI_WSTRB(m2_wstrb), .S_AXI_WLAST(m2_wlast), .S_AXI_WVALID(m2_wvalid), .S_AXI_WREADY(m2_wready),
        .S_AXI_BID(m2_bid), .S_AXI_BRESP(m2_bresp), .S_AXI_BVALID(m2_bvalid), .S_AXI_BREADY(m2_bready),
        .S_AXI_ARID(m2_arid), .S_AXI_ARADDR(m2_araddr), .S_AXI_ARLEN(m2_arlen), .S_AXI_ARSIZE(m2_arsize), .S_AXI_ARBURST(m2_arburst), .S_AXI_ARPROT(m2_arprot), .S_AXI_ARVALID(m2_arvalid), .S_AXI_ARREADY(m2_arready),
        .S_AXI_RID(m2_rid), .S_AXI_RDATA(m2_rdata), .S_AXI_RRESP(m2_rresp), .S_AXI_RLAST(m2_rlast), .S_AXI_RVALID(m2_rvalid), .S_AXI_RREADY(m2_rready)
    );

    // ========================================================================
    // 7. Slaves Wires & Crossbar 3M x 6S
    // ========================================================================
    `define DECL_AXI_BUS_S0 \
        wire [ID_WIDTH-1:0] s0_arid, s0_awid, s0_bid, s0_rid; wire [ADDR_WIDTH-1:0] s0_araddr, s0_awaddr; wire [7:0] s0_arlen, s0_awlen; \
        wire [2:0] s0_arsize, s0_awsize, s0_arprot, s0_awprot; wire [1:0] s0_arburst, s0_awburst, s0_rresp, s0_bresp; \
        wire s0_arvalid, s0_arready, s0_awvalid, s0_awready, s0_rlast, s0_wlast, s0_rvalid, s0_rready, s0_wvalid, s0_wready, s0_bvalid, s0_bready; wire [DATA_WIDTH-1:0] s0_rdata, s0_wdata; wire [DATA_WIDTH/8-1:0] s0_wstrb;
    `define DECL_AXI_BUS_S1 \
        wire [ID_WIDTH-1:0] s1_arid, s1_awid, s1_bid, s1_rid; wire [ADDR_WIDTH-1:0] s1_araddr, s1_awaddr; wire [7:0] s1_arlen, s1_awlen; \
        wire [2:0] s1_arsize, s1_awsize, s1_arprot, s1_awprot; wire [1:0] s1_arburst, s1_awburst, s1_rresp, s1_bresp; \
        wire s1_arvalid, s1_arready, s1_awvalid, s1_awready, s1_rlast, s1_wlast, s1_rvalid, s1_rready, s1_wvalid, s1_wready, s1_bvalid, s1_bready; wire [DATA_WIDTH-1:0] s1_rdata, s1_wdata; wire [DATA_WIDTH/8-1:0] s1_wstrb;
    `define DECL_AXI_BUS_S3 \
        wire [ID_WIDTH-1:0] s3_arid, s3_awid, s3_bid, s3_rid; wire [ADDR_WIDTH-1:0] s3_araddr, s3_awaddr; wire [7:0] s3_arlen, s3_awlen; \
        wire [2:0] s3_arsize, s3_awsize, s3_arprot, s3_awprot; wire [1:0] s3_arburst, s3_awburst, s3_rresp, s3_bresp; \
        wire s3_arvalid, s3_arready, s3_awvalid, s3_awready, s3_rlast, s3_wlast, s3_rvalid, s3_rready, s3_wvalid, s3_wready, s3_bvalid, s3_bready; wire [DATA_WIDTH-1:0] s3_rdata, s3_wdata; wire [DATA_WIDTH/8-1:0] s3_wstrb;
    `define DECL_AXI_BUS_S4 \
        wire [ID_WIDTH-1:0] s4_arid, s4_awid, s4_bid, s4_rid; wire [ADDR_WIDTH-1:0] s4_araddr, s4_awaddr; wire [7:0] s4_arlen, s4_awlen; \
        wire [2:0] s4_arsize, s4_awsize, s4_arprot, s4_awprot; wire [1:0] s4_arburst, s4_awburst, s4_rresp, s4_bresp; \
        wire s4_arvalid, s4_arready, s4_awvalid, s4_awready, s4_rlast, s4_wlast, s4_rvalid, s4_rready, s4_wvalid, s4_wready, s4_bvalid, s4_bready; wire [DATA_WIDTH-1:0] s4_rdata, s4_wdata; wire [DATA_WIDTH/8-1:0] s4_wstrb;
    `define DECL_AXI_BUS_S5 \
        wire [ID_WIDTH-1:0] s5_arid, s5_awid, s5_bid, s5_rid; wire [ADDR_WIDTH-1:0] s5_araddr, s5_awaddr; wire [7:0] s5_arlen, s5_awlen; \
        wire [2:0] s5_arsize, s5_awsize, s5_arprot, s5_awprot; wire [1:0] s5_arburst, s5_awburst, s5_rresp, s5_bresp; \
        wire s5_arvalid, s5_arready, s5_awvalid, s5_awready, s5_rlast, s5_wlast, s5_rvalid, s5_rready, s5_wvalid, s5_wready, s5_bvalid, s5_bready; wire [DATA_WIDTH-1:0] s5_rdata, s5_wdata; wire [DATA_WIDTH/8-1:0] s5_wstrb;
    `DECL_AXI_BUS_S0
    `DECL_AXI_BUS_S1
    `DECL_AXI_BUS_S3
    `DECL_AXI_BUS_S4
    `DECL_AXI_BUS_S5

    axi4_crossbar_3m6s #(
        .DATA_WIDTH(DATA_WIDTH), .ADDR_WIDTH(ADDR_WIDTH), .ID_WIDTH(ID_WIDTH),
        .S0_BASE(S0_BASE), .S0_MASK(S0_MASK),
        .S1_BASE(S1_BASE), .S1_MASK(S1_MASK),
        .S2_BASE(S2_BASE), .S2_MASK(S2_MASK),
        .S3_BASE(S3_BASE), .S3_MASK(S3_MASK),
        .S4_BASE(S4_BASE), .S4_MASK(S4_MASK),
        .S5_BASE(S5_BASE), .S5_MASK(S5_MASK)
    ) u_crossbar (
        .clk(clk), .rst_n(fabric_rst_n),
        // Masters
        .M0_AXI_ARID(m0_arid), .M0_AXI_ARADDR(m0_araddr), .M0_AXI_ARLEN(m0_arlen), .M0_AXI_ARSIZE(m0_arsize), .M0_AXI_ARBURST(m0_arburst), .M0_AXI_ARPROT(m0_arprot), .M0_AXI_ARVALID(m0_arvalid), .M0_AXI_ARREADY(m0_arready),
        .M0_AXI_RID(m0_rid), .M0_AXI_RDATA(m0_rdata), .M0_AXI_RRESP(m0_rresp), .M0_AXI_RLAST(m0_rlast), .M0_AXI_RVALID(m0_rvalid), .M0_AXI_RREADY(m0_rready),
        .M0_AXI_AWID(m0_awid), .M0_AXI_AWADDR(m0_awaddr), .M0_AXI_AWLEN(m0_awlen), .M0_AXI_AWSIZE(m0_awsize), .M0_AXI_AWBURST(m0_awburst), .M0_AXI_AWPROT(m0_awprot), .M0_AXI_AWVALID(m0_awvalid), .M0_AXI_AWREADY(m0_awready),
        .M0_AXI_WDATA(m0_wdata), .M0_AXI_WSTRB(m0_wstrb), .M0_AXI_WLAST(m0_wlast), .M0_AXI_WVALID(m0_wvalid), .M0_AXI_WREADY(m0_wready),
        .M0_AXI_BID(m0_bid), .M0_AXI_BRESP(m0_bresp), .M0_AXI_BVALID(m0_bvalid), .M0_AXI_BREADY(m0_bready),

        .M1_AXI_ARID(m1_arid), .M1_AXI_ARADDR(m1_araddr), .M1_AXI_ARLEN(m1_arlen), .M1_AXI_ARSIZE(m1_arsize), .M1_AXI_ARBURST(m1_arburst), .M1_AXI_ARPROT(m1_arprot), .M1_AXI_ARVALID(m1_arvalid), .M1_AXI_ARREADY(m1_arready),
        .M1_AXI_RID(m1_rid), .M1_AXI_RDATA(m1_rdata), .M1_AXI_RRESP(m1_rresp), .M1_AXI_RLAST(m1_rlast), .M1_AXI_RVALID(m1_rvalid), .M1_AXI_RREADY(m1_rready),
        .M1_AXI_AWID(m1_awid), .M1_AXI_AWADDR(m1_awaddr), .M1_AXI_AWLEN(m1_awlen), .M1_AXI_AWSIZE(m1_awsize), .M1_AXI_AWBURST(m1_awburst), .M1_AXI_AWPROT(m1_awprot), .M1_AXI_AWVALID(m1_awvalid), .M1_AXI_AWREADY(m1_awready),
        .M1_AXI_WDATA(m1_wdata), .M1_AXI_WSTRB(m1_wstrb), .M1_AXI_WLAST(m1_wlast), .M1_AXI_WVALID(m1_wvalid), .M1_AXI_WREADY(m1_wready),
        .M1_AXI_BID(m1_bid), .M1_AXI_BRESP(m1_bresp), .M1_AXI_BVALID(m1_bvalid), .M1_AXI_BREADY(m1_bready),

        .M2_AXI_ARID(m2_arid), .M2_AXI_ARADDR(m2_araddr), .M2_AXI_ARLEN(m2_arlen), .M2_AXI_ARSIZE(m2_arsize), .M2_AXI_ARBURST(m2_arburst), .M2_AXI_ARPROT(m2_arprot), .M2_AXI_ARVALID(m2_arvalid), .M2_AXI_ARREADY(m2_arready),
        .M2_AXI_RID(m2_rid), .M2_AXI_RDATA(m2_rdata), .M2_AXI_RRESP(m2_rresp), .M2_AXI_RLAST(m2_rlast), .M2_AXI_RVALID(m2_rvalid), .M2_AXI_RREADY(m2_rready),
        .M2_AXI_AWID(m2_awid), .M2_AXI_AWADDR(m2_awaddr), .M2_AXI_AWLEN(m2_awlen), .M2_AXI_AWSIZE(m2_awsize), .M2_AXI_AWBURST(m2_awburst), .M2_AXI_AWPROT(m2_awprot), .M2_AXI_AWVALID(m2_awvalid), .M2_AXI_AWREADY(m2_awready),
        .M2_AXI_WDATA(m2_wdata), .M2_AXI_WSTRB(m2_wstrb), .M2_AXI_WLAST(m2_wlast), .M2_AXI_WVALID(m2_wvalid), .M2_AXI_WREADY(m2_wready),
        .M2_AXI_BID(m2_bid), .M2_AXI_BRESP(m2_bresp), .M2_AXI_BVALID(m2_bvalid), .M2_AXI_BREADY(m2_bready),

        // Slaves
        .S0_AXI_ARID(s0_arid), .S0_AXI_ARADDR(s0_araddr), .S0_AXI_ARLEN(s0_arlen), .S0_AXI_ARSIZE(s0_arsize), .S0_AXI_ARBURST(s0_arburst), .S0_AXI_ARPROT(s0_arprot), .S0_AXI_ARVALID(s0_arvalid), .S0_AXI_ARREADY(s0_arready),
        .S0_AXI_RID(s0_rid), .S0_AXI_RDATA(s0_rdata), .S0_AXI_RRESP(s0_rresp), .S0_AXI_RLAST(s0_rlast), .S0_AXI_RVALID(s0_rvalid), .S0_AXI_RREADY(s0_rready),
        .S0_AXI_AWID(s0_awid), .S0_AXI_AWADDR(s0_awaddr), .S0_AXI_AWLEN(s0_awlen), .S0_AXI_AWSIZE(s0_awsize), .S0_AXI_AWBURST(s0_awburst), .S0_AXI_AWPROT(s0_awprot), .S0_AXI_AWVALID(s0_awvalid), .S0_AXI_AWREADY(s0_awready),
        .S0_AXI_WDATA(s0_wdata), .S0_AXI_WSTRB(s0_wstrb), .S0_AXI_WLAST(s0_wlast), .S0_AXI_WVALID(s0_wvalid), .S0_AXI_WREADY(s0_wready),
        .S0_AXI_BID(s0_bid), .S0_AXI_BRESP(s0_bresp), .S0_AXI_BVALID(s0_bvalid), .S0_AXI_BREADY(s0_bready),

        .S1_AXI_ARID(s1_arid), .S1_AXI_ARADDR(s1_araddr), .S1_AXI_ARLEN(s1_arlen), .S1_AXI_ARSIZE(s1_arsize), .S1_AXI_ARBURST(s1_arburst), .S1_AXI_ARPROT(s1_arprot), .S1_AXI_ARVALID(s1_arvalid), .S1_AXI_ARREADY(s1_arready),
        .S1_AXI_RID(s1_rid), .S1_AXI_RDATA(s1_rdata), .S1_AXI_RRESP(s1_rresp), .S1_AXI_RLAST(s1_rlast), .S1_AXI_RVALID(s1_rvalid), .S1_AXI_RREADY(s1_rready),
        .S1_AXI_AWID(s1_awid), .S1_AXI_AWADDR(s1_awaddr), .S1_AXI_AWLEN(s1_awlen), .S1_AXI_AWSIZE(s1_awsize), .S1_AXI_AWBURST(s1_awburst), .S1_AXI_AWPROT(s1_awprot), .S1_AXI_AWVALID(s1_awvalid), .S1_AXI_AWREADY(s1_awready),
        .S1_AXI_WDATA(s1_wdata), .S1_AXI_WSTRB(s1_wstrb), .S1_AXI_WLAST(s1_wlast), .S1_AXI_WVALID(s1_wvalid), .S1_AXI_WREADY(s1_wready),
        .S1_AXI_BID(s1_bid), .S1_AXI_BRESP(s1_bresp), .S1_AXI_BVALID(s1_bvalid), .S1_AXI_BREADY(s1_bready),

        .S2_AXI_ARID(s2_arid), .S2_AXI_ARADDR(s2_araddr), .S2_AXI_ARLEN(s2_arlen), .S2_AXI_ARSIZE(s2_arsize), .S2_AXI_ARBURST(s2_arburst), .S2_AXI_ARPROT(s2_arprot), .S2_AXI_ARVALID(s2_arvalid), .S2_AXI_ARREADY(s2_arready),
        .S2_AXI_RID(s2_rid), .S2_AXI_RDATA(s2_rdata), .S2_AXI_RRESP(s2_rresp), .S2_AXI_RLAST(s2_rlast), .S2_AXI_RVALID(s2_rvalid), .S2_AXI_RREADY(s2_rready),
        .S2_AXI_AWID(s2_awid), .S2_AXI_AWADDR(s2_awaddr), .S2_AXI_AWLEN(s2_awlen), .S2_AXI_AWSIZE(s2_awsize), .S2_AXI_AWBURST(s2_awburst), .S2_AXI_AWPROT(s2_awprot), .S2_AXI_AWVALID(s2_awvalid), .S2_AXI_AWREADY(s2_awready),
        .S2_AXI_WDATA(s2_wdata), .S2_AXI_WSTRB(s2_wstrb), .S2_AXI_WLAST(s2_wlast), .S2_AXI_WVALID(s2_wvalid), .S2_AXI_WREADY(s2_wready),
        .S2_AXI_BID(s2_bid), .S2_AXI_BRESP(s2_bresp), .S2_AXI_BVALID(s2_bvalid), .S2_AXI_BREADY(s2_bready),

        .S3_AXI_ARID(s3_arid), .S3_AXI_ARADDR(s3_araddr), .S3_AXI_ARLEN(s3_arlen), .S3_AXI_ARSIZE(s3_arsize), .S3_AXI_ARBURST(s3_arburst), .S3_AXI_ARPROT(s3_arprot), .S3_AXI_ARVALID(s3_arvalid), .S3_AXI_ARREADY(s3_arready),
        .S3_AXI_RID(s3_rid), .S3_AXI_RDATA(s3_rdata), .S3_AXI_RRESP(s3_rresp), .S3_AXI_RLAST(s3_rlast), .S3_AXI_RVALID(s3_rvalid), .S3_AXI_RREADY(s3_rready),
        .S3_AXI_AWID(s3_awid), .S3_AXI_AWADDR(s3_awaddr), .S3_AXI_AWLEN(s3_awlen), .S3_AXI_AWSIZE(s3_awsize), .S3_AXI_AWBURST(s3_awburst), .S3_AXI_AWPROT(s3_awprot), .S3_AXI_AWVALID(s3_awvalid), .S3_AXI_AWREADY(s3_awready),
        .S3_AXI_WDATA(s3_wdata), .S3_AXI_WSTRB(s3_wstrb), .S3_AXI_WLAST(s3_wlast), .S3_AXI_WVALID(s3_wvalid), .S3_AXI_WREADY(s3_wready),
        .S3_AXI_BID(s3_bid), .S3_AXI_BRESP(s3_bresp), .S3_AXI_BVALID(s3_bvalid), .S3_AXI_BREADY(s3_bready),

        .S4_AXI_ARID(s4_arid), .S4_AXI_ARADDR(s4_araddr), .S4_AXI_ARLEN(s4_arlen), .S4_AXI_ARSIZE(s4_arsize), .S4_AXI_ARBURST(s4_arburst), .S4_AXI_ARPROT(s4_arprot), .S4_AXI_ARVALID(s4_arvalid), .S4_AXI_ARREADY(s4_arready),
        .S4_AXI_RID(s4_rid), .S4_AXI_RDATA(s4_rdata), .S4_AXI_RRESP(s4_rresp), .S4_AXI_RLAST(s4_rlast), .S4_AXI_RVALID(s4_rvalid), .S4_AXI_RREADY(s4_rready),
        .S4_AXI_AWID(s4_awid), .S4_AXI_AWADDR(s4_awaddr), .S4_AXI_AWLEN(s4_awlen), .S4_AXI_AWSIZE(s4_awsize), .S4_AXI_AWBURST(s4_awburst), .S4_AXI_AWPROT(s4_awprot), .S4_AXI_AWVALID(s4_awvalid), .S4_AXI_AWREADY(s4_awready),
        .S4_AXI_WDATA(s4_wdata), .S4_AXI_WSTRB(s4_wstrb), .S4_AXI_WLAST(s4_wlast), .S4_AXI_WVALID(s4_wvalid), .S4_AXI_WREADY(s4_wready),
        .S4_AXI_BID(s4_bid), .S4_AXI_BRESP(s4_bresp), .S4_AXI_BVALID(s4_bvalid), .S4_AXI_BREADY(s4_bready),

        .S5_AXI_ARID(s5_arid), .S5_AXI_ARADDR(s5_araddr), .S5_AXI_ARLEN(s5_arlen), .S5_AXI_ARSIZE(s5_arsize), .S5_AXI_ARBURST(s5_arburst), .S5_AXI_ARPROT(s5_arprot), .S5_AXI_ARVALID(s5_arvalid), .S5_AXI_ARREADY(s5_arready),
        .S5_AXI_RID(s5_rid), .S5_AXI_RDATA(s5_rdata), .S5_AXI_RRESP(s5_rresp), .S5_AXI_RLAST(s5_rlast), .S5_AXI_RVALID(s5_rvalid), .S5_AXI_RREADY(s5_rready),
        .S5_AXI_AWID(s5_awid), .S5_AXI_AWADDR(s5_awaddr), .S5_AXI_AWLEN(s5_awlen), .S5_AXI_AWSIZE(s5_awsize), .S5_AXI_AWBURST(s5_awburst), .S5_AXI_AWPROT(s5_awprot), .S5_AXI_AWVALID(s5_awvalid), .S5_AXI_AWREADY(s5_awready),
        .S5_AXI_WDATA(s5_wdata), .S5_AXI_WSTRB(s5_wstrb), .S5_AXI_WLAST(s5_wlast), .S5_AXI_WVALID(s5_wvalid), .S5_AXI_WREADY(s5_wready),
        .S5_AXI_BID(s5_bid), .S5_AXI_BRESP(s5_bresp), .S5_AXI_BVALID(s5_bvalid), .S5_AXI_BREADY(s5_bready)
    );

    // ========================================================================
    // 8. Slaves Instantiations
    // ========================================================================

    // S0: IMEM
    inst_mem_axi_slave #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH), .ID_WIDTH(ID_WIDTH), .MEM_SIZE(IMEM_SIZE), .MEM_INIT_FILE(IMEM_INIT_FILE)) u_imem (
        .clk(clk), .rst_n(fabric_rst_n),
        .boot_we(imem_boot_we), .boot_addr(imem_boot_addr), .boot_wdata(imem_boot_wdata),
        .S_AXI_AWID(s0_awid), .S_AXI_AWADDR(s0_awaddr), .S_AXI_AWLEN(s0_awlen), .S_AXI_AWSIZE(s0_awsize), .S_AXI_AWBURST(s0_awburst), .S_AXI_AWPROT(s0_awprot), .S_AXI_AWVALID(s0_awvalid), .S_AXI_AWREADY(s0_awready),
        .S_AXI_WDATA(s0_wdata), .S_AXI_WSTRB(s0_wstrb), .S_AXI_WLAST(s0_wlast), .S_AXI_WVALID(s0_wvalid), .S_AXI_WREADY(s0_wready),
        .S_AXI_BID(s0_bid), .S_AXI_BRESP(s0_bresp), .S_AXI_BVALID(s0_bvalid), .S_AXI_BREADY(s0_bready),
        .S_AXI_ARID(s0_arid), .S_AXI_ARADDR(s0_araddr), .S_AXI_ARLEN(s0_arlen), .S_AXI_ARSIZE(s0_arsize), .S_AXI_ARBURST(s0_arburst), .S_AXI_ARPROT(s0_arprot), .S_AXI_ARVALID(s0_arvalid), .S_AXI_ARREADY(s0_arready),
        .S_AXI_RID(s0_rid), .S_AXI_RDATA(s0_rdata), .S_AXI_RRESP(s0_rresp), .S_AXI_RLAST(s0_rlast), .S_AXI_RVALID(s0_rvalid), .S_AXI_RREADY(s0_rready),
        .fetch_req(direct_imem_req), .fetch_addr(direct_imem_addr),
        .fetch_data(direct_imem_data), .fetch_valid(direct_imem_valid)
    );

    // S1: DMEM
    data_mem_axi4_slave #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH), .ID_WIDTH(ID_WIDTH), .MEM_SIZE(DMEM_SIZE)) u_dmem (
        .clk(clk), .rst_n(fabric_rst_n),
        .S_AXI_AWID(s1_awid), .S_AXI_AWADDR(s1_awaddr), .S_AXI_AWLEN(s1_awlen), .S_AXI_AWSIZE(s1_awsize), .S_AXI_AWBURST(s1_awburst), .S_AXI_AWPROT(s1_awprot), .S_AXI_AWVALID(s1_awvalid), .S_AXI_AWREADY(s1_awready),
        .S_AXI_WDATA(s1_wdata), .S_AXI_WSTRB(s1_wstrb), .S_AXI_WLAST(s1_wlast), .S_AXI_WVALID(s1_wvalid), .S_AXI_WREADY(s1_wready),
        .S_AXI_BID(s1_bid), .S_AXI_BRESP(s1_bresp), .S_AXI_BVALID(s1_bvalid), .S_AXI_BREADY(s1_bready),
        .S_AXI_ARID(s1_arid), .S_AXI_ARADDR(s1_araddr), .S_AXI_ARLEN(s1_arlen), .S_AXI_ARSIZE(s1_arsize), .S_AXI_ARBURST(s1_arburst), .S_AXI_ARPROT(s1_arprot), .S_AXI_ARVALID(s1_arvalid), .S_AXI_ARREADY(s1_arready),
        .S_AXI_RID(s1_rid), .S_AXI_RDATA(s1_rdata), .S_AXI_RRESP(s1_rresp), .S_AXI_RLAST(s1_rlast), .S_AXI_RVALID(s1_rvalid), .S_AXI_RREADY(s1_rready)
    );

    // S3: SoC Control (Stats & Soft Reset)
    soc_ctrl_slave #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH), .ID_WIDTH(ID_WIDTH)) u_soc_ctrl (
        .clk(clk), .rst_n(fabric_rst_n),
        .S_AXI_AWID(s3_awid), .S_AXI_AWADDR(s3_awaddr), .S_AXI_AWLEN(s3_awlen), .S_AXI_AWSIZE(s3_awsize), .S_AXI_AWBURST(s3_awburst), .S_AXI_AWPROT(s3_awprot), .S_AXI_AWVALID(s3_awvalid), .S_AXI_AWREADY(s3_awready),
        .S_AXI_WDATA(s3_wdata), .S_AXI_WSTRB(s3_wstrb), .S_AXI_WLAST(s3_wlast), .S_AXI_WVALID(s3_wvalid), .S_AXI_WREADY(s3_wready),
        .S_AXI_BID(s3_bid), .S_AXI_BRESP(s3_bresp), .S_AXI_BVALID(s3_bvalid), .S_AXI_BREADY(s3_bready),
        .S_AXI_ARID(s3_arid), .S_AXI_ARADDR(s3_araddr), .S_AXI_ARLEN(s3_arlen), .S_AXI_ARSIZE(s3_arsize), .S_AXI_ARBURST(s3_arburst), .S_AXI_ARPROT(s3_arprot), .S_AXI_ARVALID(s3_arvalid), .S_AXI_ARREADY(s3_arready),
        .S_AXI_RID(s3_rid), .S_AXI_RDATA(s3_rdata), .S_AXI_RRESP(s3_rresp), .S_AXI_RLAST(s3_rlast), .S_AXI_RVALID(s3_rvalid), .S_AXI_RREADY(s3_rready),
        .icache_hits(icache0_stat_hits + icache1_stat_hits),
        .icache_misses(icache0_stat_misses + icache1_stat_misses),
        .dcache_hits(dcache0_stat_hits + dcache1_stat_hits),
        .dcache_misses(dcache0_stat_misses + dcache1_stat_misses),
        .dcache_writes(dcache0_stat_writes + dcache1_stat_writes),
        .ascon_irq(ascon_irq), .uart_irq(uart_irq), .gpio_irq(1'b0), .spi_irq(1'b0), .timer_irq(timer_irq), .wdt_irq(1'b0),
        .perf_stall_in(cpu0_perf_stall | cpu1_perf_stall),
        .perf_instr_ret_in(cpu0_perf_instr_ret | cpu1_perf_instr_ret),
        .power_eco_idle(power_eco_idle),
        .power_active_cycles(power_active_cycles), .power_idle_cycles(power_idle_cycles),
        .power_ascon_busy_cycles(power_ascon_busy_cycles), .power_wake_count(power_wake_count),
        .power_eco_mode(power_eco_mode), .power_counter_clear(power_counter_clear),
        .power_counter_enable(power_counter_enable),
        .irq_out(), .soft_rst_pulse(soft_rst_pulse)
    );

    // S4: CLINT
    clint #(.ADDR_WIDTH(ADDR_WIDTH), .DATA_WIDTH(DATA_WIDTH), .ID_WIDTH(ID_WIDTH)) u_clint (
        .clk(clk), .rst_n(fabric_rst_n),
        .mtime_tick(mtime_tick),
        .S_AXI_AWID(s4_awid), .S_AXI_AWADDR(s4_awaddr), .S_AXI_AWLEN(s4_awlen), .S_AXI_AWSIZE(s4_awsize), .S_AXI_AWBURST(s4_awburst), .S_AXI_AWPROT(s4_awprot), .S_AXI_AWVALID(s4_awvalid), .S_AXI_AWREADY(s4_awready),
        .S_AXI_WDATA(s4_wdata), .S_AXI_WSTRB(s4_wstrb), .S_AXI_WLAST(s4_wlast), .S_AXI_WVALID(s4_wvalid), .S_AXI_WREADY(s4_wready),
        .S_AXI_BID(s4_bid), .S_AXI_BRESP(s4_bresp), .S_AXI_BVALID(s4_bvalid), .S_AXI_BREADY(s4_bready),
        .S_AXI_ARID(s4_arid), .S_AXI_ARADDR(s4_araddr), .S_AXI_ARLEN(s4_arlen), .S_AXI_ARSIZE(s4_arsize), .S_AXI_ARBURST(s4_arburst), .S_AXI_ARPROT(s4_arprot), .S_AXI_ARVALID(s4_arvalid), .S_AXI_ARREADY(s4_arready),
        .S_AXI_RID(s4_rid), .S_AXI_RDATA(s4_rdata), .S_AXI_RRESP(s4_rresp), .S_AXI_RLAST(s4_rlast), .S_AXI_RVALID(s4_rvalid), .S_AXI_RREADY(s4_rready),
        .timer_irq(timer_irq), .sw_irq(sw_irq)
    );

    // S5: UART
    // Gateway responses carry ciphertext and tag bursts; keep the peripheral
    // FIFO deep enough that firmware can enqueue a complete small frame before
    // the 115200-baud serializer drains it.
    // Long UART packet simulation accelerates baud timing. Give only the
    // simulation build enough buffering to avoid an artificial overflow while
    // firmware performs DMEM stores; the PYNQ wrapper sets SIM_MODE=0 and
    // retains the measured board configuration of 64 RX entries.
    uart_top #(.AXI_ADDR_WIDTH(ADDR_WIDTH), .AXI_DATA_WIDTH(DATA_WIDTH), .AXI_ID_WIDTH(ID_WIDTH),
               .TX_FIFO_DEPTH(128), .RX_FIFO_DEPTH(SIM_MODE ? 2048 : 64),
               .DEFAULT_BAUD_DIV(UART_BAUD_DIV)) u_uart (
        .clk(clk), .rst_n(fabric_rst_n & boot_done),
        .s_axi_awid(s5_awid), .s_axi_awaddr(s5_awaddr), .s_axi_awlen(s5_awlen), .s_axi_awsize(s5_awsize), .s_axi_awburst(s5_awburst), .s_axi_awvalid(s5_awvalid), .s_axi_awready(s5_awready),
        .s_axi_wdata(s5_wdata), .s_axi_wstrb(s5_wstrb), .s_axi_wlast(s5_wlast), .s_axi_wvalid(s5_wvalid), .s_axi_wready(s5_wready),
        .s_axi_bid(s5_bid), .s_axi_bresp(s5_bresp), .s_axi_bvalid(s5_bvalid), .s_axi_bready(s5_bready),
        .s_axi_arid(s5_arid), .s_axi_araddr(s5_araddr), .s_axi_arlen(s5_arlen), .s_axi_arsize(s5_arsize), .s_axi_arburst(s5_arburst), .s_axi_arvalid(s5_arvalid), .s_axi_arready(s5_arready),
        .s_axi_rid(s5_rid), .s_axi_rdata(s5_rdata), .s_axi_rresp(s5_rresp), .s_axi_rlast(s5_rlast), .s_axi_rvalid(s5_rvalid), .s_axi_rready(s5_rready),
        .uart_tx(uart_tx), .uart_rx(uart_rx),
        .irq_out(uart_irq), .tx_irq_out(), .rx_irq_out(), .uart_active(uart_active), .rx_pending(uart_rx_pending),
        .tx_dma_req(), .rx_dma_req(),
        .clk_aon(clk_aon), .aon_rst_n(aon_rst_n),
        .wake_ack(uart_wake_ack), .uart_wake_req(uart_wake_req)
    );

    h3_power_manager u_power_manager (
        .clk(clk), .rst_n(fabric_rst_n),
        .eco_mode(power_eco_mode), .counter_clear(power_counter_clear),
        .counter_enable(power_counter_enable),
        .cpu_wfi(cpu0_wfi), .uart_active(uart_active), .ascon_busy(ascon_busy_o),
        .uart_irq(uart_irq), .ascon_irq(ascon_irq), .eco_idle(power_eco_idle),
        .active_cycles(power_active_cycles), .idle_cycles(power_idle_cycles),
        .ascon_busy_cycles(power_ascon_busy_cycles), .wake_count(power_wake_count)
    );

    assign cpu_wfi_o     = cpu0_wfi;
    assign uart_active_o = uart_active;
    assign aon_wake_req_o = uart_wake_req;
    assign aon_wake_ack_o = uart_wake_ack;
    assign aon_wake_pending_o = aon_wake_pending;
    assign aon_reset_released_o = aon_reset_released;
    assign cpu_gate_request_o = cpu_gate_request;
    assign cpu_clock_enabled_o = cpu_clock_enabled;

endmodule
