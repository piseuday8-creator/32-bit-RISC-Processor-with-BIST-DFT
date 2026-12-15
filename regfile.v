`timescale 1ns/1ps
// =============================================================================
// Module      : regfile
// Description : 32 x 32-bit register file, 2 async read ports, 1 sync write.
//               - x0 is hardwired to zero.
//               - Write-first bypass: if WB writes the register ID is reading
//                 in the same cycle, the new value is returned (removes one
//                 hazard case from the forwarding unit).
//               - Synchronous reset, so scan DRC has no async-reset issues.
//               - Later this array gets March C- MBIST.
// =============================================================================
module regfile (
    input  wire        clk,
    input  wire        rst,        // synchronous, active high
    // read ports
    input  wire [4:0]  rs1_addr,
    input  wire [4:0]  rs2_addr,
    output wire [31:0] rs1_data,
    output wire [31:0] rs2_data,
    // write port
    input  wire        we,
    input  wire [4:0]  rd_addr,
    input  wire [31:0] rd_data
);
    reg [31:0] regs [1:31];        // x0 not stored
    integer i;

    always @(posedge clk) begin
        if (rst) begin
            for (i = 1; i < 32; i = i + 1)
                regs[i] <= 32'b0;
        end else if (we && (rd_addr != 5'd0)) begin
            regs[rd_addr] <= rd_data;
        end
    end

    wire bypass1 = we && (rd_addr != 5'd0) && (rd_addr == rs1_addr);
    wire bypass2 = we && (rd_addr != 5'd0) && (rd_addr == rs2_addr);

    assign rs1_data = (rs1_addr == 5'd0) ? 32'b0 :
                      bypass1            ? rd_data : regs[rs1_addr];
    assign rs2_data = (rs2_addr == 5'd0) ? 32'b0 :
                      bypass2            ? rd_data : regs[rs2_addr];

endmodule
