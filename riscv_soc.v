`timescale 1ns/1ps
// =============================================================================
// Module      : riscv_soc
// Description : Simulation top: core + instruction memory + data memory.
//               Only riscv_core is synthesised and gets DFT.
// =============================================================================
module riscv_soc (
    input  wire clk,
    input  wire rst,
    output wire instr_retired
);
    wire [31:0] imem_addr, imem_rdata;
    wire [31:0] dmem_addr, dmem_wdata, dmem_rdata;
    wire        dmem_we;
    wire [3:0]  dmem_byte_en;

    riscv_core u_core (
        .clk          (clk),
        .rst          (rst),
        .imem_addr    (imem_addr),
        .imem_rdata   (imem_rdata),
        .dmem_addr    (dmem_addr),
        .dmem_we      (dmem_we),
        .dmem_byte_en (dmem_byte_en),
        .dmem_wdata   (dmem_wdata),
        .dmem_rdata   (dmem_rdata),
        .instr_retired(instr_retired)
    );

    imem #(.DEPTH_WORDS(1024)) u_imem (
        .addr  (imem_addr),
        .rdata (imem_rdata)
    );

    dmem #(.DEPTH_WORDS(2048)) u_dmem (
        .clk     (clk),
        .addr    (dmem_addr),
        .we      (dmem_we),
        .byte_en (dmem_byte_en),
        .wdata   (dmem_wdata),
        .rdata   (dmem_rdata)
    );
endmodule
