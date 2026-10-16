`timescale 1ns/1ps

module tb_cache_data_macro;
    reg clk = 1'b0;
    reg rst_n = 1'b1;
    reg [4:0] i_read_index, i_write_index;
    reg [2:0] i_read_offset, i_write_offset;
    reg i_write_enable;
    reg [31:0] i_write_data;
    wire [31:0] i_read_data;
    reg [5:0] d_read_index, d_read_all_index, d_write_index;
    reg [1:0] d_read_offset, d_write_offset;
    reg d_write_enable;
    reg [31:0] d_write_data;
    reg [3:0] d_write_strb;
    wire [31:0] d_read_data, d_word0, d_word1, d_word2, d_word3;

    icache_data_array u_icache (
        .clk(clk), .rst_n(rst_n), .read_index(i_read_index), .read_offset(i_read_offset), .read_data(i_read_data),
        .write_enable(i_write_enable), .write_index(i_write_index), .write_offset(i_write_offset), .write_data(i_write_data)
    );
    dcache_data_array u_dcache (
        .clk(clk), .rst_n(rst_n), .read_index(d_read_index), .read_offset(d_read_offset), .read_data(d_read_data),
        .read_all_index(d_read_all_index), .read_word_0(d_word0), .read_word_1(d_word1), .read_word_2(d_word2), .read_word_3(d_word3),
        .write_enable(d_write_enable), .write_index(d_write_index), .write_offset(d_write_offset), .write_data(d_write_data), .write_strb(d_write_strb)
    );
    always #5 clk = ~clk;

    task dwrite;
        input [5:0] index;
        input [1:0] offset;
        input [31:0] data;
        input [3:0] strb;
        begin
            @(negedge clk);
            d_write_enable=1; d_write_index=index; d_write_offset=offset; d_write_data=data; d_write_strb=strb;
            @(negedge clk);
            d_write_enable=0;
        end
    endtask

    initial begin
        i_read_index=0; i_read_offset=0; i_write_index=0; i_write_offset=0; i_write_enable=0; i_write_data=0;
        d_read_index=0; d_read_all_index=0; d_read_offset=0; d_write_index=0; d_write_offset=0; d_write_enable=0; d_write_data=0; d_write_strb=0;
        @(negedge clk);
        i_write_enable=1; i_write_index=5; i_write_offset=3; i_write_data=32'h1020_3040;
        @(negedge clk);
        i_write_enable=0; i_read_index=5; i_read_offset=3;
        #1 if (i_read_data !== 32'h1020_3040) $fatal(1, "icache data=%h", i_read_data);

        dwrite(6'd9, 2'd2, 32'h1122_3344, 4'b1111);
        dwrite(6'd9, 2'd2, 32'hAABB_CCDD, 4'b0101);
        d_read_index=9; d_read_all_index=9; d_read_offset=2;
        #1 if (d_read_data !== 32'h11BB_33DD || d_word2 !== 32'h11BB_33DD) $fatal(1, "dcache data=%h word2=%h", d_read_data, d_word2);
        $display("PASS tb_cache_data_macro");
        $finish;
    end
endmodule
