`timescale 1ns/1ps

module tb_h3_firmware_hello;
    reg clk = 1'b0;
    reg por_n = 1'b0;
    reg ext_rst_n = 1'b0;
    reg uart_rx = 1'b1;
    wire uart_tx;

    always #5 clk = ~clk;

    localparam integer UART_BIT_NS = 8680;
    reg [7:0] received;
    integer uart_bytes = 0;

    h3_soc_top #(
        .ENABLE_CPU1(0),
        .SIM_MODE(1), .MTIME_TICK_DIV(100), .UART_BAUD_DIV(16'd867),
        .IMEM_INIT_FILE("h3_fw/build/h3_gateway.hex")
    ) dut (
        .clk(clk), .por_n(por_n), .ext_rst_n(ext_rst_n),
        .uart_tx(uart_tx), .uart_rx(uart_rx),
        .ascon_busy_o(), .ascon_done_o(), .tag_fail_o(),
        .cpu_wfi_o(), .uart_active_o()
    );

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
                $fatal(1, "UART stop bit missing");
        end
    endtask

    task expect_uart_byte;
        input [7:0] expected;
        begin
            recv_uart_byte(received);
            if (received !== expected)
                $fatal(1, "UART mismatch: got=%h expected=%h", received, expected);
            uart_bytes = uart_bytes + 1;
        end
    endtask

    initial begin
        #40;
        por_n = 1'b1;
        ext_rst_n = 1'b1;
        expect_uart_byte("H"); expect_uart_byte("E"); expect_uart_byte("L"); expect_uart_byte("L"); expect_uart_byte("O");
        expect_uart_byte(" "); expect_uart_byte("K"); expect_uart_byte("A"); expect_uart_byte("T"); expect_uart_byte(" ");
        expect_uart_byte("P"); expect_uart_byte("A"); expect_uart_byte("S"); expect_uart_byte("S"); expect_uart_byte(8'h0d); expect_uart_byte(8'h0a);
        if ({dut.u_ascon.u_slave.reg_ctext_0[0], dut.u_ascon.u_slave.reg_ctext_1[0],
             dut.u_ascon.u_slave.reg_ctext_2[0], dut.u_ascon.u_slave.reg_ctext_3[0]} !==
                128'hc8e3fece044ce5cac3c8521118b7829b)
            $fatal(1, "KAT ciphertext register capture mismatch");
        if ({dut.u_ascon.u_slave.reg_tag_0[0], dut.u_ascon.u_slave.reg_tag_1[0],
             dut.u_ascon.u_slave.reg_tag_2[0], dut.u_ascon.u_slave.reg_tag_3[0]} !==
                128'h97ccde364201c1fc0291d9591d27eca0)
            $fatal(1, "KAT tag register capture mismatch");
        $display("[PASS] Firmware boot banner and ASCON NIST KAT");
        $finish;
    end

    initial begin
        #5000000;
        $fatal(1, "firmware boot incomplete: uart_bytes=%0d pc=%h wfi=%b",
               uart_bytes, dut.u_cpu0.pc_if, dut.cpu_wfi_o);
    end

endmodule
