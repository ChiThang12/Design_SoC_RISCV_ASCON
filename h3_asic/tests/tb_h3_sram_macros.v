`timescale 1ns/1ps

module tb_h3_sram_macros;
    reg clk = 1'b0;
    reg wr_en;
    reg [13:0] wr_addr;
    reg [31:0] wr_data;
    reg [3:0] wr_strb;
    reg rd_en;
    reg [13:0] rd_addr;
    wire [31:0] rd_data;
    reg rd0_en, rd1_en;
    reg [13:0] rd0_addr, rd1_addr;
    wire [31:0] rd0_data, rd1_data;

    h3_sram_1r1w_16384x32 u_dmem (
        .clk(clk), .wr_en_i(wr_en), .wr_addr_i(wr_addr),
        .wr_data_i(wr_data), .wr_strb_i(wr_strb),
        .rd_en_i(rd_en), .rd_addr_i(rd_addr), .rd_data_o(rd_data)
    );
    h3_sram_2r1w_16384x32 u_imem (
        .clk(clk), .wr_en_i(wr_en), .wr_addr_i(wr_addr),
        .wr_data_i(wr_data), .wr_strb_i(wr_strb),
        .rd0_en_i(rd0_en), .rd0_addr_i(rd0_addr), .rd0_data_o(rd0_data),
        .rd1_en_i(rd1_en), .rd1_addr_i(rd1_addr), .rd1_data_o(rd1_data)
    );

    always #5 clk = ~clk;

    task write_word;
        input [13:0] addr;
        input [31:0] data;
        input [3:0] strb;
        begin
            @(negedge clk);
            wr_en = 1'b1; wr_addr = addr; wr_data = data; wr_strb = strb;
            @(negedge clk);
            wr_en = 1'b0; wr_strb = 4'b0;
        end
    endtask

    task expect_dmem;
        input [13:0] addr;
        input [31:0] expected;
        begin
            @(negedge clk); rd_en = 1'b1; rd_addr = addr;
            @(posedge clk); #1;
            if (rd_data !== expected) begin
                $display("FAIL dmem addr=%0d data=%h expected=%h", addr, rd_data, expected);
                $fatal(1);
            end
            @(negedge clk); rd_en = 1'b0;
        end
    endtask

    initial begin
        wr_en = 0; wr_addr = 0; wr_data = 0; wr_strb = 0;
        rd_en = 0; rd_addr = 0; rd0_en = 0; rd1_en = 0; rd0_addr = 0; rd1_addr = 0;
        write_word(14'h0123, 32'h1122_3344, 4'b1111);
        write_word(14'h0123, 32'hAABB_CCDD, 4'b0101);
        expect_dmem(14'h0123, 32'h11BB_33DD);

        write_word(14'h0002, 32'h1234_5678, 4'b1111);
        write_word(14'h1003, 32'hCAFE_BABE, 4'b1111);
        @(negedge clk);
        rd0_en = 1'b1; rd0_addr = 14'h0002;
        rd1_en = 1'b1; rd1_addr = 14'h1003;
        @(posedge clk); #1;
        if (rd0_data !== 32'h1234_5678 || rd1_data !== 32'hCAFE_BABE) begin
            $display("FAIL imem rd0=%h rd1=%h", rd0_data, rd1_data);
            $fatal(1);
        end
        $display("PASS tb_h3_sram_macros");
        $finish;
    end
endmodule
