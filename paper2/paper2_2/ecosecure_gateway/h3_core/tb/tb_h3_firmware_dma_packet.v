`timescale 1ns/1ps

// End-to-end Phase 2B test. The UART frame exercises CPU staging in DMEM,
// ASCON DMA, response framing, authenticated decrypt, and fail-closed output.
module tb_h3_firmware_dma_packet #(
    parameter integer DMA_BYTES = 1024,
    parameter integer SIM_TIMEOUT_NS = 40000000
);
    // Keep the production UART sampling ratio (divisor=16, 320 ns bit) and
    // add one idle bit between host bytes.  The effective receive rate is
    // still about 1.56 Mbaud, far above board transport, without creating an
    // artificial FIFO overrun in this CPU-and-DMA integration test.
`ifdef H3_TARGET_250MHZ_ACTIVITY
    localparam integer UART_BIT_NS = 128;
    localparam integer TB_MTIME_DIV = 250;
`elsif H3_TARGET_200MHZ_ACTIVITY
    localparam integer UART_BIT_NS = 160;
    localparam integer TB_MTIME_DIV = 200;
`else
    localparam integer UART_BIT_NS = 320;
    localparam integer TB_MTIME_DIV = 100;
`endif
    localparam [15:0] UART_DIVISOR = 16'd16;
    localparam [7:0] OP_DMA_ENCRYPT = 8'd5;
    localparam [7:0] OP_DMA_DECRYPT = 8'd6;

    reg clk = 1'b0;
    reg por_n = 1'b0;
    reg ext_rst_n = 1'b0;
    reg uart_rx = 1'b1;
    wire uart_tx;
    reg [7:0] received;
    reg [15:0] request_crc;
    reg [15:0] response_crc;
    reg [15:0] response_crc_without_tag;
    reg [7:0] ciphertext [0:DMA_BYTES-1];
    reg [7:0] tag [0:15];
    reg [127:0] expected_tag;
    reg tx_capture_armed;
    reg tx_capturing;
    integer tx_count;
    reg [7:0] tx_frame [0:DMA_BYTES+23];
    reg [7:0] tx_push_frame [0:DMA_BYTES+23];
    reg [7:0] tx_pop_frame [0:DMA_BYTES+23];
    reg [7:0] rx_frame [0:DMA_BYTES+39];
    integer tx_push_frame_count;
    integer tx_pop_frame_count;
    integer rx_frame_count;
    reg rx_capture_armed;
    wire monitor_tick_tx;
    wire monitor_tick_rx16;
    wire [7:0] monitor_rx_data;
    wire monitor_rx_push;
    reg fifo_pop_started;
    integer fifo_pop_count;
    reg [15:0] fifo_pop_crc;
    reg fifo_push_started;
    integer fifo_push_count;
    reg [15:0] fifo_push_crc;
    integer index;

`ifdef H3_DMA_ACTIVE_DUMP
    integer dma_power_cycle_count;
    integer dma_power_start_cycle;
    integer dma_power_end_cycle;
    reg     dma_power_vcd_done;

    always @(posedge clk) begin
        if (!ext_rst_n)
            dma_power_cycle_count <= 0;
        else
            dma_power_cycle_count <= dma_power_cycle_count + 1;
    end

    // Register and start the waveform only when the first firmware-driven
    // DMA encryption is actually active.  This avoids using UART ingress,
    // boot or long response serialization as accelerator power time.
    initial begin
        dma_power_cycle_count = 0;
        dma_power_start_cycle = 0;
        dma_power_end_cycle = 0;
        dma_power_vcd_done = 1'b0;
`ifdef H3_CPU_ICG_STAGEB_ACTIVITY
        $dumpfile("h3_asic/work/xrun_250mhz_cpu_icg_stageb/h3_dma_active_1024_250mhz_cpu_icg_stageb.vcd");
`elsif H3_DMA_SRAM_FIFO_V8_ACTIVITY
        $dumpfile("h3_asic/work/xrun_250mhz_dma_sram_fifo_v8/h3_dma_active_1024_250mhz_dma_sram_fifo_v8.vcd");
`elsif H3_BRANCH_COMPARE_V7_ACTIVITY
        $dumpfile("h3_asic/work/xrun_250mhz_branch_compare_v7/h3_dma_active_1024_250mhz_branch_compare_v7.vcd");
`elsif H3_ATU_SNAPSHOT_V6_ACTIVITY
        $dumpfile("h3_asic/work/xrun_250mhz_atu_snapshot_v6/h3_dma_active_1024_250mhz_atu_snapshot_v6.vcd");
