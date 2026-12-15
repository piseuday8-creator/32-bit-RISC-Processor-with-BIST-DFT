`timescale 1ns/1ps
// =============================================================================
// Module      : imem
// Description : Instruction memory, simulation model. Asynchronous read.
//               Loaded by the testbench with $readmemh.
//               For synthesis / DFT this is replaced by an SRAM macro (or left
//               outside the core): it is NOT part of riscv_core.
// =============================================================================
module imem #(
    parameter DEPTH_WORDS = 1024            // 4 KB
) (
    input  wire [31:0] addr,
    output wire [31:0] rdata
);
    reg [31:0] mem [0:DEPTH_WORDS-1];
    integer i;
    initial for (i = 0; i < DEPTH_WORDS; i = i + 1) mem[i] = 32'h0000_0013; // NOP

    assign rdata = mem[addr[$clog2(DEPTH_WORDS)+1:2]];
endmodule
