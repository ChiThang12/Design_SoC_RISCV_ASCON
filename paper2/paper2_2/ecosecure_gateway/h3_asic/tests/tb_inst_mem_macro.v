`timescale 1ns/1ps

// ASIC-mode protocol test: an SRAM macro has no $readmemh image, so IMEM is
// loaded via the existing sideband write interface before CPU/AXI reads.
module tb_inst_mem_macro;
    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg [31:0] pc = 0;
    reg fetch_req = 0;
    reg [31:0] fetch_addr = 0;
    wire [31:0] fetch_data;
    wire fetch_valid;
    reg [31:0] burst_addr = 0;
    reg [7:0] burst_len = 0;
    reg burst_req = 0;
    wire [31:0] burst_data;
    wire burst_valid, burst_last;
    reg burst_ready = 1;
    reg wr_en = 0;
    reg [31:0] wr_addr = 0;
    reg [31:0] wr_data = 0;
    reg [3:0] wr_strb = 0;
    wire [31:0] instruction;

    inst_mem #(.MEM_SIZE(65536)) dut (
        .clk(clk), .rst_n(rst_n), .PC(pc), .Instruction_Code(instruction),
        .fetch_req(fetch_req), .fetch_addr(fetch_addr), .fetch_data(fetch_data), .fetch_valid(fetch_valid),
        .burst_addr(burst_addr), .burst_len(burst_len), .burst_req(burst_req),
        .burst_data(burst_data), .burst_valid(burst_valid), .burst_last(burst_last), .burst_ready(burst_ready),
        .wr_en(wr_en), .wr_addr(wr_addr), .wr_data(wr_data), .wr_strb(wr_strb)
    );
    always #5 clk = ~clk;

    task boot_write;
        input [31:0] addr;
        input [31:0] data;
        input [3:0] strb;
        begin
            @(negedge clk);
            wr_en=1; wr_addr=addr; wr_data=data; wr_strb=strb;
            @(negedge clk);
            wr_en=0; wr_strb=0;
        end
    endtask

    initial begin
        repeat (2) @(posedge clk);
        rst_n = 1;
        boot_write(0, 32'h1122_3344, 4'b1111);
        boot_write(4, 32'h5566_7788, 4'b1111);
        boot_write(4, 32'hAABB_CCDD, 4'b0101);

        @(negedge clk);
        fetch_addr=4; fetch_req=1;
        @(posedge clk); #1;
        if (!fetch_valid || fetch_data !== 32'h55BB_77DD)
            $fatal(1, "fetch valid=%b data=%h", fetch_valid, fetch_data);
        @(negedge clk); fetch_req=0;

        @(negedge clk);
        burst_addr=0; burst_len=1; burst_req=1;
        @(posedge clk); #1;
        if (!burst_valid || burst_last || burst_data !== 32'h1122_3344)
            $fatal(1, "burst0 valid=%b last=%b data=%h", burst_valid, burst_last, burst_data);
        @(negedge clk); burst_req=0;
        @(posedge clk); #1;
        if (!burst_valid || !burst_last || burst_data !== 32'h55BB_77DD)
            $fatal(1, "burst1 valid=%b last=%b data=%h", burst_valid, burst_last, burst_data);
        $display("PASS tb_inst_mem_macro");
        $finish;
    end
endmodule
