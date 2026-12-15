`timescale 1ns/1ps
// =============================================================================
// Module      : imm_gen
// Description : Builds the sign-extended 32-bit immediate for each format.
// =============================================================================
`include "riscv_defs.vh"

module imm_gen (
    /* verilator lint_off UNUSEDSIGNAL */
    input  wire [31:0] inst,          // bits [6:0] (opcode) not needed here
    /* verilator lint_on UNUSEDSIGNAL */
    input  wire [2:0]  imm_sel,
    output reg  [31:0] imm
);
    always @(*) begin
        case (imm_sel)
            `IMM_I: imm = {{20{inst[31]}}, inst[31:20]};
            `IMM_S: imm = {{20{inst[31]}}, inst[31:25], inst[11:7]};
            `IMM_B: imm = {{19{inst[31]}}, inst[31], inst[7],
                           inst[30:25], inst[11:8], 1'b0};
            `IMM_U: imm = {inst[31:12], 12'b0};
            `IMM_J: imm = {{11{inst[31]}}, inst[31], inst[19:12],
                           inst[20], inst[30:21], 1'b0};
            default: imm = 32'b0;
        endcase
    end
endmodule
