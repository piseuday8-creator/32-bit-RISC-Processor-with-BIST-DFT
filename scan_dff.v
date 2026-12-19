// -----------------------------------------------------------------------------
// scan_dff.v
// Mux-D scan flip-flop (the standard cell used by scan insertion).
//
//   scan_en = 0 : functional mode, Q <= D
//   scan_en = 1 : shift mode,      Q <= SI   (data moves along the scan chain)
//
// Asynchronous active-low reset. During test, reset is held inactive
// (controlled from a top-level pin) so ATPG can control every flop.
// -----------------------------------------------------------------------------
`timescale 1ns/1ps

module scan_dff (
    input  wire clk,
    input  wire rst_n,
    input  wire scan_en,   // 1 = shift, 0 = capture / functional
    input  wire d,         // functional data
    input  wire si,        // scan in (from previous flop in chain)
    output reg  q          // also acts as scan out to next flop
);

    wire mux_d = scan_en ? si : d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            q <= 1'b0;
        else
            q <= mux_d;
    end

endmodule
