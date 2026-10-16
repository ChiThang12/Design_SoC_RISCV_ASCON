`timescale 1ns/1ps

module tb_inst_mem_firmware;
    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg [31:0] pc = 32'd0;
    wire [31:0] instruction;

    always #5 clk = ~clk;

    inst_mem #(
        .MEM_SIZE(65536),
        .MEM_INIT_FILE("h3_fw/build/h3_gateway.hex")
    ) dut (
        .clk(clk), .rst_n(rst_n), .PC(pc), .Instruction_Code(instruction),
        .burst_addr(32'd0), .burst_len(8'd0), .burst_req(1'b0),
        .burst_data(), .burst_valid(), .burst_last(), .burst_ready(1'b0),
        .wr_en(1'b0), .wr_addr(32'd0), .wr_data(32'd0), .wr_strb(4'd0)
    );

    initial begin
        #12 rst_n = 1'b1;
        #10;
        // _start initializes sp at the top of the DMEM window.  The upper
        // immediate is 0x10010 for the 0x1001_0000 stack top.
        if (instruction !== 32'h10010117)
            $fatal(1, "reset stack initialization mismatch: %h", instruction);
        pc = 32'd12;
        #10;
        // The JALR immediate changes as firmware grows; verify the encoded
        // call instruction rather than a linker-layout-specific literal.
        if (instruction[6:0] !== 7'b1100111 || instruction[11:7] !== 5'd1)
            $fatal(1, "main-call JALR mismatch: %h", instruction);
        $display("[PASS] BRAM firmware image is 32-bit word aligned");
        $finish;
    end
endmodule
