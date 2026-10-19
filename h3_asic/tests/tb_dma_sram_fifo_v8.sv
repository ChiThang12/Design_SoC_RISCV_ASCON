`timescale 1ns/1ps

module tb_dma_sram_fifo_v8;
    localparam DEPTH = 8;

    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg [63:0] din = 64'd0;
    reg push = 1'b0;
    reg pop = 1'b0;
    wire full, empty, fwft_valid;
    wire [63:0] dout, fwft_dout;
    wire [$clog2(DEPTH):0] count;

    reg [63:0] model [0:255];
    integer model_head = 0;
    integer model_count = 0;
    integer errors = 0;
    integer i;
    reg [63:0] expected_pop;
    reg push_ok;
    reg pop_ok;

    always #2 clk = ~clk;

    sync_fifo #(
        .WIDTH(64), .DEPTH(DEPTH), .USE_SRAM_BACKEND(1)
    ) dut (
        .clk(clk), .rst_n(rst_n), .din(din), .push(push), .full(full),
        .dout(dout), .pop(pop), .empty(empty), .fwft_dout(fwft_dout),
        .fwft_valid(fwft_valid), .count(count)
    );

    task step;
        input do_push;
        input do_pop;
        input [63:0] push_data;
        begin
            @(negedge clk);
            push = do_push;
            pop = do_pop;
            din = push_data;
            push_ok = do_push && (model_count < DEPTH);
            pop_ok = do_pop && (model_count > 0);
            expected_pop = (model_count > 0) ? model[model_head] : 64'd0;

            @(posedge clk);
            #1;
            if (pop_ok && (dout !== expected_pop)) begin
                $display("FAIL dout got=%h expected=%h", dout, expected_pop);
                errors = errors + 1;
            end
            if (pop_ok) begin
                model_head = model_head + 1;
                model_count = model_count - 1;
            end
            if (push_ok) begin
                model[model_head + model_count] = push_data;
                model_count = model_count + 1;
            end
            if (count !== model_count) begin
                $display("FAIL count got=%0d expected=%0d", count, model_count);
                errors = errors + 1;
            end
            if (empty !== (model_count == 0)) begin
                $display("FAIL empty got=%b expected=%b", empty, model_count == 0);
                errors = errors + 1;
            end
            if (full !== (model_count == DEPTH)) begin
                $display("FAIL full got=%b expected=%b", full, model_count == DEPTH);
                errors = errors + 1;
            end
            if (fwft_valid !== (model_count != 0)) begin
                $display("FAIL fwft_valid got=%b expected=%b", fwft_valid, model_count != 0);
                errors = errors + 1;
            end
            if ((model_count != 0) && (fwft_dout !== model[model_head])) begin
                $display("FAIL fwft got=%h expected=%h count=%0d", fwft_dout,
                         model[model_head], model_count);
                errors = errors + 1;
            end
        end
    endtask

    initial begin
        repeat (3) @(posedge clk);
        rst_n = 1'b1;

        // Empty push, single pop and one-entry simultaneous replacement.
        step(1, 0, 64'h1001);
        step(1, 1, 64'h1002);
        step(0, 1, 64'd0);

        // Fill, reject a push while full, then drain continuously.  This
        // proves the look-ahead read supplies a new FWFT head every cycle.
        for (i = 0; i < DEPTH; i = i + 1)
            step(1, 0, 64'h2000 + i);
        step(1, 0, 64'hdead_beef);
        for (i = 0; i < DEPTH; i = i + 1)
            step(0, 1, 64'd0);

        // Wrap pointers and exercise sustained simultaneous push/pop.
        for (i = 0; i < 6; i = i + 1)
            step(1, 0, 64'h3000 + i);
        for (i = 0; i < 24; i = i + 1)
            step(1, 1, 64'h4000 + i);
        while (model_count != 0)
            step(0, 1, 64'd0);

        step(0, 1, 64'd0);
        @(negedge clk);
        push = 0;
        pop = 0;
        if (errors == 0)
            $display("PASS tb_dma_sram_fifo_v8");
        else
            $fatal(1, "FAIL tb_dma_sram_fifo_v8 errors=%0d", errors);
        $finish;
    end
endmodule
