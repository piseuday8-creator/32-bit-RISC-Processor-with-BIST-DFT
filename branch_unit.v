`timescale 1ns/1ps
// =============================================================================
// Module      : branch_unit
// Description : Branch condition check (EX stage) for BEQ/BNE/BLT/BGE/BLTU/BGEU.
// =============================================================================
module branch_unit (
    input  wire [31:0] rs1,
    input  wire [31:0] rs2,
    input  wire [2:0]  funct3,
    input  wire        branch,      // from control: this is a branch
    output reg         taken
);
    always @(*) begin
        taken = 1'b0;
        if (branch) begin
            case (funct3)
                3'b000: taken = (rs1 == rs2);                     // BEQ
                3'b001: taken = (rs1 != rs2);                     // BNE
                3'b100: taken = ($signed(rs1) <  $signed(rs2));   // BLT
                3'b101: taken = ($signed(rs1) >= $signed(rs2));   // BGE
                3'b110: taken = (rs1 <  rs2);                     // BLTU
                3'b111: taken = (rs1 >= rs2);                     // BGEU
                default: taken = 1'b0;
            endcase
        end
    end
endmodule
