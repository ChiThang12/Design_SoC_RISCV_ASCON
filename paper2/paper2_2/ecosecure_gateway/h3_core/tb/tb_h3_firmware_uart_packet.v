`timescale 1ns/1ps

// Full software/hardware path: UART frame -> CPU firmware -> ASCON registers
// -> UART ciphertext/tag response.  The vector is the fixed NIST AEAD128 KAT.
module tb_h3_firmware_uart_packet;
    // Joules ECO/PERF must consume a cycle-identical activity window.  This
    // covers the secure packet and both controlled idle sections.
    localparam integer POWER_WINDOW_CYCLES = 50000;
    reg clk = 1'b0;
    reg por_n = 1'b0;
    reg ext_rst_n = 1'b0;
    reg uart_rx = 1'b1;
    wire uart_tx;
    // The default mode accelerates serial traffic while preserving the packet
    // state machine. H3_UART_BOARD_TIMING instead uses the 20 MHz PYNQ-Z2
    // bring-up clock and its 115200-baud divisor, covering repeated physical
    // transactions rather than only an idealized fast-UART simulation.
`ifdef H3_UART_BOARD_TIMING
    localparam integer UART_BIT_NS = 8680;
`else
    localparam integer UART_BIT_NS = 160;
`endif
    reg [7:0] received;
    reg [15:0] request_crc;
    reg [15:0] response_crc;
    reg power_window_done;
    integer index;

`ifdef H3_UART_BOARD_TIMING
    always #25 clk = ~clk;
`else
    always #5 clk = ~clk;
`endif

    h3_soc_top #(
        .ENABLE_CPU1(0), .SIM_MODE(1),
`ifdef H3_ENABLE_CPU_WFI_ICG
        .ENABLE_CPU_WFI_ICG(1),
