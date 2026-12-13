`timescale 1ns/1ps

// Converts the CPU's request/ready instruction interface to a deterministic
// synchronous BRAM fetch.  Exactly one fetch can be outstanding.  IFU holds
// its PC while the request is outstanding; if a redirect arrives meanwhile,
// IFU latches the redirect and suppresses the old response itself.  Keeping
// stale-response handling at that architectural boundary removes a redundant
// 32-bit cpu_addr==pending_addr comparator from the BRAM-ready path.
module h3_imem_fetch_bridge (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] cpu_addr,
    input  wire        cpu_req,
    output wire [31:0] cpu_rdata,
    output wire        cpu_ready,
    output wire        mem_fetch_req,
    output wire [31:0] mem_fetch_addr,
    input  wire [31:0] mem_fetch_data,
    input  wire        mem_fetch_valid
);
    reg        pending;
    reg [31:0] pending_addr;

    assign mem_fetch_req  = pending;
    assign mem_fetch_addr = pending_addr;
    assign cpu_rdata      = mem_fetch_data;
    assign cpu_ready      = pending && mem_fetch_valid;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pending      <= 1'b0;
            pending_addr <= 32'd0;
        end else if (pending) begin
            if (cpu_ready)
                pending <= 1'b0;
        end else if (cpu_req) begin
            pending      <= 1'b1;
            pending_addr <= cpu_addr;
        end
    end
endmodule
