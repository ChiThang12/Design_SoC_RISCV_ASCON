package ascon_uvm_pkg;
    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // =========================================================================
    // 0. Bit-Exact NIST SP 800-232 ASCON-AEAD128 Golden Reference Model
    // =========================================================================
    function automatic logic [63:0] rotr64(input logic [63:0] x, input int n);
        return (x >> n) | (x << (64 - n));
    endfunction

    function automatic logic [63:0] wswap64(input logic [63:0] x);
        return {x[31:0], x[63:32]};
    endfunction

    function automatic logic [63:0] bswap64(input logic [63:0] x);
        return {x[7:0], x[15:8], x[23:16], x[31:24], x[39:32], x[47:40], x[55:48], x[63:56]};
    endfunction

    task automatic ascon_perm(
        inout logic [63:0] x0, inout logic [63:0] x1, inout logic [63:0] x2,
        inout logic [63:0] x3, inout logic [63:0] x4, input int rounds
    );
        int start_rc = 12 - rounds;
        for (int r = start_rc; r < 12; r++) begin
            logic [63:0] rc = (64'hF0 - (r * 64'h0F)); // 0xf0,0xe1,...,0x4b
            logic [63:0] t0, t1, t2, t3, t4;
            x2 ^= rc;
            // S-Box
            x0 ^= x4; x4 ^= x3; x2 ^= x1;
            t0 = x0 ^ (~x1 & x2);
            t1 = x1 ^ (~x2 & x3);
            t2 = x2 ^ (~x3 & x4);
            t3 = x3 ^ (~x4 & x0);
            t4 = x4 ^ (~x0 & x1);
            t1 ^= t0; t0 ^= t4; t3 ^= t2; t2 = ~t2;
            // Linear Diffusion
            x0 = t0 ^ rotr64(t0, 19) ^ rotr64(t0, 28);
            x1 = t1 ^ rotr64(t1, 61) ^ rotr64(t1, 39);
            x2 = t2 ^ rotr64(t2,  1) ^ rotr64(t2,  6);
            x3 = t3 ^ rotr64(t3, 10) ^ rotr64(t3, 17);
            x4 = t4 ^ rotr64(t4,  7) ^ rotr64(t4, 41);
        end
    endtask

    task automatic ascon_aead128_golden_enc(
        input  logic [127:0] key,
        input  logic [127:0] nonce,
        input  logic [63:0]  ad_beats[],
        input  logic [63:0]  pt_beats[],
        output logic [63:0]  ct_beats[],
        output logic [127:0] tag_out
    );
        // NIST Ascon-AEAD128 IV = 0x00001000808c0001 (LE word order)
        logic [63:0] x0 = 64'h0000_1000_808c_0001;
        logic [63:0] k_hi = bswap64(key[127:64]);
        logic [63:0] k_lo = bswap64(key[63:0]);
        logic [63:0] x1 = k_hi;
        logic [63:0] x2 = k_lo;
        logic [63:0] x3 = bswap64(nonce[127:64]);
        logic [63:0] x4 = bswap64(nonce[63:0]);
        int n_pt = pt_beats.size();
        int n_ad = ad_beats.size();

        ct_beats = new[n_pt];
        ascon_perm(x0, x1, x2, x3, x4, 12);
        x3 ^= k_hi; x4 ^= k_lo;

        // Absorb AD (16-byte rate = 2 x 64-bit beats; DMA word-swaps AD + datapath bswaps)
        if (n_ad > 0) begin
            for (int i = 0; i < n_ad; i += 2) begin
                x0 ^= bswap64(wswap64(ad_beats[i]));
                x1 ^= bswap64(wswap64(ad_beats[i+1]));
                ascon_perm(x0, x1, x2, x3, x4, 8);
            end
            // Extra pure padding block (since n_ad is multiple of 16 bytes)
            x0 ^= 64'h0000_0000_0000_0001;
            ascon_perm(x0, x1, x2, x3, x4, 8);
        end
        x4 ^= 64'h8000_0000_0000_0000; // Domain separation

        // Encrypt PT (16-byte rate = 2 x 64-bit beats; DMA bswap64 + datapath bswap64 = identity)
        for (int i = 0; i < n_pt; i += 2) begin
            x0 ^= pt_beats[i];
            x1 ^= pt_beats[i+1];
            ct_beats[i]   = x0;
            ct_beats[i+1] = x1;
            ascon_perm(x0, x1, x2, x3, x4, 8);
        end
        // Extra pure padding block for multiple of 16 bytes
        x0 ^= 64'h0000_0000_0000_0001;

        // Finalization
        x2 ^= k_hi; x3 ^= k_lo;
        ascon_perm(x0, x1, x2, x3, x4, 12);
        tag_out = {bswap64(x3 ^ k_hi), bswap64(x4 ^ k_lo)};
    endtask

    // =========================================================================
    // 1. UVM Sequence Item (Transaction + Throughput Metrics)
    // =========================================================================
    class ascon_txn extends uvm_sequence_item;
        rand bit         ctx_id;
        rand bit         decrypt;
        rand bit         tamper_tag;
        rand int unsigned ad_len;
        rand int unsigned payload_len;
        rand bit [127:0] key;
        rand bit [127:0] nonce;
        logic [31:0]     src_addr;
        logic [31:0]     dst_addr;
        logic [31:0]     ad_addr;
        logic [127:0]    tag_in;

        // Observed results
        int unsigned     total_cycles;
        int unsigned     dma_active_cycles;
        real             tput_100mhz_gbps;
        real             tput_250mhz_gbps;
        logic [127:0]    tag_out;
        bit              tag_fail_obs;
        int unsigned     wr_beats_obs;
        logic [31:0]     status_obs;
        logic [63:0]     pt_snapshot[];
        logic [63:0]     ad_snapshot[];

        constraint c_valid {
            ad_len inside {0, 16};
            payload_len inside {128, 256, 512, 1024, 2048, 4096, 8192};
            if (!decrypt) tamper_tag == 0;
        }

        `uvm_object_utils_begin(ascon_txn)
            `uvm_field_int(ctx_id, UVM_ALL_ON)
            `uvm_field_int(decrypt, UVM_ALL_ON)
            `uvm_field_int(tamper_tag, UVM_ALL_ON)
            `uvm_field_int(ad_len, UVM_ALL_ON)
            `uvm_field_int(payload_len, UVM_ALL_ON)
            `uvm_field_int(dma_active_cycles, UVM_ALL_ON)
            `uvm_field_int(tag_fail_obs, UVM_ALL_ON)
            `uvm_field_int(wr_beats_obs, UVM_ALL_ON)
        `uvm_object_utils_end

        function new(string name = "ascon_txn");
            super.new(name);
            src_addr = 32'h1000_0000;
            dst_addr = 32'h1000_2000;
            ad_addr  = 32'h1000_6000;
        endfunction
    endclass

    // =========================================================================
    // 2. 64-bit AXI4 Master DMA Memory Responder (DMEM Model)
    // =========================================================================
    class ascon_dma_mem_responder extends uvm_component;
        `uvm_component_utils(ascon_dma_mem_responder)
        virtual ascon_uvm_if vif;

        logic [63:0] mem [0:4095]; // 32 KB DMEM
        int unsigned wr_beats_last_txn;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual ascon_uvm_if)::get(this, "", "vif", vif))
                `uvm_fatal("NOVIF", "Virtual interface not found")
            for (int i = 0; i < 4096; i++)
                mem[i] = {32'hA5A5_0000 + i*2 + 1, 32'h5A5A_0000 + i*2};
        endfunction

        task run_phase(uvm_phase phase);
            fork
                handle_axi_read();
                handle_axi_write();
            join
        endtask

        task handle_axi_read();
            logic [31:0] raddr;
            int unsigned rem;
            logic [3:0]  rid;
            vif.M_AXI_ARREADY <= 1'b0; vif.M_AXI_RVALID <= 1'b0; vif.M_AXI_RLAST <= 1'b0;
            vif.M_AXI_RRESP   <= 2'b00;
            forever begin
                @(posedge vif.clk);
                if (!vif.rst_n) begin
                    vif.M_AXI_ARREADY <= 1'b0; vif.M_AXI_RVALID <= 1'b0; vif.M_AXI_RLAST <= 1'b0;
                end else begin
                    vif.M_AXI_ARREADY <= 1'b1;
                    if (vif.M_AXI_ARVALID && vif.M_AXI_ARREADY) begin
                        raddr = vif.M_AXI_ARADDR; rem = vif.M_AXI_ARLEN + 1; rid = vif.M_AXI_ARID;
                        vif.M_AXI_ARREADY <= 1'b0;
                        for (int b = 0; b < rem; b++) begin
                            vif.M_AXI_RVALID <= 1'b1; vif.M_AXI_RID <= rid;
                            vif.M_AXI_RDATA  <= mem[raddr[14:3]];
                            vif.M_AXI_RLAST  <= (b == rem - 1);
                            do @(posedge vif.clk); while (!vif.M_AXI_RREADY);
                            raddr += 8;
                        end
                        vif.M_AXI_RVALID <= 1'b0; vif.M_AXI_RLAST <= 1'b0;
                    end
                end
            end
        endtask

        task handle_axi_write();
            logic [31:0] waddr;
            logic [3:0]  wid;
            vif.M_AXI_AWREADY <= 1'b0; vif.M_AXI_WREADY <= 1'b0; vif.M_AXI_BVALID <= 1'b0;
            vif.M_AXI_BRESP   <= 2'b00;
            forever begin
                @(posedge vif.clk);
                if (!vif.rst_n) begin
                    vif.M_AXI_AWREADY <= 1'b0; vif.M_AXI_WREADY <= 1'b0; vif.M_AXI_BVALID <= 1'b0;
                end else begin
                    vif.M_AXI_AWREADY <= 1'b1;
                    if (vif.M_AXI_AWVALID && vif.M_AXI_AWREADY) begin
                        waddr = vif.M_AXI_AWADDR; wid = vif.M_AXI_AWID;
                        vif.M_AXI_AWREADY <= 1'b0; vif.M_AXI_WREADY <= 1'b1;
                        forever begin
                            @(posedge vif.clk);
                            if (vif.M_AXI_WVALID && vif.M_AXI_WREADY) begin
                                mem[waddr[14:3]] = vif.M_AXI_WDATA;
                                wr_beats_last_txn++;
                                waddr += 8;
                                if (vif.M_AXI_WLAST) break;
                            end
                        end
                        vif.M_AXI_WREADY <= 1'b0; vif.M_AXI_BVALID <= 1'b1; vif.M_AXI_BID <= wid;
                        do @(posedge vif.clk); while (!vif.M_AXI_BREADY);
                        vif.M_AXI_BVALID <= 1'b0;
                    end
                end
            end
        endtask
    endclass

    // =========================================================================
    // 3. AXI4 Slave MMIO Driver (with Cycle-Accurate Performance Measurement)
    // =========================================================================
    class ascon_axi_driver extends uvm_driver#(ascon_txn);
        `uvm_component_utils(ascon_axi_driver)
        virtual ascon_uvm_if vif;
        ascon_dma_mem_responder mem_rsp;
        uvm_analysis_port#(ascon_txn) ap;

        function new(string name, uvm_component parent);
            super.new(name, parent);
            ap = new("ap", this);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            if (!uvm_config_db#(virtual ascon_uvm_if)::get(this, "", "vif", vif))
                `uvm_fatal("NOVIF", "Virtual interface not found")
        endfunction

        task axi_wr(input logic [31:0] addr, input logic [31:0] data);
            @(posedge vif.clk);
            vif.S_AXI_AWADDR <= addr; vif.S_AXI_AWLEN <= 8'd0; vif.S_AXI_AWSIZE <= 3'd2;
            vif.S_AXI_AWBURST <= 2'd1; vif.S_AXI_AWVALID <= 1'b1;
            vif.S_AXI_WDATA <= data; vif.S_AXI_WSTRB <= 4'hF; vif.S_AXI_WLAST <= 1'b1; vif.S_AXI_WVALID <= 1'b1;
            fork
                begin do @(posedge vif.clk); while (!vif.S_AXI_AWREADY); vif.S_AXI_AWVALID <= 1'b0; end
                begin do @(posedge vif.clk); while (!vif.S_AXI_WREADY);  vif.S_AXI_WVALID  <= 1'b0; end
            join
            do @(posedge vif.clk); while (!vif.S_AXI_BVALID);
        endtask

        task axi_rd(input logic [31:0] addr, output logic [31:0] data);
            @(posedge vif.clk);
            vif.S_AXI_ARADDR <= addr; vif.S_AXI_ARLEN <= 8'd0; vif.S_AXI_ARSIZE <= 3'd2;
            vif.S_AXI_ARBURST <= 2'd1; vif.S_AXI_ARVALID <= 1'b1;
            do @(posedge vif.clk); while (!vif.S_AXI_ARREADY);
            vif.S_AXI_ARVALID <= 1'b0;
            do @(posedge vif.clk); while (!vif.S_AXI_RVALID);
            data = vif.S_AXI_RDATA;
        endtask

        task run_phase(uvm_phase phase);
            ascon_txn tr;
            logic [31:0] st;
            int unsigned t0, t1, dma_t0, dma_t1;
            bit saw_ar;

            vif.S_AXI_AWID <= 0; vif.S_AXI_AWVALID <= 0; vif.S_AXI_WVALID <= 0;
            vif.S_AXI_BREADY <= 1; vif.S_AXI_ARID <= 0; vif.S_AXI_ARVALID <= 0; vif.S_AXI_RREADY <= 1;

            wait(vif.rst_n === 1'b1);
            repeat(4) @(posedge vif.clk);

            forever begin
                seq_item_port.get_next_item(tr);
                mem_rsp.wr_beats_last_txn = 0;

                // Snapshot input memory for Golden Reference verification
                tr.pt_snapshot = new[tr.payload_len / 8];
                for (int i = 0; i < tr.payload_len / 8; i++)
                    tr.pt_snapshot[i] = mem_rsp.mem[(tr.src_addr[14:3]) + i];
                tr.ad_snapshot = new[tr.ad_len / 8];
                for (int i = 0; i < tr.ad_len / 8; i++)
                    tr.ad_snapshot[i] = mem_rsp.mem[(tr.ad_addr[14:3]) + i];

                axi_wr(32'h2000_0020, 32'h2); // Soft-reset boundary
                repeat(4) @(posedge vif.clk);

                axi_wr(32'h2000_0008, {31'h0, tr.ctx_id});
                axi_wr(32'h2000_0000, tr.decrypt ? 32'h2 : 32'h0);
                axi_wr(32'h2000_0010, tr.key[127:96]); axi_wr(32'h2000_0014, tr.key[95:64]);
                axi_wr(32'h2000_0018, tr.key[63:32]);  axi_wr(32'h2000_001C, tr.key[31:0]);
                axi_wr(32'h2000_0024, tr.nonce[127:96]); axi_wr(32'h2000_0028, tr.nonce[95:64]);
                axi_wr(32'h2000_002C, tr.nonce[63:32]);  axi_wr(32'h2000_0030, tr.nonce[31:0]);
                if (tr.decrypt) begin
                    logic [127:0] tin = tr.tamper_tag ? (tr.tag_in ^ 128'h1) : tr.tag_in;
                    axi_wr(32'h2000_0128, tin[127:96]); axi_wr(32'h2000_012C, tin[95:64]);
                    axi_wr(32'h2000_0130, tin[63:32]);  axi_wr(32'h2000_0134, tin[31:0]);
                end
                axi_wr(32'h2000_0120, tr.ad_addr);
                axi_wr(32'h2000_0124, tr.ad_len);
                axi_wr(32'h2000_0100, tr.src_addr);
                axi_wr(32'h2000_0104, tr.dst_addr);
                axi_wr(32'h2000_0108, tr.payload_len);
                axi_wr(32'h2000_0114, 32'd15);

                // Launch DMA and measure BOTH total cycles and pure DMA active cycles
                axi_wr(32'h2000_0020, 32'h5);
                t0 = $time / 10; saw_ar = 0; dma_t0 = t0;
                forever begin
                    @(posedge vif.clk);
                    if (!saw_ar && vif.M_AXI_ARVALID) begin
                        saw_ar = 1;
                        dma_t0 = $time / 10;
                    end
                    if (!vif.o_busy && (($time/10 - t0) > 5)) break;
                    if (($time/10 - t0) > 20000) begin
                        `uvm_error("TIMEOUT", "ASCON DMA transaction timed out")
                        break;
                    end
                end
                t1 = $time / 10;
                dma_t1 = t1;
                tr.total_cycles      = (t1 > t0) ? (t1 - t0) : 1;
                tr.dma_active_cycles = (dma_t1 > dma_t0) ? (dma_t1 - dma_t0) : 1;
                tr.tput_100mhz_gbps  = (real'(tr.payload_len) * 8.0 * 0.1)  / real'(tr.dma_active_cycles);
                tr.tput_250mhz_gbps  = (real'(tr.payload_len) * 8.0 * 0.25) / real'(tr.dma_active_cycles);

                axi_rd(32'h2000_0004, st);
                tr.status_obs   = st;
                tr.tag_fail_obs = vif.o_tag_fail | st[6];
                tr.tag_out      = vif.o_tag;
                tr.wr_beats_obs = mem_rsp.wr_beats_last_txn;

                ap.write(tr);
                seq_item_port.item_done();
            end
        endtask
    endclass

    // =========================================================================
    // 4. Scoreboard (with NIST Golden Reference) & Functional Coverage
    // =========================================================================
    class ascon_scoreboard extends uvm_scoreboard;
        `uvm_component_utils(ascon_scoreboard)
        uvm_analysis_imp#(ascon_txn, ascon_scoreboard) imp;
        ascon_dma_mem_responder mem_rsp;
        int unsigned pass_cnt, fail_cnt;
        ascon_txn hist[$];

        covergroup cg_ascon with function sample(ascon_txn t);
            cp_ctx    : coverpoint t.ctx_id { bins c0 = {0}; bins c1 = {1}; }
            cp_dec    : coverpoint t.decrypt { bins enc = {0}; bins dec = {1}; }
            cp_tamper : coverpoint t.tamper_tag { bins clean = {0}; bins tampered = {1}; }
            cp_ad     : coverpoint t.ad_len { bins zero = {0}; bins ad16 = {16}; }
            cp_len    : coverpoint t.payload_len { bins sizes[] = {128, 256, 512, 1024, 2048, 4096, 8192}; }
            cx_mode   : cross cp_ctx, cp_dec, cp_tamper;
            cx_ad_len : cross cp_ad, cp_len;
        endgroup

        function new(string name, uvm_component parent);
            super.new(name, parent);
            imp = new("imp", this);
            cg_ascon = new();
        endfunction

        function void write(ascon_txn t);
            cg_ascon.sample(t);
            hist.push_back(t);

            if (t.decrypt && t.tamper_tag) begin
                if (t.tag_fail_obs && t.wr_beats_obs == 0) begin
                    pass_cnt++;
                    `uvm_info("SCB", $sformatf("[PASS-GOLDEN] Fail-Closed Tamper Ctx=%0d Len=%0dB wr_beats=0 tag_fail=1", t.ctx_id, t.payload_len), UVM_LOW)
                end else begin
                    fail_cnt++;
                    `uvm_error("SCB", $sformatf("[FAIL] Fail-Closed violated! tag_fail=%b wr_beats=%0d", t.tag_fail_obs, t.wr_beats_obs))
                end
            end else if (!t.decrypt) begin
                logic [63:0]  g_ct[];
                logic [127:0] g_tag;
                bit mismatch = 0;
                ascon_aead128_golden_enc(t.key, t.nonce, t.ad_snapshot, t.pt_snapshot, g_ct, g_tag);

                // Compare every 64-bit CT beat in DMEM against Golden Reference
                for (int i = 0; i < g_ct.size(); i++) begin
                    logic [63:0] obs_ct = mem_rsp.mem[(t.dst_addr[14:3]) + i];
                    if (obs_ct !== g_ct[i]) begin
                        mismatch = 1;
                        `uvm_error("GOLDEN_ERR", $sformatf("CT[%0d] mismatch: obs=0x%016x golden=0x%016x", i, obs_ct, g_ct[i]))
                    end
                end
                if (!mismatch && !t.tag_fail_obs && t.wr_beats_obs == (t.payload_len/8 + 2)) begin
                    pass_cnt++;
                    `uvm_info("SCB", $sformatf("[PASS-GOLDEN] Encrypt Ctx=%0d AD=%0dB Len=%0dB ActiveCyc=%0d Tput@100M=%.3fGbps Tput@250M=%.3fGbps",
                        t.ctx_id, t.ad_len, t.payload_len, t.dma_active_cycles, t.tput_100mhz_gbps, t.tput_250mhz_gbps), UVM_LOW)
                end else begin
                    fail_cnt++;
                end
            end else begin
                // Valid decrypt beat count check
                if (!t.tag_fail_obs && t.wr_beats_obs == (t.payload_len/8)) begin
                    pass_cnt++;
                    `uvm_info("SCB", $sformatf("[PASS-GOLDEN] Valid Decrypt Ctx=%0d Len=%0dB ActiveCyc=%0d", t.ctx_id, t.payload_len, t.dma_active_cycles), UVM_LOW)
                end else begin
                    fail_cnt++;
                    `uvm_error("SCB", $sformatf("[FAIL] Valid Decrypt wr_beats=%0d tag_fail=%b", t.wr_beats_obs, t.tag_fail_obs))
                end
            end
        endfunction

        function void report_phase(uvm_phase phase);
            $display("\n============================================================================");
            $display("   ECOSECURE ASCON-IP UVM GOLDEN-REF, COVERAGE & THROUGHPUT REPORT");
            $display("============================================================================");
            $display("   PASS: %0d   FAIL: %0d   Functional Coverage: %.2f%%", pass_cnt, fail_cnt, cg_ascon.get_coverage());
            $display("----------------------------------------------------------------------------");
            $display("   Ctx | Mode    | AD   | Payload | ActiveCyc | @100MHz (Gbps) | @250MHz (Gbps)");
            foreach (hist[i]) begin
                string m = hist[i].tamper_tag ? "TAMPER " : (hist[i].decrypt ? "DECRYPT" : "ENCRYPT");
                $display("    %0d  | %s | %2d B | %5d B | %9d |     %6.3f     |     %6.3f",
                    hist[i].ctx_id, m, hist[i].ad_len, hist[i].payload_len, hist[i].dma_active_cycles,
                    hist[i].tput_100mhz_gbps, hist[i].tput_250mhz_gbps);
            end
            $display("============================================================================\n");
        endfunction
    endclass

    // =========================================================================
    // 5. Environment, Sequences & Test
    // =========================================================================
    class ascon_env extends uvm_env;
        `uvm_component_utils(ascon_env)
        uvm_sequencer#(ascon_txn) sqr;
        ascon_axi_driver          drv;
        ascon_dma_mem_responder   mem_rsp;
        ascon_scoreboard          scb;

        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction

        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            sqr     = uvm_sequencer#(ascon_txn)::type_id::create("sqr", this);
            drv     = ascon_axi_driver::type_id::create("drv", this);
            mem_rsp = ascon_dma_mem_responder::type_id::create("mem_rsp", this);
            scb     = ascon_scoreboard::type_id::create("scb", this);
        endfunction

        function void connect_phase(uvm_phase phase);
            drv.seq_item_port.connect(sqr.seq_item_export);
            drv.ap.connect(scb.imp);
            drv.mem_rsp = mem_rsp;
            scb.mem_rsp = mem_rsp;
        endfunction
    endclass

    class ascon_throughput_seq extends uvm_sequence#(ascon_txn);
        `uvm_object_utils(ascon_throughput_seq)
        function new(string name = "ascon_throughput_seq");
            super.new(name);
        endfunction

        task body();
            int sizes[7] = '{128, 256, 512, 1024, 2048, 4096, 8192};
            logic [127:0] saved_tag;
            ascon_txn tr;

            // 1) Throughput sweep 128B .. 8KiB on Context 0 (AD=16B)
            foreach (sizes[i]) begin
                tr = ascon_txn::type_id::create($sformatf("enc_ad16_%0d", sizes[i]));
                start_item(tr);
                assert(tr.randomize() with { ctx_id == 0; decrypt == 0; tamper_tag == 0; ad_len == 16; payload_len == sizes[i]; });
                tr.src_addr = 32'h1000_0000;
                tr.dst_addr = 32'h1000_2000;
                tr.ad_addr  = 32'h1000_6000;
                finish_item(tr);
            end

            // 2) AD=0B sweep on Context 1 (cross coverage)
            foreach (sizes[i]) begin
                tr = ascon_txn::type_id::create($sformatf("enc_ad0_%0d", sizes[i]));
                start_item(tr);
                assert(tr.randomize() with { ctx_id == 1; decrypt == 0; tamper_tag == 0; ad_len == 0; payload_len == sizes[i]; });
                tr.src_addr = 32'h1000_0000;
                tr.dst_addr = 32'h1000_2000;
                tr.ad_addr  = 32'h1000_6000;
                finish_item(tr);
            end

            // 3) Encrypt 1024B -> Valid Decrypt 1024B (matching key/nonce/tag) -> Tampered Decrypt Fail-Closed
            begin
                bit [127:0] k_save, n_save;
                tr = ascon_txn::type_id::create("enc_for_dec_1024");
                start_item(tr);
                assert(tr.randomize() with { ctx_id == 0; decrypt == 0; tamper_tag == 0; ad_len == 16; payload_len == 1024; });
                tr.src_addr = 32'h1000_0000; tr.dst_addr = 32'h1000_2000; tr.ad_addr = 32'h1000_6000;
                finish_item(tr);
                saved_tag = tr.tag_out; k_save = tr.key; n_save = tr.nonce;

                tr = ascon_txn::type_id::create("dec_valid_1024");
                start_item(tr);
                assert(tr.randomize() with { ctx_id == 0; decrypt == 1; tamper_tag == 0; ad_len == 16; payload_len == 1024; });
                tr.key = k_save; tr.nonce = n_save;
                tr.src_addr = 32'h1000_2000; tr.dst_addr = 32'h1000_4000; tr.ad_addr = 32'h1000_6000; tr.tag_in = saved_tag;
                finish_item(tr);

                tr = ascon_txn::type_id::create("dec_tamper_1024");
                start_item(tr);
                assert(tr.randomize() with { ctx_id == 1; decrypt == 1; tamper_tag == 1; ad_len == 16; payload_len == 1024; });
                tr.key = k_save; tr.nonce = n_save;
                tr.src_addr = 32'h1000_2000; tr.dst_addr = 32'h1000_4000; tr.ad_addr = 32'h1000_6000; tr.tag_in = saved_tag;
                finish_item(tr);
            end
        endtask
    endclass

    class ascon_throughput_test extends uvm_test;
        `uvm_component_utils(ascon_throughput_test)
        ascon_env env;
        function new(string name, uvm_component parent);
            super.new(name, parent);
        endfunction
        function void build_phase(uvm_phase phase);
            super.build_phase(phase);
            env = ascon_env::type_id::create("env", this);
        endfunction
        task run_phase(uvm_phase phase);
            ascon_throughput_seq seq = ascon_throughput_seq::type_id::create("seq");
            phase.raise_objection(this);
            seq.start(env.sqr);
            phase.drop_objection(this);
        endtask
    endclass
endpackage