`endif
`ifdef H3_UART_BOARD_TIMING
        .MTIME_TICK_DIV(20), .UART_BAUD_DIV(16'd174),
`else
        .MTIME_TICK_DIV(100), .UART_BAUD_DIV(16'd867),
`endif
        .IMEM_INIT_FILE("h3_fw/build/h3_gateway.hex")
    ) dut (
        .clk(clk), .por_n(por_n), .ext_rst_n(ext_rst_n),
        .uart_tx(uart_tx), .uart_rx(uart_rx),
        .ascon_busy_o(), .ascon_done_o(), .tag_fail_o(),
        .cpu_wfi_o(), .uart_active_o()
    );

    function [15:0] crc16_update;
        input [15:0] crc_in;
        input [7:0] value;
        reg [15:0] crc;
        integer bit_index;
        begin
            crc = crc_in ^ ({value, 8'h00});
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1)
                crc = crc[15] ? ((crc << 1) ^ 16'h1021) : (crc << 1);
            crc16_update = crc;
        end
    endfunction

    task recv_uart_byte;
        output [7:0] value;
        integer bit_index;
        begin
            wait (uart_tx === 1'b0);
            #(UART_BIT_NS + UART_BIT_NS/2);
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
                value[bit_index] = uart_tx;
                #UART_BIT_NS;
            end
            if (uart_tx !== 1'b1)
                $fatal(1, "UART response stop bit missing");
        end
    endtask

    task expect_uart_byte;
        input [7:0] expected;
        begin
            recv_uart_byte(received);
            if (received !== expected)
                $fatal(1, "UART byte mismatch: got=%02h expected=%02h", received, expected);
        end
    endtask

    task send_uart_byte;
        input [7:0] value;
        integer bit_index;
        begin
            uart_rx = 1'b0;
            #UART_BIT_NS;
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
                uart_rx = value[bit_index];
                #UART_BIT_NS;
            end
            uart_rx = 1'b1;
            #UART_BIT_NS;
        end
    endtask

    task send_request_crc_byte;
        input [7:0] value;
        begin
            send_uart_byte(value);
            request_crc = crc16_update(request_crc, value);
        end
    endtask

    task expect_response_crc_byte;
        input [7:0] expected;
        begin
            expect_uart_byte(expected);
            response_crc = crc16_update(response_crc, expected);
        end
    endtask

    task recv_response_crc_byte;
        begin
            recv_uart_byte(received);
            response_crc = crc16_update(response_crc, received);
        end
    endtask

    // POWER_MODE travels through the production framed UART protocol.  Both
    // power profiles execute this same transaction; only its ECO bit differs.
    task set_power_mode;
        input eco_enable;
        begin
            request_crc = 16'hffff;
            send_uart_byte(8'ha5);
            send_request_crc_byte(8'd0);
            send_request_crc_byte(8'd2); // OP_POWER_MODE
            send_request_crc_byte(8'd1);
            for (index = 0; index < 16; index = index + 1)
                send_request_crc_byte(8'd0);
            send_request_crc_byte({7'd0, eco_enable});
            send_uart_byte(request_crc[15:8]);
            send_uart_byte(request_crc[7:0]);
            expect_uart_byte(8'h5a);
            response_crc = 16'hffff;
            expect_response_crc_byte(8'd0);
            expect_response_crc_byte(8'd0);
            expect_response_crc_byte(8'd2);
            expect_response_crc_byte(8'd1);
            expect_response_crc_byte({7'd0, eco_enable});
            expect_uart_byte(response_crc[15:8]);
            expect_uart_byte(response_crc[7:0]);
        end
    endtask

`ifdef H3_POWER_DUMP
    task begin_power_window;
        begin
            power_window_done = 1'b0;
            // The VCD hierarchy is registered at time zero, but measured
            // activity begins only after the POWER_MODE response is checked.
            $dumpon;
            fork
                begin
                    repeat (POWER_WINDOW_CYCLES) @(posedge clk);
                    $dumpoff;
                    power_window_done = 1'b1;
                end
            join_none
        end
    endtask
`endif

    initial begin
        #40;
        por_n = 1'b1;
        ext_rst_n = 1'b1;
        #100;
`ifndef H3_UART_BOARD_TIMING
        dut.u_uart.u_axi.baud_div_r = 16'd0;
`endif

        // Boot indication establishes CPU, KAT, and UART TX before injecting.
        expect_uart_byte("H"); expect_uart_byte("E"); expect_uart_byte("L");
        expect_uart_byte("L"); expect_uart_byte("O"); expect_uart_byte(" ");
        expect_uart_byte("K"); expect_uart_byte("A"); expect_uart_byte("T");
        expect_uart_byte(" "); expect_uart_byte("P"); expect_uart_byte("A");
        expect_uart_byte("S"); expect_uart_byte("S"); expect_uart_byte(8'h0d); expect_uart_byte(8'h0a);

        #1000;
        if (dut.cpu_wfi_o !== 1'b1) begin
`ifdef H3_ENABLE_CPU_WFI_ICG
            $display("ICG UART diagnostic: wfi=%b gate_req=%b clk_en=%b wake=%b pending=%b uart_req=%b rx_pending=%b pc=%h imem_pending=%b dcache_req=%b",
                     dut.cpu_wfi_o, dut.cpu_gate_request_o, dut.cpu_clock_enabled_o,
                     dut.cpu_wake_event, dut.aon_wake_pending_o, dut.aon_wake_req_o,
                     dut.uart_rx_pending, dut.u_cpu0.pc_if, dut.direct_imem_req,
                     dut.cpu0_dcache_req);
`endif
            $fatal(1, "firmware did not enter WFI while UART RX FIFO was empty");
        end

`ifdef H3_POWER_PROFILE_ONLY
`ifdef H3_POWER_PROFILE_PERF
        set_power_mode(1'b0);
        if (dut.power_eco_mode !== 1'b0)
            $fatal(1, "PERF profile did not select polling mode");
`else
        set_power_mode(1'b1);
        if (dut.power_eco_mode !== 1'b1)
            $fatal(1, "ECO profile did not select WFI mode");
`endif
`ifdef H3_POWER_DUMP
        begin_power_window;
`endif
        // Identical quiet observation window before the secure packet.
        repeat (1000) @(posedge clk);
`ifdef H3_ICG_IDLE_ONLY
`ifdef H3_POWER_DUMP
        wait (power_window_done === 1'b1);
`endif
        if (dut.cpu_wfi_o !== 1'b1 || dut.cpu_gate_request_o !== 1'b1 ||
            dut.cpu_clock_enabled_o !== 1'b0) begin
            $display("ICG idle diagnostic: wfi=%b gate_req=%b clk_en=%b wake=%b imem_pending=%b dcache_req=%b pc=%h",
                     dut.cpu_wfi_o, dut.cpu_gate_request_o, dut.cpu_clock_enabled_o,
                     dut.cpu_wake_event, dut.direct_imem_req, dut.cpu0_dcache_req,
                     dut.u_cpu0.pc_if);
            $fatal(1, "ICG idle profile did not hold CPU in gated WFI");
        end
        $display("[PASS] CPU ICG idle-only power profile");
        $finish;
`elsif H3_UNGATED_IDLE_ONLY
`ifdef H3_POWER_DUMP
        wait (power_window_done === 1'b1);
`endif
        // Matched reference for CPU-ICG power measurement: WFI is reached
        // with identical firmware/window, but the architectural CPU-gate
        // feature is deliberately disabled. The ICG cell remains in RTL and
        // is permanently enabled, isolating the benefit of stopped CPU clock.
        if (dut.cpu_wfi_o !== 1'b1 || dut.cpu_gate_request_o !== 1'b0 ||
            dut.cpu_clock_enabled_o !== 1'b1) begin
            $display("Ungated idle diagnostic: wfi=%b gate_req=%b clk_en=%b wake=%b imem_pending=%b dcache_req=%b pc=%h",
                     dut.cpu_wfi_o, dut.cpu_gate_request_o, dut.cpu_clock_enabled_o,
                     dut.cpu_wake_event, dut.direct_imem_req, dut.cpu0_dcache_req,
                     dut.u_cpu0.pc_if);
            $fatal(1, "ungated idle reference did not hold CPU in WFI with clock enabled");
        end
        $display("[PASS] CPU ungated idle-reference power profile");
        $finish;
`endif
`endif

        request_crc = 16'hffff;
        send_uart_byte(8'ha5);
        send_request_crc_byte(8'd0); // stream 0 -> physical context 0
        send_request_crc_byte(8'd0); // encrypt
        send_request_crc_byte(8'd16);
        for (index = 0; index < 16; index = index + 1)
            send_request_crc_byte(8'h10 + index);
        for (index = 0; index < 16; index = index + 1)
            send_request_crc_byte(index[7:0]);
        send_uart_byte(request_crc[15:8]);
        send_uart_byte(request_crc[7:0]);

        expect_uart_byte(8'h5a);
        response_crc = 16'hffff;
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd16);
        // NIST ciphertext: c8e3fece044ce5cac3c8521118b7829b
        expect_response_crc_byte(8'hc8); expect_response_crc_byte(8'he3);
        expect_response_crc_byte(8'hfe); expect_response_crc_byte(8'hce);
        expect_response_crc_byte(8'h04); expect_response_crc_byte(8'h4c);
        expect_response_crc_byte(8'he5); expect_response_crc_byte(8'hca);
        expect_response_crc_byte(8'hc3); expect_response_crc_byte(8'hc8);
        expect_response_crc_byte(8'h52); expect_response_crc_byte(8'h11);
        expect_response_crc_byte(8'h18); expect_response_crc_byte(8'hb7);
        expect_response_crc_byte(8'h82); expect_response_crc_byte(8'h9b);
        // NIST tag: 97ccde364201c1fc0291d9591d27eca0
        expect_response_crc_byte(8'h97); expect_response_crc_byte(8'hcc);
        expect_response_crc_byte(8'hde); expect_response_crc_byte(8'h36);
        expect_response_crc_byte(8'h42); expect_response_crc_byte(8'h01);
        expect_response_crc_byte(8'hc1); expect_response_crc_byte(8'hfc);
        expect_response_crc_byte(8'h02); expect_response_crc_byte(8'h91);
        expect_response_crc_byte(8'hd9); expect_response_crc_byte(8'h59);
        expect_response_crc_byte(8'h1d); expect_response_crc_byte(8'h27);
        expect_response_crc_byte(8'hec); expect_response_crc_byte(8'ha0);
        expect_uart_byte(response_crc[15:8]);
        expect_uart_byte(response_crc[7:0]);

`ifdef H3_POWER_PROFILE_ONLY
        // Identical post-packet quiet observation window.  The secure request,
        // response and total observation length are matched across ECO/PERF.
        repeat (1000) @(posedge clk);
`ifdef H3_POWER_PROFILE_PERF
        if (dut.cpu_wfi_o !== 1'b0)
            $fatal(1, "PERF profile unexpectedly entered WFI");
        $display("[PASS] matched PERF packet-power profile");
`else
        if (dut.cpu_wfi_o !== 1'b1)
            $fatal(1, "ECO profile did not return to WFI");
        $display("[PASS] matched ECO packet-power profile");
`endif
`ifdef H3_POWER_DUMP
        // Complete the fixed cycle window even if a profile reaches this
        // checker a few cycles before the other profile.
        wait (power_window_done === 1'b1);
`endif
        $finish;
`endif

`ifdef H3_UART_BOARD_REPLAY
        // Board-rate regression: immediately replay the same direct request
        // through stream 1. Both streams 0 and 1 map to physical context 0,
        // so this isolates re-arm behaviour after a completed transaction.
        request_crc = 16'hffff;
        send_uart_byte(8'ha5);
        send_request_crc_byte(8'd1);
        send_request_crc_byte(8'd0);
        send_request_crc_byte(8'd16);
        for (index = 0; index < 16; index = index + 1)
            send_request_crc_byte(8'h10 + index);
        for (index = 0; index < 16; index = index + 1)
            send_request_crc_byte(index[7:0]);
        send_uart_byte(request_crc[15:8]);
        send_uart_byte(request_crc[7:0]);

        expect_uart_byte(8'h5a);
        response_crc = 16'hffff;
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd1);
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd16);
        expect_response_crc_byte(8'hc8); expect_response_crc_byte(8'he3);
        expect_response_crc_byte(8'hfe); expect_response_crc_byte(8'hce);
        expect_response_crc_byte(8'h04); expect_response_crc_byte(8'h4c);
        expect_response_crc_byte(8'he5); expect_response_crc_byte(8'hca);
        expect_response_crc_byte(8'hc3); expect_response_crc_byte(8'hc8);
        expect_response_crc_byte(8'h52); expect_response_crc_byte(8'h11);
        expect_response_crc_byte(8'h18); expect_response_crc_byte(8'hb7);
        expect_response_crc_byte(8'h82); expect_response_crc_byte(8'h9b);
        expect_response_crc_byte(8'h97); expect_response_crc_byte(8'hcc);
        expect_response_crc_byte(8'hde); expect_response_crc_byte(8'h36);
        expect_response_crc_byte(8'h42); expect_response_crc_byte(8'h01);
        expect_response_crc_byte(8'hc1); expect_response_crc_byte(8'hfc);
        expect_response_crc_byte(8'h02); expect_response_crc_byte(8'h91);
        expect_response_crc_byte(8'hd9); expect_response_crc_byte(8'h59);
        expect_response_crc_byte(8'h1d); expect_response_crc_byte(8'h27);
        expect_response_crc_byte(8'hec); expect_response_crc_byte(8'ha0);
        expect_uart_byte(response_crc[15:8]);
        expect_uart_byte(response_crc[7:0]);
        $display("[PASS] board-rate stream 0 -> stream 1 replay");
        $finish;
`endif

        // Replay the known ciphertext with a deliberately corrupted tag. The
        // firmware must report TAG_FAIL and must not emit candidate plaintext.
        request_crc = 16'hffff;
        send_uart_byte(8'ha5);
        send_request_crc_byte(8'd0);
        send_request_crc_byte(8'd1);
        send_request_crc_byte(8'd16);
        for (index = 0; index < 16; index = index + 1)
            send_request_crc_byte(8'h10 + index);
        send_request_crc_byte(8'hc8); send_request_crc_byte(8'he3);
        send_request_crc_byte(8'hfe); send_request_crc_byte(8'hce);
        send_request_crc_byte(8'h04); send_request_crc_byte(8'h4c);
        send_request_crc_byte(8'he5); send_request_crc_byte(8'hca);
        send_request_crc_byte(8'hc3); send_request_crc_byte(8'hc8);
        send_request_crc_byte(8'h52); send_request_crc_byte(8'h11);
        send_request_crc_byte(8'h18); send_request_crc_byte(8'hb7);
        send_request_crc_byte(8'h82); send_request_crc_byte(8'h9b);
        for (index = 0; index < 15; index = index + 1) begin
            case (index)
                0: send_request_crc_byte(8'h97); 1: send_request_crc_byte(8'hcc);
                2: send_request_crc_byte(8'hde); 3: send_request_crc_byte(8'h36);
                4: send_request_crc_byte(8'h42); 5: send_request_crc_byte(8'h01);
                6: send_request_crc_byte(8'hc1); 7: send_request_crc_byte(8'hfc);
                8: send_request_crc_byte(8'h02); 9: send_request_crc_byte(8'h91);
                10: send_request_crc_byte(8'hd9); 11: send_request_crc_byte(8'h59);
                12: send_request_crc_byte(8'h1d); 13: send_request_crc_byte(8'h27);
                default: send_request_crc_byte(8'hec);
            endcase
        end
        send_request_crc_byte(8'ha1); // expected A0 with one tampered bit
        send_uart_byte(request_crc[15:8]);
        send_uart_byte(request_crc[7:0]);

        expect_uart_byte(8'h5a);
        response_crc = 16'hffff;
        expect_response_crc_byte(8'd2);
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd1);
        expect_response_crc_byte(8'd0);
        expect_uart_byte(response_crc[15:8]);
        expect_uart_byte(response_crc[7:0]);

        // Runtime ECO/PERF policy is carried by the same framed protocol.
        request_crc = 16'hffff;
        send_uart_byte(8'ha5);
        send_request_crc_byte(8'd0);
        send_request_crc_byte(8'd2);
        send_request_crc_byte(8'd1);
        for (index = 0; index < 16; index = index + 1)
            send_request_crc_byte(8'd0);
        send_request_crc_byte(8'd0); // PERF
        send_uart_byte(request_crc[15:8]);
        send_uart_byte(request_crc[7:0]);
        expect_uart_byte(8'h5a);
        response_crc = 16'hffff;
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd2);
        expect_response_crc_byte(8'd1);
        expect_response_crc_byte(8'd0);
        expect_uart_byte(response_crc[15:8]);
        expect_uart_byte(response_crc[7:0]);
        if (dut.power_eco_mode !== 1'b0)
            $fatal(1, "POWER_MODE packet did not select PERF");
        repeat (20) @(posedge clk);
        if (dut.cpu_wfi_o !== 1'b0)
            $fatal(1, "PERF mode left CPU in WFI while UART RX FIFO was empty");

        // Counter clear preserves the selected mode and returns no payload.
        request_crc = 16'hffff;
        send_uart_byte(8'ha5);
        send_request_crc_byte(8'd0);
        send_request_crc_byte(8'd4);
        send_request_crc_byte(8'd1);
        for (index = 0; index < 16; index = index + 1)
            send_request_crc_byte(8'd0);
        send_request_crc_byte(8'd0);
        send_uart_byte(request_crc[15:8]);
        send_uart_byte(request_crc[7:0]);
        expect_uart_byte(8'h5a);
        response_crc = 16'hffff;
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd4);
        expect_response_crc_byte(8'd0);
        expect_uart_byte(response_crc[15:8]);
        expect_uart_byte(response_crc[7:0]);
        if (dut.power_eco_mode !== 1'b0)
            $fatal(1, "COUNTER_CLEAR changed power mode");

        // Metrics returns the four 32-bit power-manager counters.
        request_crc = 16'hffff;
        send_uart_byte(8'ha5);
        send_request_crc_byte(8'd0);
        send_request_crc_byte(8'd3);
        send_request_crc_byte(8'd1);
        for (index = 0; index < 16; index = index + 1)
            send_request_crc_byte(8'd0);
        send_request_crc_byte(8'd0);
        send_uart_byte(request_crc[15:8]);
        send_uart_byte(request_crc[7:0]);
        expect_uart_byte(8'h5a);
        response_crc = 16'hffff;
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd3);
        expect_response_crc_byte(8'd16);
        for (index = 0; index < 16; index = index + 1)
            recv_response_crc_byte();
        expect_uart_byte(response_crc[15:8]);
        expect_uart_byte(response_crc[7:0]);
        if (dut.power_active_cycles == 32'd0 || dut.power_wake_count == 32'd0)
            $fatal(1, "METRICS packet observed empty power counters");

        // Restore ECO and prove that the same firmware returns to WFI once
        // the response path is quiet.
        request_crc = 16'hffff;
        send_uart_byte(8'ha5);
        send_request_crc_byte(8'd0);
        send_request_crc_byte(8'd2);
        send_request_crc_byte(8'd1);
        for (index = 0; index < 16; index = index + 1)
            send_request_crc_byte(8'd0);
        send_request_crc_byte(8'd1); // ECO
        send_uart_byte(request_crc[15:8]);
        send_uart_byte(request_crc[7:0]);
        expect_uart_byte(8'h5a);
        response_crc = 16'hffff;
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd2);
        expect_response_crc_byte(8'd1);
        expect_response_crc_byte(8'd1);
        expect_uart_byte(response_crc[15:8]);
        expect_uart_byte(response_crc[7:0]);
        if (dut.power_eco_mode !== 1'b1)
            $fatal(1, "POWER_MODE packet did not restore ECO");
        repeat (20) @(posedge clk);
        if (dut.cpu_wfi_o !== 1'b1) begin
`ifdef H3_ENABLE_CPU_WFI_ICG
            $display("ICG UART diagnostic: wfi=%b gate_req=%b clk_en=%b wake=%b pending=%b uart_req=%b rx_pending=%b pc=%h imem_pending=%b dcache_req=%b",
                     dut.cpu_wfi_o, dut.cpu_gate_request_o, dut.cpu_clock_enabled_o,
                     dut.cpu_wake_event, dut.aon_wake_pending_o, dut.aon_wake_req_o,
                     dut.uart_rx_pending, dut.u_cpu0.pc_if, dut.direct_imem_req,
                     dut.cpu0_dcache_req);
`endif
            $fatal(1, "ECO mode did not enter WFI while UART RX FIFO was empty");
        end

        // Stream 2 maps to physical context 1 and therefore the second key.
        request_crc = 16'hffff;
        send_uart_byte(8'ha5);
        send_request_crc_byte(8'd2);
        send_request_crc_byte(8'd0);
        send_request_crc_byte(8'd16);
        for (index = 0; index < 16; index = index + 1)
            send_request_crc_byte(8'h10 + index);
        for (index = 0; index < 16; index = index + 1)
            send_request_crc_byte(index[7:0]);
        send_uart_byte(request_crc[15:8]);
        send_uart_byte(request_crc[7:0]);
        expect_uart_byte(8'h5a);
        response_crc = 16'hffff;
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd2);
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd16);
        // Reference output for key/nonce 10..1f, plaintext 00..0f.
        expect_response_crc_byte(8'h30); expect_response_crc_byte(8'h93);
        expect_response_crc_byte(8'h4d); expect_response_crc_byte(8'hce);
        expect_response_crc_byte(8'ha8); expect_response_crc_byte(8'h5c);
        expect_response_crc_byte(8'he2); expect_response_crc_byte(8'h9f);
        expect_response_crc_byte(8'h67); expect_response_crc_byte(8'hd0);
        expect_response_crc_byte(8'h66); expect_response_crc_byte(8'hd5);
        expect_response_crc_byte(8'ha1); expect_response_crc_byte(8'hf9);
        expect_response_crc_byte(8'hb2); expect_response_crc_byte(8'h43);
        expect_response_crc_byte(8'hf0); expect_response_crc_byte(8'h6d);
        expect_response_crc_byte(8'hc8); expect_response_crc_byte(8'hc4);
        expect_response_crc_byte(8'h46); expect_response_crc_byte(8'h63);
        expect_response_crc_byte(8'hbf); expect_response_crc_byte(8'ha3);
        expect_response_crc_byte(8'h63); expect_response_crc_byte(8'h70);
        expect_response_crc_byte(8'h03); expect_response_crc_byte(8'h7d);
        expect_response_crc_byte(8'h5c); expect_response_crc_byte(8'h18);
        expect_response_crc_byte(8'h5a); expect_response_crc_byte(8'h71);
        expect_uart_byte(response_crc[15:8]);
        expect_uart_byte(response_crc[7:0]);
        if (dut.ascon_context_id_o !== 1'b1)
            $fatal(1, "stream 2 did not select context 1");

        // A corrupted transport frame must be rejected before reaching ASCON.
        request_crc = 16'hffff;
        send_uart_byte(8'ha5);
        send_request_crc_byte(8'd0);
        send_request_crc_byte(8'd3);
        send_request_crc_byte(8'd1);
        for (index = 0; index < 16; index = index + 1)
            send_request_crc_byte(8'd0);
        send_request_crc_byte(8'd0);
        send_uart_byte(request_crc[15:8]);
        send_uart_byte(request_crc[7:0] ^ 8'h01);
        expect_uart_byte(8'h5a);
        response_crc = 16'hffff;
        expect_response_crc_byte(8'd1);
        expect_response_crc_byte(8'd0);
        expect_response_crc_byte(8'd3);
        expect_response_crc_byte(8'd0);
        expect_uart_byte(response_crc[15:8]);
        expect_uart_byte(response_crc[7:0]);

        $display("[PASS] UART packet contexts, encrypt, tamper, power-mode, metrics, and CRC-reject paths");
        $finish;
    end

    initial begin
`ifdef H3_UART_BOARD_TIMING
        #20000000;
`else
        #2000000;
`endif
        $fatal(1, "firmware UART packet test timed out pc=%h wfi=%b rx_wr=%h rx_rd=%h first=%h rx_state=%b irq=%b ascon_status=%h context=%b busy=%b",
               dut.u_cpu0.pc_if, dut.cpu_wfi_o, dut.u_uart.u_rx_fifo.wr_ptr,
               dut.u_uart.u_rx_fifo.rd_ptr, dut.u_uart.u_rx_fifo.mem[0],
               dut.u_uart.u_rx.state, dut.uart_irq, dut.u_ascon.u_slave.status_word,
               dut.ascon_context_id_o, dut.ascon_busy_o);
    end

`ifdef H3_POWER_DUMP
    initial begin
`ifdef H3_ICG_IDLE_ONLY
        $dumpfile("h3_asic/work/xrun_activity/h3_cpu_icg_idle.vcd");
`elsif H3_UNGATED_IDLE_ONLY
        $dumpfile("h3_asic/work/xrun_activity/h3_cpu_ungated_idle.vcd");
`else
`ifdef H3_POWER_PROFILE_PERF
        $dumpfile("h3_asic/work/xrun_activity/h3_power_perf.vcd");
`else
        $dumpfile("h3_asic/work/xrun_activity/h3_power_eco.vcd");
`endif
`endif
        $dumpvars(0, dut);
        $dumpoff;
    end
`endif
endmodule
