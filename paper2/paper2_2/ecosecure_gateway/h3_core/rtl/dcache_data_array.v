// ============================================================================
// Module: dcache_data_array -- 64 x 16-byte write-back cache-line store
// ============================================================================
// A cache access and an eviction always operate on the same line in the
// controller. Storing a complete line here therefore replaces five unrelated
// combinational word reads with one line read and four word slices. This keeps
// the existing zero-latency cache protocol while allowing Vivado to infer
// distributed RAM instead of a large replicated register/mux structure.
// ============================================================================

module dcache_data_array (
    input wire clk,
    input wire rst_n,

    input wire [5:0]   read_index,
    input wire [1:0]   read_offset,
    output wire [31:0] read_data,

    input wire [5:0]   read_all_index,
    output wire [31:0] read_word_0,
    output wire [31:0] read_word_1,
    output wire [31:0] read_word_2,
    output wire [31:0] read_word_3,

    input wire         write_enable,
    input wire [5:0]   write_index,
    input wire [1:0]   write_offset,
    input wire [31:0]  write_data,
    input wire [3:0]   write_strb
);

`ifdef ASIC_SRAM_MACRO
    // Five replicated single-port stores provide the five independent read
    // views required by the existing controller.  Writes are mirrored into
    // every copy, with byte enables retained in each physical byte lane.
    wire [7:0] write_addr_flat = {write_index, write_offset};
    wire [7:0] read_addr_flat  = {read_index, read_offset};
    wire [7:0] ra0 = {read_all_index, 2'd0};
    wire [7:0] ra1 = {read_all_index, 2'd1};
    wire [7:0] ra2 = {read_all_index, 2'd2};
    wire [7:0] ra3 = {read_all_index, 2'd3};
    wire [31:0] rd_cpu_raw, rd0_raw, rd1_raw, rd2_raw, rd3_raw;

    h3_sram_1rw_256x32 u_cpu_read   (.clk(clk), .wr_en_i(write_enable), .wr_addr_i(write_addr_flat), .wr_data_i(write_data), .wr_strb_i(write_strb), .rd_addr_i(read_addr_flat), .rd_data_o(rd_cpu_raw));
    h3_sram_1rw_256x32 u_line_read0 (.clk(clk), .wr_en_i(write_enable), .wr_addr_i(write_addr_flat), .wr_data_i(write_data), .wr_strb_i(write_strb), .rd_addr_i(ra0), .rd_data_o(rd0_raw));
    h3_sram_1rw_256x32 u_line_read1 (.clk(clk), .wr_en_i(write_enable), .wr_addr_i(write_addr_flat), .wr_data_i(write_data), .wr_strb_i(write_strb), .rd_addr_i(ra1), .rd_data_o(rd1_raw));
    h3_sram_1rw_256x32 u_line_read2 (.clk(clk), .wr_en_i(write_enable), .wr_addr_i(write_addr_flat), .wr_data_i(write_data), .wr_strb_i(write_strb), .rd_addr_i(ra2), .rd_data_o(rd2_raw));
    h3_sram_1rw_256x32 u_line_read3 (.clk(clk), .wr_en_i(write_enable), .wr_addr_i(write_addr_flat), .wr_data_i(write_data), .wr_strb_i(write_strb), .rd_addr_i(ra3), .rd_data_o(rd3_raw));

    function automatic [31:0] forward_word;
        input [31:0] raw;
        input [7:0]  raddr;
        begin
            forward_word[7:0]   = (write_enable && (write_addr_flat == raddr) && write_strb[0]) ? write_data[7:0]   : raw[7:0];
            forward_word[15:8]  = (write_enable && (write_addr_flat == raddr) && write_strb[1]) ? write_data[15:8]  : raw[15:8];
            forward_word[23:16] = (write_enable && (write_addr_flat == raddr) && write_strb[2]) ? write_data[23:16] : raw[23:16];
            forward_word[31:24] = (write_enable && (write_addr_flat == raddr) && write_strb[3]) ? write_data[31:24] : raw[31:24];
        end
    endfunction
    assign read_data   = forward_word(rd_cpu_raw, read_addr_flat);
    assign read_word_0 = forward_word(rd0_raw, ra0);
    assign read_word_1 = forward_word(rd1_raw, ra1);
    assign read_word_2 = forward_word(rd2_raw, ra2);
    assign read_word_3 = forward_word(rd3_raw, ra3);
`else
    // Validity is reset in dcache_tag_array, so data storage needs no reset.
    // rst_n remains in the interface to preserve the existing integration.
    reg [127:0] data_array [0:63];

    function automatic [127:0] apply_write_strobes;
        input [127:0] line_in;
        input [1:0]   word_offset;
        input [31:0]  word_data;
        input [3:0]   word_strb;
        reg [127:0] line_out;
        begin
            line_out = line_in;
            case (word_offset)
                2'd0: begin
                    if (word_strb[0]) line_out[7:0]   = word_data[7:0];
                    if (word_strb[1]) line_out[15:8]  = word_data[15:8];
                    if (word_strb[2]) line_out[23:16] = word_data[23:16];
                    if (word_strb[3]) line_out[31:24] = word_data[31:24];
                end
                2'd1: begin
                    if (word_strb[0]) line_out[39:32] = word_data[7:0];
                    if (word_strb[1]) line_out[47:40] = word_data[15:8];
                    if (word_strb[2]) line_out[55:48] = word_data[23:16];
                    if (word_strb[3]) line_out[63:56] = word_data[31:24];
                end
                2'd2: begin
                    if (word_strb[0]) line_out[71:64] = word_data[7:0];
                    if (word_strb[1]) line_out[79:72] = word_data[15:8];
                    if (word_strb[2]) line_out[87:80] = word_data[23:16];
                    if (word_strb[3]) line_out[95:88] = word_data[31:24];
                end
                default: begin
                    if (word_strb[0]) line_out[103:96]  = word_data[7:0];
                    if (word_strb[1]) line_out[111:104] = word_data[15:8];
                    if (word_strb[2]) line_out[119:112] = word_data[23:16];
                    if (word_strb[3]) line_out[127:120] = word_data[31:24];
                end
            endcase
            apply_write_strobes = line_out;
        end
    endfunction

    always @(posedge clk) begin
        if (write_enable)
            data_array[write_index] <= apply_write_strobes(
                data_array[write_index], write_offset, write_data, write_strb);
    end

    // The controller supplies the same line on read_index and read_all_index.
    // Keep both ports for compatibility with the cache controller testbench.
    wire [127:0] raw_line = data_array[read_all_index];
    wire         line_collision = write_enable && (write_index == read_all_index);
    wire [127:0] selected_line = line_collision ?
        apply_write_strobes(raw_line, write_offset, write_data, write_strb) : raw_line;

    assign read_data   = read_offset == 2'd0 ? selected_line[31:0] :
                         read_offset == 2'd1 ? selected_line[63:32] :
                         read_offset == 2'd2 ? selected_line[95:64] :
                                                selected_line[127:96];
    assign read_word_0 = selected_line[31:0];
    assign read_word_1 = selected_line[63:32];
    assign read_word_2 = selected_line[95:64];
    assign read_word_3 = selected_line[127:96];

`endif
endmodule
