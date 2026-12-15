`timescale 1ns/1ps
// =============================================================================
// Module      : forwarding_unit
// Description : Selects the newest value of rs1/rs2 for the instruction in EX.
//               sel = 2'b00 : value read from the register file (ID/EX)
//               sel = 2'b10 : result of the instruction in MEM (EX/MEM)
//               sel = 2'b01 : result of the instruction in WB  (MEM/WB)
//               EX/MEM has priority because it is the newer result.
//               A load in MEM is never forwarded: the hazard unit stalls
//               the dependent instruction for one cycle instead.
// =============================================================================
module forwarding_unit (
    input  wire [4:0] id_ex_rs1,
    input  wire [4:0] id_ex_rs2,
    input  wire       ex_mem_reg_write,
    input  wire [4:0] ex_mem_rd,
    input  wire       mem_wb_reg_write,
    input  wire [4:0] mem_wb_rd,
    output reg  [1:0] fwd_a,
    output reg  [1:0] fwd_b
);
    always @(*) begin
        fwd_a = 2'b00;
        if (ex_mem_reg_write && (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs1))
            fwd_a = 2'b10;
        else if (mem_wb_reg_write && (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs1))
            fwd_a = 2'b01;

        fwd_b = 2'b00;
        if (ex_mem_reg_write && (ex_mem_rd != 5'd0) && (ex_mem_rd == id_ex_rs2))
            fwd_b = 2'b10;
        else if (mem_wb_reg_write && (mem_wb_rd != 5'd0) && (mem_wb_rd == id_ex_rs2))
            fwd_b = 2'b01;
    end
endmodule
