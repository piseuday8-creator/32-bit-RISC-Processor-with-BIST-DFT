`timescale 1ns/1ps
// =============================================================================
// Module      : alu
// Description : RV32I ALU. Purely combinational. Every case has a default,
//               so no latches are inferred (keeps scan DRC clean later).
// =============================================================================
`include "riscv_defs.vh"

module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  alu_op,
    output reg  [31:0] result,
    output wire        zero
);
    wire [4:0] shamt = b[4:0];

    always @(*) begin
        case (alu_op)
            `ALU_ADD  : result = a + b;
            `ALU_SUB  : result = a - b;
            `ALU_AND  : result = a & b;
            `ALU_OR   : result = a | b;
            `ALU_XOR  : result = a ^ b;
            `ALU_SLL  : result = a << shamt;
            `ALU_SRL  : result = a >> shamt;
            `ALU_SRA  : result = $signed(a) >>> shamt;
            `ALU_SLT  : result = {31'b0, ($signed(a) < $signed(b))};
            `ALU_SLTU : result = {31'b0, (a < b)};
            `ALU_PASSB: result = b;
            default   : result = 32'b0;
        endcase
    end

    assign zero = (result == 32'b0);

endmodule
