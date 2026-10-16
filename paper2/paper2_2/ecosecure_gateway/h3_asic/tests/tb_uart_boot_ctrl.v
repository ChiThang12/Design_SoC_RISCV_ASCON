`timescale 1ns/1ps

module tb_uart_boot_ctrl;
    reg clk = 0;
    reg rst_n = 0;
    reg uart_rx = 1;
    wire boot_we, boot_done;
    wire [31:0] boot_addr, boot_wdata;
    integer writes = 0;

    // Ten clocks/bit keeps this focused test short while exercising the exact
    // UART RX state machine used by the 100 MHz/115200 production parameters.
    uart_boot_ctrl #(.CLK_FREQ(10), .BAUD_RATE(1), .PROG_WORDS(2), .SIM_MODE(0)) dut (
        .clk(clk), .rst_n(rst_n), .uart_rx(uart_rx),
        .boot_we(boot_we), .boot_addr(boot_addr), .boot_wdata(boot_wdata), .boot_done(boot_done)
    );
    always #5 clk = ~clk;

    task send_bit;
        input value;
        begin
            uart_rx = value;
            repeat (10) @(posedge clk);
        end
    endtask
    task send_byte;
        input [7:0] value;
        integer bit_i;
        begin
            send_bit(1'b0);
            for (bit_i = 0; bit_i < 8; bit_i = bit_i + 1)
                send_bit(value[bit_i]);
            send_bit(1'b1);
        end
    endtask

    always @(posedge clk) begin
        #1;
        if (boot_we) begin
            if (writes == 0 && (boot_addr !== 0 || boot_wdata !== 32'h1122_3344))
                $fatal(1, "word0 addr=%h data=%h", boot_addr, boot_wdata);
            if (writes == 1 && (boot_addr !== 4 || boot_wdata !== 32'haabb_ccdd))
                $fatal(1, "word1 addr=%h data=%h", boot_addr, boot_wdata);
            writes = writes + 1;
        end
    end

    initial begin
        repeat (3) @(posedge clk);
        rst_n = 1;
        send_byte(8'h44); send_byte(8'h33); send_byte(8'h22); send_byte(8'h11);
        send_byte(8'hdd); send_byte(8'hcc); send_byte(8'hbb); send_byte(8'haa);
        repeat (20) @(posedge clk);
        if (writes != 2 || !boot_done) $fatal(1, "writes=%0d boot_done=%b", writes, boot_done);
        $display("PASS tb_uart_boot_ctrl");
        $finish;
    end
endmodule
