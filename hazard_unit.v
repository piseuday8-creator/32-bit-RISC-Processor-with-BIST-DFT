`timescale 1ns/1ps
// =============================================================================
// Module      : hazard_unit
// Description : Pipeline control.
//   Load-use : a load in EX whose rd is a source of the instruction in ID.
//              -> hold PC and IF/ID one cycle, insert a bubble into ID/EX.
//   Redirect : taken branch, JAL or JALR resolved in EX.
//              -> load the new PC, flush IF/ID and ID/EX (2-cycle penalty).
//   The check is conservative: it does not look at whether the ID
//   instruction really uses rs1/rs2, so a few extra stalls can happen
//   (e.g. LUI after a load). That costs cycles, never correctness.
// =============================================================================
module hazard_unit (
    input  wire       id_ex_mem_read,
    input  wire [4:0] id_ex_rd,
    input  wire [4:0] if_id_rs1,
    input  wire [4:0] if_id_rs2,
    input  wire       ex_redirect,
    output wire       stall,       // hold PC and IF/ID
    output wire       flush_if_id, // turn IF/ID into a NOP
    output wire       bubble_id_ex // turn ID/EX into a NOP
);
    wire load_use = id_ex_mem_read && (id_ex_rd != 5'd0) &&
                    ((id_ex_rd == if_id_rs1) || (id_ex_rd == if_id_rs2));

    assign stall        = load_use && !ex_redirect;
    assign flush_if_id  = ex_redirect;
    assign bubble_id_ex = ex_redirect || load_use;
endmodule
