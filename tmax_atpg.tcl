# -----------------------------------------------------------------------------
# tmax_atpg.tcl
# Synopsys TetraMAX / TestMAX ATPG: stuck-at pattern generation and fault
# coverage for the scan-inserted RISC-V netlist from dc_dft.tcl.
#
# Run from the scripts/ folder:
#     tmax -shell tmax_atpg.tcl | tee ../reports/tmax.log
# -----------------------------------------------------------------------------

# ============================== USER SETTINGS ===============================
set DESIGN      riscv_top
set OUT_DIR     ../outputs
set RPT_DIR     ../reports
# Verilog simulation models of the standard cells (same library as synthesis)
set LIB_VERILOG "/path/to/saed32nm/lib/stdcell_rvt/verilog/saed32nm.v"
# ============================================================================

# ---------------------------------------------------------------- build
read_netlist $LIB_VERILOG -library
read_netlist $OUT_DIR/${DESIGN}_scan.v
run_build_model $DESIGN

# ---------------------------------------------------------------- DRC
# Uses the test protocol (scan chains, clocks, constraints) from DFT Compiler
run_drc $OUT_DIR/${DESIGN}_scan.spf
report_rules -fail                       > $RPT_DIR/tmax_drc.rpt
report_scan_chains                       > $RPT_DIR/tmax_chains.rpt

# ---------------------------------------------------------------- stuck-at ATPG
set_faults -model stuck
add_faults -all

set_atpg -abort_limit 100 -merge high -fill random
run_atpg -auto_compression

# ---------------------------------------------------------------- results
report_summaries                         > $RPT_DIR/atpg_summary.rpt
report_faults -level {5 100}             > $RPT_DIR/fault_levels.rpt
write_faults $RPT_DIR/undetected_faults.rpt -class {UD AU ND} -replace

# ---------------------------------------------------------------- patterns
write_patterns $OUT_DIR/${DESIGN}_stuck_at.stil -format stil   -replace
write_patterns $OUT_DIR/${DESIGN}_stuck_at.v    -format verilog_single_file \
               -serial -replace

echo "ATPG done. See $RPT_DIR/atpg_summary.rpt for fault/test coverage."
exit
