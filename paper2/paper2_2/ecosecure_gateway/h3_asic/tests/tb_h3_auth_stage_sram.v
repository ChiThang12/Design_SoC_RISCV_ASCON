`timescale 1ns/1ps

// Focused RTL check for the behavioral side of the ASIC auth-stage wrapper.
// The ASIC build selects the same interface with ASIC_SRAM_MACRO; that view
// is resolved by MEM2_1024X32 Liberty on the Genus server.
module tb_h3_auth_stage_sram;
    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg wr0_en, wr1_en, rd_en;
    reg [9:0] wr0_addr, wr1_addr, rd_addr;
    reg [63:0] wr0_data, wr1_data;
    wire [63:0] rd_data;
    wire rd_valid;

    h3_auth_stage_sram dut (
        .clk(clk), .rst_n(rst_n),
        .wr0_en_i(wr0_en), .wr0_addr_i(wr0_addr), .wr0_data_i(wr0_data),
        .wr1_en_i(wr1_en), .wr1_addr_i(wr1_addr), .wr1_data_i(wr1_data),
        .rd_en_i(rd_en), .rd_addr_i(rd_addr),
        .rd_data_o(rd_data), .rd_valid_o(rd_valid)
    );

    always #5 clk = ~clk;

    task expect_read;
        input [9:0] addr;
        input [63:0] expected;
        begin
            @(negedge clk);
            rd_addr = addr;
            rd_en = 1'b1;
            @(posedge clk);
            #1;
            if (!rd_valid || rd_data !== expected) begin
                $display("FAIL addr=%0d valid=%b data=%h expected=%h", addr, rd_valid, rd_data, expected);
                $fatal(1);
            end
            @(negedge clk);
            rd_en = 1'b0;
        end
    endtask

    initial begin
        wr0_en = 0; wr1_en = 0; rd_en = 0;
        wr0_addr = 0; wr1_addr = 0; rd_addr = 0;
        wr0_data = 0; wr1_data = 0;
        repeat (2) @(posedge clk);
        rst_n = 1'b1;

        // One cycle writes both interleaved banks, exactly as ASCON emits
        // a 128-bit result as two consecutive 64-bit beats.
        @(negedge clk);
        wr0_addr = 10'd0; wr0_data = 64'h0123_4567_89ab_cdef; wr0_en = 1'b1;
        wr1_addr = 10'd1; wr1_data = 64'hfeed_face_cafe_beef; wr1_en = 1'b1;
        @(negedge clk);
        wr0_en = 1'b0; wr1_en = 1'b0;

        expect_read(10'd0, 64'h0123_4567_89ab_cdef);
        expect_read(10'd1, 64'hfeed_face_cafe_beef);
        $display("PASS tb_h3_auth_stage_sram");
        $finish;
    end
endmodule
