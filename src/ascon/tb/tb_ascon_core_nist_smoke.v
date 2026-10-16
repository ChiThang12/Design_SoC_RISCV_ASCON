`timescale 1ns/1ps
`include "ascon/rtl/ascon_CORE.v"

module tb_ascon_core_nist_smoke;
    reg clk = 1'b0;
    reg rst_n = 1'b0;
    reg start = 1'b0;
    reg [1:0] mode = 2'b00;
    reg enc_dec = 1'b0;
    reg [127:0] key_in = 128'h000102030405060708090a0b0c0d0e0f;
    reg [127:0] nonce_in = 128'h101112131415161718191a1b1c1d1e1f;
    reg [127:0] ad_in = 128'h0;
    reg ad_valid = 1'b0, ad_last = 1'b1;
    reg [6:0] ad_len = 7'd0;
    reg [127:0] data_in = 128'h000102030405060708090a0b0c0d0e0f;
    reg data_valid = 1'b0, data_last = 1'b1;
    reg [6:0] data_len = 7'd16;
    reg [127:0] tag_received = 128'h0;
    wire [127:0] data_out, tag_out;
    wire data_out_valid, data_ready, ad_ready, tag_valid, tag_match, done, busy;

    ascon_CORE dut (
        .clk(clk), .rst_n(rst_n), .start(start), .mode(mode), .enc_dec(enc_dec),
        .key_in(key_in), .nonce_in(nonce_in), .ad_in(ad_in), .ad_valid(ad_valid),
        .ad_last(ad_last), .ad_len(ad_len), .data_in(data_in), .data_valid(data_valid),
        .data_last(data_last), .data_len(data_len), .tag_received(tag_received),
        .data_out(data_out), .data_out_valid(data_out_valid), .data_ready(data_ready),
        .ad_ready(ad_ready), .tag_out(tag_out), .tag_valid(tag_valid), .tag_match(tag_match),
        .done(done), .busy(busy)
    );

    always #5 clk = ~clk;

    task send_data;
        begin
            wait (busy);
            wait (!data_ready);
            wait (data_ready);
            @(negedge clk);
            data_valid = 1'b1;
            @(negedge clk);
            data_valid = 1'b0;
        end
    endtask

    task send_ad;
        begin
            wait (ad_ready);
            @(negedge clk);
            ad_valid = 1'b1;
            @(negedge clk);
            ad_valid = 1'b0;
        end
    endtask

    initial begin
        repeat (3) @(posedge clk);
        rst_n = 1'b1;
        @(negedge clk);
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
`ifdef NIST_AD16
        ad_in = 128'h000102030405060708090a0b0c0d0e0f;
        ad_len = 7'd16;
        ad_last = 1'b1;
        send_ad;
`endif
        send_data;
        wait (tag_valid);
`ifdef NIST_AD16
        if (data_out !== 128'h427a75ee5d9b70c085f5cde0091c1242 ||
            tag_out  !== 128'h99bfa1078c1ec1dbfbd5276ea8c6ceff) begin
            $display("[FAIL] NIST AD16 ct=%h tag=%h", data_out, tag_out);
            $fatal;
        end
`else
        if (data_out !== 128'hc8e3fece044ce5cac3c8521118b7829b ||
            tag_out  !== 128'h97ccde364201c1fc0291d9591d27eca0) begin
            $display("[FAIL] NIST smoke ct=%h tag=%h", data_out, tag_out);
            $fatal;
        end
`endif
        wait (done);
        $display("[PASS] NIST Ascon-AEAD128 smoke");
        $finish;
    end

    initial begin
        #200000;
        $display("[FAIL] NIST smoke timeout");
        $fatal;
    end
endmodule
