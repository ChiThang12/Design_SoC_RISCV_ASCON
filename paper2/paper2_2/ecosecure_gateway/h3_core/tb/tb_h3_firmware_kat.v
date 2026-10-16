`timescale 1ns/1ps

// Uses h3_gateway.hex and proves its CPU-triggered NIST KAT UART banner.
module tb_h3_firmware_kat;
    reg clk = 1'b0;
    reg por_n = 1'b0;
    reg ext_rst_n = 1'b0;
    reg uart_rx = 1'b1;
    wire uart_tx;
    reg [7:0] received;
    integer s2_aw_count = 0;
    integer s2_w_count = 0;
    integer s2_b_count = 0;
    integer cpu_ready_count = 0;
    integer lsu_fire_count = 0;
    integer lsu_store_count = 0;
    localparam integer UART_BIT_NS = 8680;

    always #5 clk = ~clk;

    always @(posedge clk) begin
        if (dut.s2_awvalid && dut.s2_awready)
            s2_aw_count <= s2_aw_count + 1;
        if (dut.s2_wvalid && dut.s2_wready)
            s2_w_count <= s2_w_count + 1;
        if (dut.s2_bvalid && dut.s2_bready)
            s2_b_count <= s2_b_count + 1;
        if (dut.cpu0_dcache_req && dut.dcache0_ready)
            cpu_ready_count <= cpu_ready_count + 1;
        if (dut.u_cpu0.lsu_req_fire)
            lsu_fire_count <= lsu_fire_count + 1;
        if (dut.u_cpu0.lsu_unit.do_store)
            lsu_store_count <= lsu_store_count + 1;
    end

    h3_soc_top #(
        .ENABLE_CPU1(0), .USE_ICACHE(0), .SIM_MODE(1),
        .MTIME_TICK_DIV(100), .UART_BAUD_DIV(16'd867),
        .IMEM_INIT_FILE("h3_fw/build/h3_gateway.hex")
    ) dut (
        .clk(clk), .por_n(por_n), .ext_rst_n(ext_rst_n),
        .uart_tx(uart_tx), .uart_rx(uart_rx),
        .ascon_busy_o(), .ascon_done_o(), .tag_fail_o(),
        .cpu_wfi_o(), .uart_active_o()
    );

    task expect_uart_byte;
        input [7:0] expected;
        integer bit_index;
        begin
            wait (uart_tx === 1'b0);
            #(UART_BIT_NS + UART_BIT_NS/2);
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
                received[bit_index] = uart_tx;
                #UART_BIT_NS;
            end
            if (uart_tx !== 1'b1 || received !== expected)
                $fatal(1, "KAT UART mismatch: got=%h expected=%h", received, expected);
        end
    endtask

    initial begin
        #40;
        por_n = 1'b1;
        ext_rst_n = 1'b1;
        // h3_gateway.hex emits this boot/KAT banner.  The previous checker
        // incorrectly started at "ASCON...", so it failed on the first 'H'.
        expect_uart_byte("H");
        expect_uart_byte("E");
        expect_uart_byte("L");
        expect_uart_byte("L");
        expect_uart_byte("O");
        expect_uart_byte(" ");
        expect_uart_byte("K");
        expect_uart_byte("A");
        expect_uart_byte("T");
        expect_uart_byte(" ");
        expect_uart_byte("P");
        expect_uart_byte("A");
        expect_uart_byte("S");
        expect_uart_byte("S");
        expect_uart_byte(8'h0d);
        expect_uart_byte(8'h0a);
        $display("[PASS] CPU firmware triggered ASCON NIST KAT");
        $finish;
    end

    initial begin
        // Full SoC MMIO transactions traverse the D-cache and AXI fabric.
        // A CPU-driven three-pass KAT therefore needs a wider simulation window.
        #15000000;
        $fatal(1, "KAT firmware did not report PASS");
    end

`ifdef H3_POWER_DUMP
    // Conditional activity capture for Joules; ordinary regressions remain
    // unchanged unless the H3_POWER_DUMP define is set.
    initial begin
        $dumpfile("h3_asic/work/xrun_activity/h3_soc_top_activity.vcd");
        $dumpvars(0, dut);
    end
`endif

`ifdef KAT_DIAGNOSTIC
    initial begin
        #100000;
        $display("KAT diagnostic: PC=%h pc_mem=%h lsu_raw=%b lsu_epoch=%h status=%h busy=%b done=%b dreq=%b dwe=%b daddr=%h dready=%b dc_state=%b ev_state=%b ev_done=%b s2_aw=%b/%b s2_w=%b/%b/%b s2_b=%b/%b wr_state=%b counts=%0d/%0d/%0d/%0d fires=%0d/%0d",
                 dut.u_cpu0.pc_if, dut.u_cpu0.pc_plus_4_mem,
                 dut.u_cpu0.lsu_req_valid_raw, dut.u_cpu0.instr_epoch_mem,
                 dut.u_ascon.u_slave.status_word,
                 dut.ascon_busy_o, dut.ascon_done_o, dut.cpu0_dcache_req,
                 dut.cpu0_dcache_we, dut.cpu0_dcache_addr, dut.dcache0_ready,
                 dut.u_dcache0.controller_inst.state, dut.u_dcache0.axi_interface_inst.ev_state,
                 dut.u_dcache0.axi_interface_inst.evict_done, dut.s2_awvalid, dut.s2_awready,
                 dut.s2_wvalid, dut.s2_wready, dut.s2_wlast, dut.s2_bvalid, dut.s2_bready,
                 dut.u_ascon.u_slave.wr_state, s2_aw_count, s2_w_count, s2_b_count,
                 cpu_ready_count, lsu_fire_count, lsu_store_count);
        $finish;
    end
`endif

endmodule
