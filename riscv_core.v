`timescale 1ns/1ps
// =============================================================================
// Module      : riscv_core
// Description : 32-bit RV32I, classic 5-stage in-order pipeline
//               IF -> ID -> EX -> MEM -> WB
//   - Full forwarding (EX/MEM and MEM/WB to EX) + register-file write-first
//     bypass (WB to ID).
//   - 1-cycle stall on load-use.
//   - Branches, JAL and JALR resolved in EX: 2-cycle penalty when taken
//     (static predict-not-taken).
//   - One clock, synchronous active-high reset on every flip-flop, no latches,
//     no gated clocks -> ready for full-scan insertion.
//   - Memories are outside the core (Harvard: separate instruction and data
//     ports). This module is the DFT target.
//   - FENCE / ECALL / EBREAK / CSR decode as NOP (no traps, no CSRs).
// =============================================================================
`include "riscv_defs.vh"

module riscv_core (
    input  wire        clk,
    input  wire        rst,            // synchronous, active high

    // instruction memory (asynchronous read)
    output wire [31:0] imem_addr,
    input  wire [31:0] imem_rdata,

    // data memory (asynchronous read, synchronous write)
    output wire [31:0] dmem_addr,
    output wire        dmem_we,
    output wire [3:0]  dmem_byte_en,
    output wire [31:0] dmem_wdata,
    input  wire [31:0] dmem_rdata,

    // status: one pulse per instruction that completes WB (for CPI counting)
    output wire        instr_retired
);
    localparam [31:0] NOP = 32'h0000_0013;   // addi x0, x0, 0

    // =========================================================================
    // Hazard / control wires (driven further down)
    // =========================================================================
    wire        stall, flush_if_id, bubble_id_ex;
    wire        ex_redirect;
    wire [31:0] ex_target;

    // =========================================================================
    // IF stage
    // =========================================================================
    reg  [31:0] pc;
    wire [31:0] pc_plus4 = pc + 32'd4;

    always @(posedge clk) begin
        if (rst)              pc <= 32'b0;
        else if (ex_redirect) pc <= ex_target;
        else if (!stall)      pc <= pc_plus4;
    end

    assign imem_addr = pc;

    // ---- IF/ID register ----
    reg [31:0] if_id_pc, if_id_inst;
    reg        if_id_valid;

    always @(posedge clk) begin
        if (rst || flush_if_id) begin
            if_id_pc    <= 32'b0;
            if_id_inst  <= NOP;
            if_id_valid <= 1'b0;
        end else if (!stall) begin
            if_id_pc    <= pc;
            if_id_inst  <= imem_rdata;
            if_id_valid <= 1'b1;
        end
    end

    // =========================================================================
    // ID stage
    // =========================================================================
    wire [4:0] id_rs1 = if_id_inst[19:15];
    wire [4:0] id_rs2 = if_id_inst[24:20];
    wire [4:0] id_rd  = if_id_inst[11:7];
    wire [2:0] id_f3  = if_id_inst[14:12];

    wire       id_reg_write, id_mem_read, id_mem_write;
    wire [1:0] id_wb_sel;
    wire       id_alu_src_a, id_alu_src_b;
    wire [3:0] id_alu_op;
    wire [2:0] id_imm_sel;
    wire       id_branch, id_jal, id_jalr;

    control_unit u_ctrl (
        .opcode    (if_id_inst[6:0]),
        .funct3    (id_f3),
        .funct7_5  (if_id_inst[30]),
        .reg_write (id_reg_write),
        .mem_read  (id_mem_read),
        .mem_write (id_mem_write),
        .wb_sel    (id_wb_sel),
        .alu_src_a (id_alu_src_a),
        .alu_src_b (id_alu_src_b),
        .alu_op    (id_alu_op),
        .imm_sel   (id_imm_sel),
        .branch    (id_branch),
        .jal       (id_jal),
        .jalr      (id_jalr)
    );

    wire [31:0] id_imm;
    imm_gen u_imm (.inst(if_id_inst), .imm_sel(id_imm_sel), .imm(id_imm));

    // WB-stage signals for the register-file write port
    wire        wb_reg_write;
    wire [4:0]  wb_rd;
    wire [31:0] wb_data;

    wire [31:0] id_rs1_data, id_rs2_data;
    regfile u_rf (
        .clk      (clk),
        .rst      (rst),
        .rs1_addr (id_rs1),
        .rs2_addr (id_rs2),
        .rs1_data (id_rs1_data),
        .rs2_data (id_rs2_data),
        .we       (wb_reg_write),
        .rd_addr  (wb_rd),
        .rd_data  (wb_data)
    );

    // ---- ID/EX register ----
    reg [31:0] id_ex_pc, id_ex_rs1_data, id_ex_rs2_data, id_ex_imm;
    reg [4:0]  id_ex_rs1, id_ex_rs2, id_ex_rd;
    reg [2:0]  id_ex_f3;
    reg        id_ex_reg_write, id_ex_mem_read, id_ex_mem_write;
    reg [1:0]  id_ex_wb_sel;
    reg        id_ex_alu_src_a, id_ex_alu_src_b;
    reg [3:0]  id_ex_alu_op;
    reg        id_ex_branch, id_ex_jal, id_ex_jalr;
    reg        id_ex_valid;

    always @(posedge clk) begin
        if (rst || bubble_id_ex) begin
            id_ex_pc        <= 32'b0;
            id_ex_rs1_data  <= 32'b0;
            id_ex_rs2_data  <= 32'b0;
            id_ex_imm       <= 32'b0;
            id_ex_rs1       <= 5'b0;
            id_ex_rs2       <= 5'b0;
            id_ex_rd        <= 5'b0;
            id_ex_f3        <= 3'b0;
            id_ex_reg_write <= 1'b0;
            id_ex_mem_read  <= 1'b0;
            id_ex_mem_write <= 1'b0;
            id_ex_wb_sel    <= `WB_ALU;
            id_ex_alu_src_a <= 1'b0;
            id_ex_alu_src_b <= 1'b0;
            id_ex_alu_op    <= `ALU_ADD;
            id_ex_branch    <= 1'b0;
            id_ex_jal       <= 1'b0;
            id_ex_jalr      <= 1'b0;
            id_ex_valid     <= 1'b0;
        end else begin
            id_ex_pc        <= if_id_pc;
            id_ex_rs1_data  <= id_rs1_data;
            id_ex_rs2_data  <= id_rs2_data;
            id_ex_imm       <= id_imm;
            id_ex_rs1       <= id_rs1;
            id_ex_rs2       <= id_rs2;
            id_ex_rd        <= id_rd;
            id_ex_f3        <= id_f3;
            id_ex_reg_write <= id_reg_write;
            id_ex_mem_read  <= id_mem_read;
            id_ex_mem_write <= id_mem_write;
            id_ex_wb_sel    <= id_wb_sel;
            id_ex_alu_src_a <= id_alu_src_a;
            id_ex_alu_src_b <= id_alu_src_b;
            id_ex_alu_op    <= id_alu_op;
            id_ex_branch    <= id_branch;
            id_ex_jal       <= id_jal;
            id_ex_jalr      <= id_jalr;
            id_ex_valid     <= if_id_valid;
        end
    end

    // =========================================================================
    // EX stage
    // =========================================================================
    // EX/MEM signals used for forwarding (declared here, driven below)
    reg         ex_mem_reg_write;
    reg  [4:0]  ex_mem_rd;
    wire [31:0] ex_mem_fwd_value;

    wire [1:0] fwd_a, fwd_b;
    forwarding_unit u_fwd (
        .id_ex_rs1        (id_ex_rs1),
        .id_ex_rs2        (id_ex_rs2),
        .ex_mem_reg_write (ex_mem_reg_write),
        .ex_mem_rd        (ex_mem_rd),
        .mem_wb_reg_write (wb_reg_write),
        .mem_wb_rd        (wb_rd),
        .fwd_a            (fwd_a),
        .fwd_b            (fwd_b)
    );

    wire [31:0] ex_rs1 = (fwd_a == 2'b10) ? ex_mem_fwd_value :
                         (fwd_a == 2'b01) ? wb_data          : id_ex_rs1_data;
    wire [31:0] ex_rs2 = (fwd_b == 2'b10) ? ex_mem_fwd_value :
                         (fwd_b == 2'b01) ? wb_data          : id_ex_rs2_data;

    wire [31:0] alu_a = id_ex_alu_src_a ? id_ex_pc  : ex_rs1;
    wire [31:0] alu_b = id_ex_alu_src_b ? id_ex_imm : ex_rs2;

    wire [31:0] ex_alu_result;
    /* verilator lint_off UNUSEDSIGNAL */
    wire        ex_alu_zero;       // not used: branch_unit does the compare
    /* verilator lint_on UNUSEDSIGNAL */
    alu u_alu (
        .a      (alu_a),
        .b      (alu_b),
        .alu_op (id_ex_alu_op),
        .result (ex_alu_result),
        .zero   (ex_alu_zero)
    );

    wire ex_taken;
    branch_unit u_br (
        .rs1    (ex_rs1),
        .rs2    (ex_rs2),
        .funct3 (id_ex_f3),
        .branch (id_ex_branch),
        .taken  (ex_taken)
    );

    wire [31:0] ex_pc_plus_imm = id_ex_pc + id_ex_imm;           // branch / JAL target
    wire [31:0] ex_pc_plus4    = id_ex_pc + 32'd4;               // link address

    assign ex_redirect = ex_taken || id_ex_jal || id_ex_jalr;
    assign ex_target   = id_ex_jalr ? {ex_alu_result[31:1], 1'b0} // (rs1 + imm) & ~1
                                    : ex_pc_plus_imm;

    hazard_unit u_haz (
        .id_ex_mem_read (id_ex_mem_read),
        .id_ex_rd       (id_ex_rd),
        .if_id_rs1      (id_rs1),
        .if_id_rs2      (id_rs2),
        .ex_redirect    (ex_redirect),
        .stall          (stall),
        .flush_if_id    (flush_if_id),
        .bubble_id_ex   (bubble_id_ex)
    );

    // ---- EX/MEM register ----
    reg [31:0] ex_mem_alu_result, ex_mem_store_data, ex_mem_pc_plus4;
    reg [2:0]  ex_mem_f3;
    reg        ex_mem_mem_write;
    reg [1:0]  ex_mem_wb_sel;
    reg        ex_mem_valid;

    always @(posedge clk) begin
        if (rst) begin
            ex_mem_alu_result <= 32'b0;
            ex_mem_store_data <= 32'b0;
            ex_mem_pc_plus4   <= 32'b0;
            ex_mem_rd         <= 5'b0;
            ex_mem_f3         <= 3'b0;
            ex_mem_reg_write  <= 1'b0;
            ex_mem_mem_write  <= 1'b0;
            ex_mem_wb_sel     <= `WB_ALU;
            ex_mem_valid      <= 1'b0;
        end else begin
            ex_mem_alu_result <= ex_alu_result;
            ex_mem_store_data <= ex_rs2;
            ex_mem_pc_plus4   <= ex_pc_plus4;
            ex_mem_rd         <= id_ex_rd;
            ex_mem_f3         <= id_ex_f3;
            ex_mem_reg_write  <= id_ex_reg_write;
            ex_mem_mem_write  <= id_ex_mem_write;
            ex_mem_wb_sel     <= id_ex_wb_sel;
            ex_mem_valid      <= id_ex_valid;
        end
    end

    // Value an instruction in MEM can forward (never a load: see hazard_unit)
    assign ex_mem_fwd_value = (ex_mem_wb_sel == `WB_PC4) ? ex_mem_pc_plus4
                                                         : ex_mem_alu_result;

    // =========================================================================
    // MEM stage
    // =========================================================================
    wire [31:0] mem_load_data;
    lsu u_lsu (
        .funct3     (ex_mem_f3),
        .addr_lo    (ex_mem_alu_result[1:0]),
        .mem_write  (ex_mem_mem_write),
        .store_data (ex_mem_store_data),
        .byte_en    (dmem_byte_en),
        .wdata      (dmem_wdata),
        .rdata      (dmem_rdata),
        .load_data  (mem_load_data)
    );

    assign dmem_addr = ex_mem_alu_result;
    assign dmem_we   = ex_mem_mem_write;

    // ---- MEM/WB register ----
    reg [31:0] mem_wb_alu_result, mem_wb_load_data, mem_wb_pc_plus4;
    reg [4:0]  mem_wb_rd;
    reg        mem_wb_reg_write;
    reg [1:0]  mem_wb_wb_sel;
    reg        mem_wb_valid;

    always @(posedge clk) begin
        if (rst) begin
            mem_wb_alu_result <= 32'b0;
            mem_wb_load_data  <= 32'b0;
            mem_wb_pc_plus4   <= 32'b0;
            mem_wb_rd         <= 5'b0;
            mem_wb_reg_write  <= 1'b0;
            mem_wb_wb_sel     <= `WB_ALU;
            mem_wb_valid      <= 1'b0;
        end else begin
            mem_wb_alu_result <= ex_mem_alu_result;
            mem_wb_load_data  <= mem_load_data;
            mem_wb_pc_plus4   <= ex_mem_pc_plus4;
            mem_wb_rd         <= ex_mem_rd;
            mem_wb_reg_write  <= ex_mem_reg_write;
            mem_wb_wb_sel     <= ex_mem_wb_sel;
            mem_wb_valid      <= ex_mem_valid;
        end
    end

    // =========================================================================
    // WB stage
    // =========================================================================
    assign instr_retired = mem_wb_valid;
    assign wb_reg_write  = mem_wb_reg_write;
    assign wb_rd        = mem_wb_rd;
    assign wb_data      = (mem_wb_wb_sel == `WB_MEM) ? mem_wb_load_data :
                          (mem_wb_wb_sel == `WB_PC4) ? mem_wb_pc_plus4  :
                                                       mem_wb_alu_result;
endmodule
