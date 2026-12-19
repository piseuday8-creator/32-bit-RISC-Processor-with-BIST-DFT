// -----------------------------------------------------------------------------
// riscv_pc_scan_demo.v
// Small, self-contained demo of scan on a RISC-V style block:
//   * 32-bit program counter (PC <= PC + 4, or branch target)
//   * 32-bit IF/ID instruction register
// Both registers are made of scan flops and stitched into ONE scan chain:
//
//   scan_in -> PC[0..31] -> IR[0..31] -> scan_out      (64 flops)
//
// This mirrors what DFT Compiler does automatically on the full core,
// and is used by tb/tb_scan_chain.v to verify shift + capture behaviour.
// -----------------------------------------------------------------------------
`timescale 1ns/1ps

module riscv_pc_scan_demo (
    input  wire        clk,
    input  wire        rst_n,
    // functional inputs
    input  wire        branch_taken,
    input  wire [31:0] branch_target,
    input  wire [31:0] imem_rdata,      // instruction fetched from memory
    // functional outputs
    output wire [31:0] pc,
    output wire [31:0] instr,
    // DFT ports
    input  wire        scan_en,
    input  wire        scan_in,
    output wire        scan_out
);

    // Next-PC logic (combinational logic that ATPG will test)
    wire [31:0] pc_next = branch_taken ? branch_target : (pc + 32'd4);

    wire chain_mid;

    // PC register (first segment of the chain)
    scan_reg #(.WIDTH(32)) u_pc_reg (
        .clk     (clk),
        .rst_n   (rst_n),
        .scan_en (scan_en),
        .d       (pc_next),
        .si      (scan_in),
        .q       (pc),
        .so      (chain_mid)
    );

    // IF/ID instruction register (second segment of the chain)
    scan_reg #(.WIDTH(32)) u_ifid_reg (
        .clk     (clk),
        .rst_n   (rst_n),
        .scan_en (scan_en),
        .d       (imem_rdata),
        .si      (chain_mid),
        .q       (instr),
        .so      (scan_out)
    );

endmodule