`elsif H3_MUL_ENABLE_V5_ACTIVITY
        $dumpfile("h3_asic/work/xrun_250mhz_mul_enable_v5/h3_dma_active_1024_250mhz_mul_enable_v5.vcd");
`elsif H3_TARGET_250MHZ_ACTIVITY
        $dumpfile("h3_asic/work/xrun_250mhz_cpu_lowpower/h3_dma_active_1024_250mhz.vcd");
`elsif H3_TARGET_200MHZ_ACTIVITY
        $dumpfile("h3_asic/work/xrun_200mhz_iter4/h3_dma_active_1024_200mhz.vcd");
`else
        $dumpfile("h3_asic/work/xrun_dma_active/h3_dma_active_1024.vcd");
`endif
        wait (ext_rst_n === 1'b1);
        wait (dut.u_ascon.u_dma.dma_busy === 1'b1);
        dma_power_start_cycle = dma_power_cycle_count;
        $dumpvars(0, dut);
        wait (dut.u_ascon.u_dma.dma_busy === 1'b0);
        @(posedge clk);
        dma_power_end_cycle = dma_power_cycle_count;
        $dumpoff;
        $dumpflush;
        dma_power_vcd_done = 1'b1;
        $display("H3_DMA_ACTIVE_WINDOW start_cycle=%0d end_cycle=%0d cycles=%0d payload_bytes=%0d",
                 dma_power_start_cycle, dma_power_end_cycle,
                 dma_power_end_cycle - dma_power_start_cycle, DMA_BYTES);
    end
`endif

`ifdef H3_TARGET_250MHZ_ACTIVITY
    always #2 clk = ~clk;
`elsif H3_TARGET_200MHZ_ACTIVITY
    always #2.5 clk = ~clk;
