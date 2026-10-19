`timescale 1ns/1ps

// Directed functional/enable regression for the v5 multiplier change.
module tb_riscv_multiplier_enable_v5;
    reg         clk = 1'b0;
    reg         rst = 1'b1;
    reg         valid = 1'b0;
    reg  [1:0]  op = 2'b00;
    reg  [31:0] operand_a = 32'd0;
    reg  [31:0] operand_b = 32'd0;
    reg         hold = 1'b0;
    wire [31:0] result;

    always #2 clk = ~clk; // 250 MHz

    riscv_multiplier dut (
        .clk_i(clk),
        .rst_i(rst),
        .mul_valid_i(valid),
        .mul_op_i(op),
        .operand_a_i(operand_a),
        .operand_b_i(operand_b),
        .hold_i(hold),
        .mul_hold_e15_i(hold),
        .writeback_value_o(result)
    );

    task dispatch_and_check;
        input [1:0]  test_op;
        input [31:0] test_a;
        input [31:0] test_b;
        input [31:0] expected;
        begin
            @(negedge clk);
            op = test_op;
            operand_a = test_a;
            operand_b = test_b;
            valid = 1'b1;
            @(posedge clk);
            #1;
            valid = 1'b0;
            @(posedge clk);
            #1;
            if (result !== expected)
                $fatal(1, "multiplier mismatch op=%b a=%h b=%h got=%h expected=%h",
                       test_op, test_a, test_b, result, expected);
        end
    endtask

    reg [32:0] held_a;
    reg [32:0] held_b;
    initial begin
        repeat (3) @(posedge clk);
        @(negedge clk);
        rst = 1'b0;

        dispatch_and_check(2'b00, 32'd3, 32'd7, 32'd21);
        held_a = dut.operand_a_e1_q;
        held_b = dut.operand_b_e1_q;
        repeat (5) @(posedge clk);
        #1;
        if (dut.operand_a_e1_q !== held_a || dut.operand_b_e1_q !== held_b)
            $fatal(1, "inactive E1 operands did not hold");

        // MULH(-2, 3) = upper half of -6 = 0xffffffff.
        dispatch_and_check(2'b01, 32'hffff_fffe, 32'd3, 32'hffff_ffff);

        // A held dispatch must neither capture new operands nor alter output.
        held_a = dut.operand_a_e1_q;
        held_b = dut.operand_b_e1_q;
        @(negedge clk);
        operand_a = 32'h1234_5678;
        operand_b = 32'h0000_0009;
        op = 2'b00;
        valid = 1'b1;
        hold = 1'b1;
        repeat (2) @(posedge clk);
        #1;
        valid = 1'b0;
        hold = 1'b0;
        if (dut.operand_a_e1_q !== held_a || dut.operand_b_e1_q !== held_b)
            $fatal(1, "hold allowed E1 operand capture");
        if (result !== 32'hffff_ffff)
            $fatal(1, "hold changed multiplier output: %h", result);

        $display("[PASS] multiplier v5 valid/hold/operand-enable behavior");
        $finish;
    end

    initial begin
        #2000;
        $fatal(1, "multiplier v5 regression timeout");
    end
endmodule
