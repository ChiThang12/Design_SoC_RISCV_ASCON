`timescale 1ns/1ps

module tb_ascon_core_nist_boundary;
`ifdef H3_ITER4
    localparam TEST_PERM_ARCH = 2;
`else
    localparam TEST_PERM_ARCH = 0;
`endif
    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg start = 1'b0;
    reg enc_dec = 1'b0;
    reg [127:0] key_in, nonce_in, ad_in, data_in, tag_received;
    reg ad_valid = 1'b0, ad_last = 1'b1;
    reg [6:0] ad_len = 7'd0;
    reg data_valid = 1'b0, data_last = 1'b1;
    reg [6:0] data_len = 7'd0;
    wire [127:0] data_out, tag_out;
    wire data_out_valid, data_ready, ad_ready, tag_valid, tag_match, done, busy;

    integer fd, count, ad_bytes, msg_bytes, vector_enc, index;
    integer pass_count, fail_count;
    reg [255:0] ad_buffer, input_buffer, expected_buffer, observed_buffer;
    reg [127:0] expected_tag;
    reg [127:0] block_value;
    reg [127:0] tampered_tag;
    reg [8191:0] line_str;

    ascon_CORE #(
        .G_COMB_RND_128(4),
        .G_COMB_RND_128A(4),
        .G_SBOX_PIPELINE(TEST_PERM_ARCH)
    ) dut (
        .clk(clk), .rst_n(rst_n), .start(start), .mode(2'b00), .enc_dec(enc_dec),
        .key_in(key_in), .nonce_in(nonce_in), .ad_in(ad_in), .ad_valid(ad_valid),
        .ad_last(ad_last), .ad_len(ad_len), .data_in(data_in), .data_valid(data_valid),
        .data_last(data_last), .data_len(data_len), .tag_received(tag_received),
        .data_out(data_out), .data_out_valid(data_out_valid), .data_ready(data_ready),
        .ad_ready(ad_ready), .tag_out(tag_out), .tag_valid(tag_valid), .tag_match(tag_match),
        .done(done), .busy(busy)
    );

    always #5 clk = ~clk;

    function [127:0] block_from_buffer;
        input [255:0] buffer;
        input integer total_bytes;
        input integer offset_bytes;
        input integer chunk_bytes;
        integer shift_bits;
        begin
            shift_bits = (total_bytes - offset_bytes - chunk_bytes) * 8;
            block_from_buffer = (buffer >> shift_bits) << ((16 - chunk_bytes) * 8);
        end
    endfunction

    task send_ad_block;
        input [127:0] value;
        input integer length;
        input is_last;
        begin
            wait (ad_ready);
            @(negedge clk);
            ad_in = value;
            ad_len = length;
            ad_last = is_last;
            ad_valid = 1'b1;
            @(negedge clk);
            ad_valid = 1'b0;
        end
    endtask

    task send_data_block;
        input [127:0] value;
        input integer length;
        input is_last;
        begin
            wait (data_ready);
            @(negedge clk);
            data_in = value;
            data_len = length;
            data_last = is_last;
            data_valid = 1'b1;
            @(negedge clk);
            data_valid = 1'b0;
            wait (data_out_valid);
        end
    endtask

    task run_vector;
        input tamper;
        integer offset_bytes;
        integer chunk_bytes;
        begin
            observed_buffer = 256'b0;
            enc_dec = vector_enc;
            tag_received = expected_tag;
            if (tamper)
                tag_received = expected_tag ^ 128'h1;
            @(negedge clk);
            start = 1'b1;
            @(negedge clk);
            start = 1'b0;

            if (ad_bytes == 0) begin
                ad_last = 1'b1;
            end else begin
                offset_bytes = 0;
                while (offset_bytes < ad_bytes) begin
                    chunk_bytes = ((ad_bytes - offset_bytes) > 16) ? 16 : (ad_bytes - offset_bytes);
                    block_value = block_from_buffer(ad_buffer, ad_bytes, offset_bytes, chunk_bytes);
                    send_ad_block(block_value, chunk_bytes, offset_bytes + chunk_bytes == ad_bytes);
                    offset_bytes = offset_bytes + chunk_bytes;
                end
            end

            if (msg_bytes == 0) begin
                data_last = 1'b1;
            end else begin
                offset_bytes = 0;
                while (offset_bytes < msg_bytes) begin
                    chunk_bytes = ((msg_bytes - offset_bytes) > 16) ? 16 : (msg_bytes - offset_bytes);
                    block_value = block_from_buffer(input_buffer, msg_bytes, offset_bytes, chunk_bytes);
                    send_data_block(block_value, chunk_bytes, offset_bytes + chunk_bytes == msg_bytes);
                    observed_buffer = observed_buffer | ((data_out >> ((16 - chunk_bytes) * 8)) << ((msg_bytes - offset_bytes - chunk_bytes) * 8));
                    offset_bytes = offset_bytes + chunk_bytes;
                end
            end

            wait (tag_valid);
            wait (done);
            if (tamper) begin
                if (tag_match !== 1'b0) begin
                    $display("[FAIL] tampered tag accepted ad=%0d msg=%0d", ad_bytes, msg_bytes);
                    fail_count = fail_count + 1;
                end else begin
                    $display("[PASS] tampered tag rejected ad=%0d msg=%0d", ad_bytes, msg_bytes);
                    pass_count = pass_count + 1;
                end
            end else if (observed_buffer !== expected_buffer || tag_out !== expected_tag ||
                         (vector_enc && tag_match !== 1'b1)) begin
                $display("[FAIL] enc=%0d ad=%0d msg=%0d out=%h expected=%h tag=%h expected_tag=%h match=%b",
                         vector_enc, ad_bytes, msg_bytes, observed_buffer, expected_buffer,
                         tag_out, expected_tag, tag_match);
                fail_count = fail_count + 1;
            end else begin
                $display("[PASS] enc=%0d ad=%0d msg=%0d", vector_enc, ad_bytes, msg_bytes);
                pass_count = pass_count + 1;
            end
            repeat (2) @(posedge clk);
        end
    endtask

    initial begin
        pass_count = 0;
        fail_count = 0;
        key_in = 0; nonce_in = 0; ad_in = 0; data_in = 0; tag_received = 0;
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        // The H3 bundle owns this vector file under src/, so the regression is
        // reproducible when launched from the H3 repository root.
        fd = $fopen("src/ascon/tb/nist_aead_boundary_vectors.hex", "r");
        if (fd == 0) begin
            $display("[FAIL] cannot open NIST boundary vector file");
            $fatal;
        end
        while (!$feof(fd)) begin
            count = $fscanf(fd, "%d %d %d %h %h %h %h %h %h\n",
                            ad_bytes, msg_bytes, vector_enc, key_in, nonce_in,
                            ad_buffer, input_buffer, expected_buffer, expected_tag);
            if (count == 9) begin
                run_vector(1'b0);
                if (vector_enc && ad_bytes == 16 && msg_bytes == 17)
                    run_vector(1'b1);
                if (vector_enc && ad_bytes == 16 && msg_bytes == 17) begin
                    input_buffer = input_buffer ^ 256'h1;
                    run_vector(1'b1);
                end
            end else begin
                index = $fgets(line_str, fd);
            end
        end
        $fclose(fd);
        $display("=== NIST boundary regression: %0d PASS, %0d FAIL ===", pass_count, fail_count);
        if (fail_count != 0) $fatal;
        $finish;
    end

    initial begin
        #5000000;
        $display("[FAIL] NIST boundary regression timeout");
        $fatal;
    end
endmodule