`else
    always #5 clk = ~clk;
`endif

    initial begin
        tx_capture_armed = 1'b0;
        tx_capturing = 1'b0;
        tx_count = 0;
        fifo_pop_started = 1'b0;
        fifo_pop_count = 0;
        fifo_pop_crc = 16'h0;
        fifo_push_started = 1'b0;
        fifo_push_count = 0;
        fifo_push_crc = 16'h0;
    end

    always @(posedge clk) begin
        if (tx_capture_armed && dut.u_uart.tx_fifo_pop) begin
            tx_pop_frame[tx_pop_frame_count] = dut.u_uart.tx_fifo_dout;
            tx_pop_frame_count = tx_pop_frame_count + 1;
            if (!fifo_pop_started && dut.u_uart.tx_fifo_dout == 8'h5a) begin
                fifo_pop_started <= 1'b1;
                fifo_pop_count <= 1;
                fifo_pop_crc <= 16'hffff;
            end else if (fifo_pop_started && fifo_pop_count < (5 + DMA_BYTES + 16)) begin
                fifo_pop_crc <= crc16_update(fifo_pop_crc, dut.u_uart.tx_fifo_dout);
                fifo_pop_count <= fifo_pop_count + 1;
            end
        end
    end

    always @(posedge clk) begin
        if (tx_capture_armed && dut.u_uart.reg_tx_push) begin
            tx_push_frame[tx_push_frame_count] = dut.u_uart.reg_tx_data;
            tx_push_frame_count = tx_push_frame_count + 1;
            if (!fifo_push_started && dut.u_uart.reg_tx_data == 8'h5a) begin
                fifo_push_started <= 1'b1;
                fifo_push_count <= 1;
                fifo_push_crc <= 16'hffff;
            end else if (fifo_push_started && fifo_push_count < (5 + DMA_BYTES + 16)) begin
                fifo_push_crc <= crc16_update(fifo_push_crc, dut.u_uart.reg_tx_data);
                fifo_push_count <= fifo_push_count + 1;
            end
        end
    end

    always @(posedge clk) begin
        if (rx_capture_armed && dut.u_uart.rx_fifo_push) begin
            rx_frame[rx_frame_count] = dut.u_uart.rx_fifo_din;
            rx_frame_count = rx_frame_count + 1;
        end
    end

    // Decode the real uart_tx pad with an independent copy of the production
    // receiver. This avoids task scheduling races on a long back-to-back
    // stream while retaining the full TX serializer in the verification path.
    always @(posedge clk) begin
        if (tx_capture_armed && monitor_rx_push) begin
            if (!tx_capturing) begin
                if (monitor_rx_data == 8'h5a) begin
                    tx_frame[0] = 8'h5a;
                    tx_count = 1;
                    tx_capturing = 1'b1;
                end
            end else begin
                tx_frame[tx_count] = monitor_rx_data;
                tx_count = tx_count + 1;
            end
        end
    end

    uart_baud_gen u_monitor_baud (
        .clk(clk), .rst_n(ext_rst_n), .divisor(16'd16),
        .tick_tx(monitor_tick_tx), .tick_rx16(monitor_tick_rx16)
    );

    uart_rx u_monitor_rx (
        .clk(clk), .rst_n(ext_rst_n), .tick_rx16(monitor_tick_rx16),
        .rx_in(uart_tx), .fifo_full(1'b0), .fifo_din(monitor_rx_data),
        .fifo_push(monitor_rx_push), .rx_overrun()
    );

    h3_soc_top #(
        .ENABLE_CPU1(0), .SIM_MODE(1),
        .MTIME_TICK_DIV(TB_MTIME_DIV), .UART_BAUD_DIV(UART_DIVISOR),
        .IMEM_INIT_FILE("h3_fw/build/h3_gateway.hex")
    ) dut (
        .clk(clk), .por_n(por_n), .ext_rst_n(ext_rst_n),
        .uart_tx(uart_tx), .uart_rx(uart_rx),
        .ascon_busy_o(), .ascon_done_o(), .tag_fail_o(),
        .ascon_context_id_o(), .cpu_wfi_o(), .uart_active_o()
    );

    function [15:0] crc16_update;
        input [15:0] crc_in;
        input [7:0] value;
        reg [15:0] crc;
        integer bit_index;
        begin
            crc = crc_in ^ {value, 8'h00};
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1)
                crc = crc[15] ? ((crc << 1) ^ 16'h1021) : (crc << 1);
            crc16_update = crc;
        end
    endfunction

    task send_uart_byte;
        input [7:0] value;
        integer bit_index;
        begin
            uart_rx = 1'b0; #UART_BIT_NS;
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
                uart_rx = value[bit_index]; #UART_BIT_NS;
            end
            uart_rx = 1'b1; #UART_BIT_NS;
            #UART_BIT_NS;
        end
    endtask

    task recv_uart_byte;
        output [7:0] value;
        integer bit_index;
        begin
            wait (uart_tx === 1'b0);
            #(UART_BIT_NS + UART_BIT_NS/2);
            for (bit_index = 0; bit_index < 8; bit_index = bit_index + 1) begin
                value[bit_index] = uart_tx; #UART_BIT_NS;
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

    task send_request_crc_byte;
        input [7:0] value;
        begin
            send_uart_byte(value);
            request_crc = crc16_update(request_crc, value);
        end
    endtask

    task recv_response_crc_byte;
        begin
            recv_uart_byte(received);
            response_crc = crc16_update(response_crc, received);
        end
    endtask

    task expect_response_crc_byte;
        input [7:0] expected;
        begin
            recv_uart_byte(received);
            if (received !== expected)
                $fatal(1, "response mismatch: got=%02h expected=%02h", received, expected);
            response_crc = crc16_update(response_crc, received);
        end
    endtask

    task send_dma_request;
        input [7:0] opcode;
        input tamper;
        integer i;
        begin
            rx_capture_armed = 1'b1;
            rx_frame_count = 0;
            request_crc = 16'hffff;
            send_uart_byte(8'ha5);
            send_request_crc_byte(8'd0); // stream 0, context 0
            send_request_crc_byte(opcode);
            send_request_crc_byte(DMA_BYTES >> 8);
            send_request_crc_byte(DMA_BYTES);
            for (i = 0; i < 16; i = i + 1)
                send_request_crc_byte(8'h20 + i);
            for (i = 0; i < DMA_BYTES; i = i + 1) begin
                if (opcode == OP_DMA_ENCRYPT)
                    send_request_crc_byte(i[7:0]);
`ifdef H3_DMA_KNOWN_DECRYPT_INPUT
                else
                    send_request_crc_byte(i[7:0]);
`else
                else
                    send_request_crc_byte(ciphertext[i]);
`endif
            end
            if (opcode == OP_DMA_DECRYPT)
                for (i = 0; i < 16; i = i + 1)
                    send_request_crc_byte((i == 15 && tamper) ? (tag[i] ^ 8'h01) : tag[i]);
            send_uart_byte(request_crc[15:8]);
            send_uart_byte(request_crc[7:0]);
            #UART_BIT_NS;
            rx_capture_armed = 1'b0;
        end
    endtask

    task expect_dma_header;
        input [7:0] status;
        input [7:0] opcode;
        input [15:0] length;
        begin
            expect_uart_byte(8'h5a);
            response_crc = 16'hffff;
            expect_response_crc_byte(status);
            expect_response_crc_byte(8'd0);
            expect_response_crc_byte(opcode);
            expect_response_crc_byte(length >> 8);
            expect_response_crc_byte(length);
        end
    endtask

    task arm_tx_capture;
        begin
            tx_capture_armed = 1'b1;
            tx_capturing = 1'b0;
            tx_count = 0;
            fifo_pop_started = 1'b0;
            fifo_pop_count = 0;
            fifo_pop_crc = 16'h0;
            fifo_push_started = 1'b0;
            fifo_push_count = 0;
            fifo_push_crc = 16'h0;
            tx_push_frame_count = 0;
            tx_pop_frame_count = 0;
        end
    endtask

    task wait_tx_frame;
        input integer expected_bytes;
        integer timeout;
        begin
            // The serializer alone needs 320 fabric cycles per byte at the
            // production sampling ratio; firmware also polls TX space and
            // updates CRC16. Scale this local watchdog for 1/8 KiB frames
            // while the independent simulation timeout still catches a hang.
            timeout = 1000000 + expected_bytes * 2048;
            while (tx_count < expected_bytes && timeout > 0) begin
                @(posedge clk);
                timeout = timeout - 1;
            end
            tx_capture_armed = 1'b0;
            if (timeout == 0)
                $fatal(1, "TX FIFO frame capture timeout rx=%0d push=%0d pop=%0d expected=%0d first=%02h status=%02h pc=%h busy=%b ascon_status=%h tx_empty=%b tx_full=%b",
                       tx_count, tx_push_frame_count, tx_pop_frame_count, expected_bytes,
                       tx_count == 0 ? 8'h00 : tx_frame[0],
                       tx_count < 2 ? 8'h00 : tx_frame[1],
                       dut.u_cpu0.pc_if, dut.ascon_busy_o,
                       dut.u_ascon.u_slave.status_word,
                       dut.u_uart.tx_fifo_empty, dut.u_uart.tx_fifo_full);
        end
    endtask

    task check_tx_crc;
        input integer total_bytes;
        integer i;
        begin
            if (tx_push_frame_count != total_bytes || tx_pop_frame_count != total_bytes)
                $fatal(1, "TX FIFO frame length mismatch push=%0d pop=%0d expected=%0d",
                       tx_push_frame_count, tx_pop_frame_count, total_bytes);
            for (i = 0; i < total_bytes; i = i + 1) begin
                if (tx_push_frame[i] !== tx_pop_frame[i])
                    $fatal(1, "TX FIFO data mismatch index=%0d push=%02h pop=%02h",
                           i, tx_push_frame[i], tx_pop_frame[i]);
                if (tx_push_frame[i] !== tx_frame[i])
                    $fatal(1, "UART serializer/receiver mismatch index=%0d push=%02h rx=%02h",
                           i, tx_push_frame[i], tx_frame[i]);
            end
            response_crc = 16'hffff;
            for (i = 1; i < total_bytes - 2; i = i + 1)
                response_crc = crc16_update(response_crc, tx_frame[i]);
            if (tx_frame[total_bytes-2] !== response_crc[15:8] ||
                tx_frame[total_bytes-1] !== response_crc[7:0])
                $fatal(1, "TX FIFO response CRC mismatch got=%02h%02h expected=%04h push_crc=%04h push_count=%0d pop_crc=%04h pop_count=%0d",
                       tx_frame[total_bytes-2], tx_frame[total_bytes-1], response_crc,
                       fifo_push_crc, fifo_push_count, fifo_pop_crc, fifo_pop_count);
        end
    endtask

    task check_rx_request;
        input [7:0] opcode;
        input tamper;
        integer i;
        integer expected_bytes;
        reg [15:0] expected_crc;
        begin
            expected_bytes = 1 + 1 + 1 + 2 + 16 + DMA_BYTES +
                             ((opcode == OP_DMA_DECRYPT) ? 16 : 0) + 2;
            if (rx_frame_count != expected_bytes)
                $fatal(1, "RX request length mismatch got=%0d expected=%0d pc=%h rx_empty=%b rx_full=%b uart_status=%h",
                       rx_frame_count, expected_bytes, dut.u_cpu0.pc_if,
                       dut.u_uart.rx_fifo_empty, dut.u_uart.rx_fifo_full,
                       dut.u_uart.u_axi.rdata_r);
            if (rx_frame[0] !== 8'ha5 || rx_frame[1] !== 8'd0 || rx_frame[2] !== opcode ||
                rx_frame[3] !== ((DMA_BYTES >> 8) & 8'hff) ||
                rx_frame[4] !== (DMA_BYTES & 8'hff))
                $fatal(1, "RX request header mismatch %02h %02h %02h %02h %02h",
                       rx_frame[0], rx_frame[1], rx_frame[2], rx_frame[3], rx_frame[4]);
            expected_crc = 16'hffff;
            for (i = 1; i < expected_bytes - 2; i = i + 1)
                expected_crc = crc16_update(expected_crc, rx_frame[i]);
            if (rx_frame[expected_bytes - 2] !== expected_crc[15:8] ||
                rx_frame[expected_bytes - 1] !== expected_crc[7:0])
                $fatal(1, "RX request CRC mismatch got=%02h%02h expected=%04h",
                       rx_frame[expected_bytes - 2], rx_frame[expected_bytes - 1], expected_crc);
        end
    endtask

    task wait_uart_drain;
        integer timeout;
        begin
            timeout = 3000000;
            while (dut.uart_active_o && timeout > 0) begin
                @(posedge clk);
                timeout = timeout - 1;
            end
            if (timeout == 0)
                $fatal(1, "UART did not drain after long DMA response");
            // Keep a real idle interval between independent host frames.  A
            // task-driven sender can otherwise assert the next start bit in
            // the same simulation timestep in which the UART finishes its
            // final stop bit, an ordering that no physical UART source uses.
            #(2 * UART_BIT_NS);
        end
    endtask

    initial begin
        #40; por_n = 1'b1; ext_rst_n = 1'b1;
        #100; dut.u_uart.u_axi.baud_div_r = UART_DIVISOR;
        expect_uart_byte("H"); expect_uart_byte("E"); expect_uart_byte("L");
        expect_uart_byte("L"); expect_uart_byte("O"); expect_uart_byte(" ");
        expect_uart_byte("K"); expect_uart_byte("A"); expect_uart_byte("T");
        expect_uart_byte(" "); expect_uart_byte("P"); expect_uart_byte("A");
        expect_uart_byte("S"); expect_uart_byte("S"); expect_uart_byte(8'h0d); expect_uart_byte(8'h0a);

        #1000;
        $display("[INFO] DMA UART: sending encrypt request");
        arm_tx_capture;
        send_dma_request(OP_DMA_ENCRYPT, 1'b0);
        check_rx_request(OP_DMA_ENCRYPT, 1'b0);
        wait_tx_frame(DMA_BYTES + 24); // SOF + 5-byte header + payload + tag + CRC
        if (tx_frame[0] !== 8'h5a || tx_frame[1] !== 8'd0 ||
            tx_frame[2] !== 8'd0 || tx_frame[3] !== OP_DMA_ENCRYPT ||
            tx_frame[4] !== ((DMA_BYTES >> 8) & 8'hff) ||
            tx_frame[5] !== (DMA_BYTES & 8'hff))
            $fatal(1, "DMA encrypt response header invalid");
        for (index = 0; index < DMA_BYTES; index = index + 1) begin
            ciphertext[index] = tx_frame[6 + index];
        end
        for (index = 0; index < 16; index = index + 1)
            tag[index] = tx_frame[6 + DMA_BYTES + index];
        expected_tag = {dut.u_ascon.u_slave.reg_tag_0[0],
                        dut.u_ascon.u_slave.reg_tag_1[0],
                        dut.u_ascon.u_slave.reg_tag_2[0],
                        dut.u_ascon.u_slave.reg_tag_3[0]};
        for (index = 0; index < 16; index = index + 1)
            if (tag[index] !== expected_tag[127 - index * 8 -: 8]) begin
                $display("DMA tag=%02h%02h%02h%02h%02h%02h%02h%02h%02h%02h%02h%02h%02h%02h%02h%02h core=%032h",
                         tag[0], tag[1], tag[2], tag[3], tag[4], tag[5], tag[6], tag[7],
                         tag[8], tag[9], tag[10], tag[11], tag[12], tag[13], tag[14], tag[15],
                         expected_tag);
                $fatal(1, "DMA tag byte order mismatch index=%0d got=%02h expected=%02h",
                       index, tag[index], expected_tag[127 - index * 8 -: 8]);
            end
        check_tx_crc(DMA_BYTES + 24);
        wait_uart_drain;

        $display("[INFO] DMA UART: sending valid decrypt request");
        arm_tx_capture;
        send_dma_request(OP_DMA_DECRYPT, 1'b0);
        check_rx_request(OP_DMA_DECRYPT, 1'b0);
        wait_tx_frame(DMA_BYTES + 8); // SOF + header + plaintext + CRC
        if (tx_frame[0] !== 8'h5a || tx_frame[1] !== 8'd0 ||
            tx_frame[2] !== 8'd0 || tx_frame[3] !== OP_DMA_DECRYPT ||
            tx_frame[4] !== ((DMA_BYTES >> 8) & 8'hff) ||
            tx_frame[5] !== (DMA_BYTES & 8'hff))
            $fatal(1, "DMA decrypt response header invalid");
        for (index = 0; index < DMA_BYTES; index = index + 1) begin
            if (tx_frame[6 + index] !== index[7:0])
                $fatal(1, "DMA round-trip mismatch index=%0d got=%02h", index, tx_frame[6 + index]);
        end
        check_tx_crc(DMA_BYTES + 8);
        wait_uart_drain;

        $display("[INFO] DMA UART: sending tampered decrypt request");
        arm_tx_capture;
        send_dma_request(OP_DMA_DECRYPT, 1'b1);
        check_rx_request(OP_DMA_DECRYPT, 1'b1);
        wait_tx_frame(8); // SOF + header with zero length + CRC
        if (tx_frame[0] !== 8'h5a || tx_frame[1] !== 8'd2 ||
            tx_frame[2] !== 8'd0 || tx_frame[3] !== OP_DMA_DECRYPT ||
            tx_frame[4] !== 8'd0 || tx_frame[5] !== 8'd0)
            $fatal(1, "DMA tamper response is not TAG_FAIL with zero payload");
        check_tx_crc(8);
`ifdef H3_DMA_ACTIVE_DUMP
        if (!dma_power_vcd_done)
            $fatal(1, "DMA active power VCD window did not complete");
`endif
        $display("[PASS] firmware DMA UART %0d B encrypt/decrypt/tamper", DMA_BYTES);
        $finish;
    end

    initial begin
        #SIM_TIMEOUT_NS;
        $fatal(1, "firmware DMA UART test timeout pc=%h busy=%b status=%h blocks=%0d/%0d buffered=%0d stage=%0d/%0d release=%b writes=%0d/%0d wr_state=%0d remaining=%0d fifo=%0d",
               dut.u_cpu0.pc_if, dut.ascon_busy_o, dut.u_ascon.u_slave.status_word,
               dut.u_ascon.u_dma.u_ctrl_fsm.core_blocks_fed,
               dut.u_ascon.u_dma.u_ctrl_fsm.total_blocks,
               dut.u_ascon.u_dma.u_ctrl_fsm.payload_blocks_buffered,
               dut.u_ascon.u_dma.u_ctrl_fsm.auth_stage_rd,
               dut.u_ascon.u_dma.u_ctrl_fsm.auth_stage_wr,
               dut.u_ascon.u_dma.u_ctrl_fsm.auth_release,
               dut.u_ascon.u_dma.u_ctrl_fsm.wr_beats_done,
               dut.u_ascon.u_dma.u_ctrl_fsm.expected_wr_beats,
               dut.u_ascon.u_dma.u_wr_engine.state,
               dut.u_ascon.u_dma.u_wr_engine.remaining_beats,
               dut.u_ascon.u_dma.wr_fifo_count);
    end

endmodule
