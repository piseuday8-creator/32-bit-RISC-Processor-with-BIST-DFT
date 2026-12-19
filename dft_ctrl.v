// -----------------------------------------------------------------------------
// dft_ctrl.v
// Test-mode control for the RISC-V core.
//
// In test_mode:
//   * the internal (functional) reset is overridden by the external reset pin,
//     so the ATPG tool has direct control of reset (fixes DRC violation D1/D2
//     "uncontrollable asynchronous reset").
//   * the clock is taken directly from the test clock pin (no gating/dividers),
//     fixing "uncontrollable clock" DRC violations (C1/C2).
//
// In functional mode the signals pass through unchanged.
// -----------------------------------------------------------------------------
`timescale 1ns/1ps

module dft_ctrl (
    input  wire test_mode,
    // clocks
    input  wire func_clk,     // functional / gated / divided clock
    input  wire test_clk,     // clock pin driven by tester
    output wire core_clk,
    // resets
    input  wire func_rst_n,   // internally generated reset (e.g. from POR/WDT)
    input  wire test_rst_n,   // reset pin driven by tester
    output wire core_rst_n
);

    // Simple muxes; in synthesis these map to standard-cell MUX2.
    assign core_clk   = test_mode ? test_clk   : func_clk;
    assign core_rst_n = test_mode ? test_rst_n : func_rst_n;

endmodule
