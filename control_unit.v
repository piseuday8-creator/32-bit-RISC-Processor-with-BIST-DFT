`timescale 1ns/1ps
// =============================================================================
// Module      : control_unit
// Description : Main decoder (ID stage). Produces every control signal the
//               later stages need. Unsupported opcodes (FENCE, SYSTEM, and
//               anything illegal) decode to a NOP: no register or memory write.
// =============================================================================
`include "riscv_defs.vh"

module control_unit (
    input  wire [6:0] opcode,
    input  wire [2:0] funct3,
    input  wire       funct7_5,     // inst[30]: SUB/SRA select

    output reg        reg_write,
    output reg        mem_read,
    output reg        mem_write,
    output reg  [1:0] wb_sel,       // `WB_ALU / `WB_MEM / `WB_PC4
    output reg        alu_src_a,    // 0 = rs1, 1 = PC   (AUIPC)
    output reg        alu_src_b,    // 0 = rs2, 1 = imm
    output reg  [3:0] alu_op,
    output reg  [2:0] imm_sel,
    output reg        branch,       // conditional branch
    output reg        jal,
    output reg        jalr
);
    // ALU operation from funct3 (shared by OP and OP-IMM)
    reg [3:0] alu_f3;
    always @(*) begin
        case (funct3)
            3'b000: alu_f3 = `ALU_ADD;
            3'b001: alu_f3 = `ALU_SLL;
            3'b010: alu_f3 = `ALU_SLT;
            3'b011: alu_f3 = `ALU_SLTU;
            3'b100: alu_f3 = `ALU_XOR;
            3'b101: alu_f3 = funct7_5 ? `ALU_SRA : `ALU_SRL;
            3'b110: alu_f3 = `ALU_OR;
            3'b111: alu_f3 = `ALU_AND;
            default: alu_f3 = `ALU_ADD;
        endcase
    end

    always @(*) begin
        // ---- defaults = NOP (prevents latches) ----
        reg_write = 1'b0;
        mem_read  = 1'b0;
        mem_write = 1'b0;
        wb_sel    = `WB_ALU;
        alu_src_a = 1'b0;
        alu_src_b = 1'b0;
        alu_op    = `ALU_ADD;
        imm_sel   = `IMM_I;
        branch    = 1'b0;
        jal       = 1'b0;
        jalr      = 1'b0;

        case (opcode)
            `OP_REG: begin                          // ADD, SUB, AND, ...
                reg_write = 1'b1;
                alu_op    = (funct3 == 3'b000 && funct7_5) ? `ALU_SUB : alu_f3;
            end
            `OP_IMM: begin                          // ADDI, SLLI, SRAI, ...
                reg_write = 1'b1;
                alu_src_b = 1'b1;
                imm_sel   = `IMM_I;
                // ADDI has no SUBI; only shifts use funct7_5
                alu_op    = (funct3 == 3'b000) ? `ALU_ADD : alu_f3;
            end
            `OP_LOAD: begin                         // LW, LH, LB, LHU, LBU
                reg_write = 1'b1;
                mem_read  = 1'b1;
                wb_sel    = `WB_MEM;
                alu_src_b = 1'b1;
                imm_sel   = `IMM_I;
            end
            `OP_STORE: begin                        // SW, SH, SB
                mem_write = 1'b1;
                alu_src_b = 1'b1;
                imm_sel   = `IMM_S;
            end
            `OP_BRANCH: begin                       // compare done in branch_unit
                branch    = 1'b1;
                imm_sel   = `IMM_B;
            end
            `OP_LUI: begin
                reg_write = 1'b1;
                alu_src_b = 1'b1;
                imm_sel   = `IMM_U;
                alu_op    = `ALU_PASSB;
            end
            `OP_AUIPC: begin
                reg_write = 1'b1;
                alu_src_a = 1'b1;
                alu_src_b = 1'b1;
                imm_sel   = `IMM_U;
            end
            `OP_JAL: begin
                reg_write = 1'b1;
                wb_sel    = `WB_PC4;
                imm_sel   = `IMM_J;
                jal       = 1'b1;
            end
            `OP_JALR: begin                         // target = (rs1 + imm) & ~1
                reg_write = 1'b1;
                wb_sel    = `WB_PC4;
                alu_src_b = 1'b1;
                imm_sel   = `IMM_I;
                jalr      = 1'b1;
            end
            default: ; // FENCE, SYSTEM, illegal -> NOP
        endcase
    end
endmodule
