// -----------------------------------------------------------------------------
// scan_reg.v
// N-bit register built from scan_dff cells, stitched into one scan chain.
// Chain order: si -> bit[0] -> bit[1] -> ... -> bit[N-1] -> so
//
// Use this to make any pipeline register of the RISC-V core scannable
// (e.g. IF/ID, ID/EX, EX/MEM, MEM/WB registers, PC register).
// -----------------------------------------------------------------------------
`timescale 1ns/1ps

module scan_reg #(
    parameter WIDTH = 32
) (
    input  wire             clk,
    input  wire             rst_n,
    input  wire             scan_en,
    input  wire [WIDTH-1:0] d,
    input  wire             si,
    output wire [WIDTH-1:0] q,
    output wire             so
);

    wire [WIDTH:0] chain;
    assign chain[0] = si;

    genvar i;
    generate
        for (i = 0; i < WIDTH; i = i + 1) begin : g_bit
            scan_dff u_ff (
                .clk     (clk),
                .rst_n   (rst_n),
                .scan_en (scan_en),
                .d       (d[i]),
                .si      (chain[i]),
                .q       (q[i])
            );
            assign chain[i+1] = q[i];
        end
    endgenerate

    assign so = chain[WIDTH];

endmodule
