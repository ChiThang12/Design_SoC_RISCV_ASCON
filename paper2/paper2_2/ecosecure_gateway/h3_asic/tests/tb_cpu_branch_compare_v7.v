`timescale 1ns/1ps

// Directed architectural test for the v7 branch-compare fast path.
// Every branch consumes values produced by the two immediately preceding
// instructions, exercising WB forwarding on rs1 and MEM forwarding on rs2.
// Taken cases also prove that the fall-through poison instruction is flushed.
module tb_cpu_branch_compare_v7;
    reg clk = 1'b0;
    reg rst = 1'b1;
    wire [31:0] imem_addr, dcache_addr, dcache_wdata;
    wire imem_valid, dcache_req, dcache_we;
    wire [3:0] dcache_wstrb;
    reg [31:0] imem [0:255];
    reg [31:0] dmem [0:63];

    integer i;
    integer pc;
    integer failures;

    always #2 clk = ~clk; // 250 MHz

    riscv_cpu_core dut (
        .clk(clk), .rst(rst),
        .imem_addr(imem_addr), .imem_valid(imem_valid),
        .imem_rdata(imem[imem_addr[9:2]]), .imem_ready(imem_valid),
        .dcache_addr(dcache_addr), .dcache_wdata(dcache_wdata),
        .dcache_wstrb(dcache_wstrb), .dcache_req(dcache_req),
        .dcache_we(dcache_we), .dcache_rdata(dmem[dcache_addr[7:2]]),
        .dcache_ready(dcache_req), .dcache_fence_type(),
        .external_irq(1'b0), .timer_irq(1'b0), .sw_irq(1'b0),
        .wfi_wake_event(1'b0), .debug_haltreq(1'b0),
        .debug_resumereq(1'b0), .debug_halted(), .debug_running(),
        .cpu_wfi_o(), .perf_stall_o(), .perf_instr_ret_o()
    );

    function [31:0] enc_addi;
        input [4:0] rd;
        input [4:0] rs1;
        input integer imm;
        begin
            enc_addi = {imm[11:0], rs1, 3'b000, rd, 7'b0010011};
        end
    endfunction

    function [31:0] enc_branch;
        input [2:0] funct3;
        input [4:0] rs1;
        input [4:0] rs2;
        input integer offset;
        begin
            enc_branch = {offset[12], offset[10:5], rs2, rs1, funct3,
                          offset[4:1], offset[11], 7'b1100011};
        end
    endfunction

    function [31:0] enc_store;
        input [4:0] rs2;
        input [4:0] rs1;
        input integer offset;
        begin
            enc_store = {offset[11:5], rs2, rs1, 3'b010,
                         offset[4:0], 7'b0100011};
        end
    endfunction

    function [31:0] enc_load;
        input [4:0] rd;
        input [4:0] rs1;
        input integer offset;
        begin
            enc_load = {offset[11:0], rs1, 3'b010, rd, 7'b0000011};
        end
    endfunction

    task emit_case;
        input [2:0] funct3;
        input integer lhs;
        input integer rhs;
        input expect_taken;
        input integer slot;
        begin
            // x20 is the per-case pass marker. A correct branch leaves it at 1.
            imem[pc] = enc_addi(5'd20, 5'd0, expect_taken ? 1 : 0); pc = pc + 1;
            imem[pc] = enc_addi(5'd5,  5'd0, lhs);                  pc = pc + 1;
            imem[pc] = enc_addi(5'd6,  5'd0, rhs);                  pc = pc + 1;
            imem[pc] = enc_branch(funct3, 5'd5, 5'd6, 8);          pc = pc + 1;
            imem[pc] = enc_addi(5'd20, 5'd0, expect_taken ? 0 : 1); pc = pc + 1;
            imem[pc] = enc_store(5'd20, 5'd2, slot * 4);           pc = pc + 1;
        end
    endtask

    always @(posedge clk)
        if (dcache_req && dcache_we)
            dmem[dcache_addr[7:2]] <= dcache_wdata;

    initial begin
        for (i = 0; i < 256; i = i + 1)
            imem[i] = 32'h00000013;
        for (i = 0; i < 64; i = i + 1)
            dmem[i] = 32'd0;

        pc = 0;
        imem[pc] = 32'h10000137; pc = pc + 1; // lui x2,0x10000

        emit_case(3'b000,  5,  5, 1,  0); // BEQ  taken
        emit_case(3'b000,  5,  6, 0,  1); // BEQ  not taken
        emit_case(3'b001,  5,  6, 1,  2); // BNE  taken
        emit_case(3'b001,  5,  5, 0,  3); // BNE  not taken
        emit_case(3'b100, -1,  1, 1,  4); // BLT  taken (signed)
        emit_case(3'b100,  1, -1, 0,  5); // BLT  not taken
        emit_case(3'b101,  1, -1, 1,  6); // BGE  taken (signed)
        emit_case(3'b101, -1,  1, 0,  7); // BGE  not taken
        emit_case(3'b110,  1, -1, 1,  8); // BLTU taken (1 < 0xffffffff)
        emit_case(3'b110, -1,  1, 0,  9); // BLTU not taken
        emit_case(3'b111, -1,  1, 1, 10); // BGEU taken
        emit_case(3'b111,  1, -1, 0, 11); // BGEU not taken

        // Load-use hazard: branch follows LW immediately. The hazard unit must
        // stall it and the fast path must then consume the WB-forwarded value.
        dmem[32] = 32'd7;
        imem[pc] = enc_addi(5'd20, 5'd0, 1);       pc = pc + 1;
        imem[pc] = enc_addi(5'd6,  5'd0, 7);       pc = pc + 1;
        imem[pc] = enc_load(5'd5, 5'd2, 128);       pc = pc + 1;
        imem[pc] = enc_branch(3'b000, 5'd5, 5'd6, 8); pc = pc + 1;
        imem[pc] = enc_addi(5'd20, 5'd0, 0);        pc = pc + 1;
        imem[pc] = enc_store(5'd20, 5'd2, 12 * 4);  pc = pc + 1;

        imem[pc] = 32'h10500073; // wfi

        repeat (3) @(posedge clk);
        rst = 1'b0;
        repeat (600) @(posedge clk);

        failures = 0;
        for (i = 0; i < 13; i = i + 1) begin
            if (dmem[i] !== 32'd1) begin
                $display("[FAIL] branch case %0d signature=%08x expected=00000001", i, dmem[i]);
                failures = failures + 1;
            end
        end
        if (failures != 0)
            $fatal(1, "v7 branch compare regression failed: %0d/13", failures);
        $display("[PASS] v7 branch compare: 13/13 conditions, MEM/WB forwarding and load-use stall");
        $finish;
    end
endmodule
