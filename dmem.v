`timescale 1ns/1ps
// =============================================================================
// Module      : dmem
// Description : Data memory, simulation model. Asynchronous read, synchronous
//               write with per-byte enables.
//               For synthesis / DFT this is replaced by an SRAM macro (or left
//               outside the core): it is NOT part of riscv_core.
// =============================================================================
module dmem #(
    parameter DEPTH_WORDS = 2048            // 8 KB, addresses 0x0000-0x1FFF
) (
    input  wire        clk,
    input  wire [31:0] addr,
    input  wire        we,
    input  wire [3:0]  byte_en,
    input  wire [31:0] wdata,
    output wire [31:0] rdata
);
    localparam AW = $clog2(DEPTH_WORDS);
    reg [31:0] mem [0:DEPTH_WORDS-1];
    integer i;
    initial for (i = 0; i < DEPTH_WORDS; i = i + 1) mem[i] = 32'b0;

    wire [AW-1:0] widx = addr[AW+1:2];

    always @(posedge clk) begin
        if (we) begin
            if (byte_en[0]) mem[widx][7:0]   <= wdata[7:0];
            if (byte_en[1]) mem[widx][15:8]  <= wdata[15:8];
            if (byte_en[2]) mem[widx][23:16] <= wdata[23:16];
            if (byte_en[3]) mem[widx][31:24] <= wdata[31:24];
        end
    end

    assign rdata = mem[widx];
endmodule
