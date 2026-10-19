`timescale 1ns/1ps

// UART program loader for ASIC SRAM IMEM.
// SIM_MODE=1 is retained for non-ASIC simulation only.  The Genus Tcl defines
// ASIC_SRAM_MACRO and h3_soc_top selects SIM_MODE=0 in that configuration.
module uart_boot_ctrl #(
    parameter CLK_FREQ   = 100_000_000,
    parameter BAUD_RATE  = 115200,
    parameter PROG_WORDS = 16384,
    parameter SIM_MODE   = 0,
    parameter BOOT_FILE  = "memory/program.hex"
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        uart_rx,
    output reg         boot_we,
    output reg [31:0]  boot_addr,
    output reg [31:0]  boot_wdata,
    output reg         boot_done
);
localparam ADDR_W = $clog2(PROG_WORDS);

generate
if (SIM_MODE == 1) begin : g_sim
    localparam [1:0] SS_IDLE = 2'd0, SS_WRITE = 2'd1, SS_DONE = 2'd2;
    reg [31:0] mem [0:PROG_WORDS-1];
    reg [1:0] state;
    reg [ADDR_W-1:0] widx;

`ifndef SYNTHESIS
    initial begin : load_mem
        reg [8*512-1:0] hex_path;
        if (!$value$plusargs("IMEM_HEX=%s", hex_path))
            hex_path = BOOT_FILE;
        $readmemh(hex_path, mem);
    end
`endif

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= SS_IDLE; widx <= {ADDR_W{1'b0}};
            boot_we <= 1'b0; boot_addr <= 32'd0; boot_wdata <= 32'd0; boot_done <= 1'b0;
        end else begin
            case (state)
                SS_IDLE: begin
                    state <= SS_WRITE; widx <= {ADDR_W{1'b0}}; boot_we <= 1'b0;
                end
                SS_WRITE: begin
                    boot_we <= 1'b1;
                    boot_addr <= {{(32-ADDR_W-2){1'b0}}, widx, 2'b00};
                    boot_wdata <= mem[widx];
                    if (widx == ADDR_W'(PROG_WORDS - 1)) state <= SS_DONE;
                    else widx <= widx + 1'b1;
                end
                SS_DONE: begin boot_we <= 1'b0; boot_done <= 1'b1; end
                default: state <= SS_IDLE;
            endcase
        end
    end
end else begin : g_uart
    localparam [19:0] BAUD_FULL = 20'(CLK_FREQ / BAUD_RATE - 1);
    localparam [19:0] BAUD_HALF = 20'(CLK_FREQ / BAUD_RATE / 2 - 1);
    localparam [2:0] ST_IDLE=3'd0, ST_CENTER=3'd1, ST_DATA=3'd2,
                     ST_STOP=3'd3, ST_DONE=3'd4;
    reg [2:0] state;
    reg [19:0] tick_cnt;
    reg [2:0] bit_cnt;
    reg [1:0] byte_cnt;
    reg [7:0] byte_reg;
    reg [23:0] word_buf;
    reg [ADDR_W-1:0] word_idx;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= ST_IDLE; tick_cnt <= 20'd0; bit_cnt <= 3'd0;
            byte_cnt <= 2'd0; byte_reg <= 8'd0; word_buf <= 24'd0;
            word_idx <= {ADDR_W{1'b0}};
            boot_we <= 1'b0; boot_addr <= 32'd0; boot_wdata <= 32'd0; boot_done <= 1'b0;
        end else begin
            boot_we <= 1'b0;
            case (state)
                ST_IDLE: begin
                    if (!uart_rx) begin tick_cnt <= 20'd0; state <= ST_CENTER; end
                end
                ST_CENTER: begin
                    if (tick_cnt == BAUD_HALF) begin
                        tick_cnt <= 20'd0;
                        if (!uart_rx) begin bit_cnt <= 3'd0; state <= ST_DATA; end
                        else state <= ST_IDLE;
                    end else tick_cnt <= tick_cnt + 20'd1;
                end
                ST_DATA: begin
                    if (tick_cnt == BAUD_FULL) begin
                        tick_cnt <= 20'd0;
                        byte_reg <= {uart_rx, byte_reg[7:1]};
                        if (bit_cnt == 3'd7) begin bit_cnt <= 3'd0; state <= ST_STOP; end
                        else bit_cnt <= bit_cnt + 3'd1;
                    end else tick_cnt <= tick_cnt + 20'd1;
                end
                ST_STOP: begin
                    if (tick_cnt == BAUD_FULL) begin
                        tick_cnt <= 20'd0;
                        if (byte_cnt == 2'd3) begin
                            boot_we <= 1'b1;
                            boot_addr <= {{(32-ADDR_W-2){1'b0}}, word_idx, 2'b00};
                            boot_wdata <= {byte_reg, word_buf};
                            byte_cnt <= 2'd0;
                            if (word_idx == ADDR_W'(PROG_WORDS - 1)) state <= ST_DONE;
                            else begin word_idx <= word_idx + 1'b1; state <= ST_IDLE; end
                        end else begin
                            case (byte_cnt)
                                2'd0: word_buf[7:0] <= byte_reg;
                                2'd1: word_buf[15:8] <= byte_reg;
                                2'd2: word_buf[23:16] <= byte_reg;
                                default: ;
                            endcase
                            byte_cnt <= byte_cnt + 2'd1;
                            state <= ST_IDLE;
                        end
                    end else tick_cnt <= tick_cnt + 20'd1;
                end
                ST_DONE: boot_done <= 1'b1;
                default: state <= ST_IDLE;
            endcase
        end
    end
end
endgenerate
endmodule
