# -----------------------------------------------------------------------------
# dc_dft.tcl
# Synopsys Design Compiler + DFT Compiler: synthesis with scan insertion
# for the 32-bit RISC-V core.
#
# Run from the scripts/ folder:
#     dc_shell -f dc_dft.tcl | tee ../reports/dc_dft.log
#
# Edit the variables in the "USER SETTINGS" block for your library / design.
# -----------------------------------------------------------------------------

# ============================== USER SETTINGS ===============================
set DESIGN        riscv_top                ;# top module of your RISC-V core
set RTL_DIR       ../rtl
set OUT_DIR       ../outputs
set RPT_DIR       ../reports

# Standard-cell library (change to the library installed in your lab, e.g.
# SAED 32/28nm educational library from Synopsys)
set LIB_PATH      "/path/to/saed32nm/lib/stdcell_rvt/db_nldm"
set TARGET_LIB    "saed32rvt_tt1p05v25c.db"

set CLK_PORT      clk
set RST_PORT      rst_n                    ;# active-low reset
set CLK_PERIOD    10.0                     ;# ns  (100 MHz)
set NUM_CHAINS    4                        ;# number of scan chains
# ============================================================================

file mkdir $OUT_DIR
file mkdir $RPT_DIR

# ---------------------------------------------------------------- libraries
set_app_var search_path    ". $LIB_PATH $search_path"
set_app_var target_library $TARGET_LIB
set_app_var link_library   "* $TARGET_LIB"

# ---------------------------------------------------------------- read RTL
analyze -format verilog [glob $RTL_DIR/*.v]
elaborate $DESIGN
current_design $DESIGN
link
check_design > $RPT_DIR/check_design.rpt

# ---------------------------------------------------------------- constraints
source ../constraints/riscv_top.sdc

# ---------------------------------------------------------------- scan style
# Mux-D scan flops; every flop is replaced by its scan equivalent at compile.
set_scan_configuration -style multiplexed_flip_flop

# ---------------------------------------------------------------- compile
# -scan : map flops directly to scan flops (test-ready compile)
compile_ultra -scan -no_autoungroup

# ---------------------------------------------------------------- DFT ports
# Create the test ports if the RTL does not already have them.
foreach p {scan_en test_mode} {
    if {[sizeof_collection [get_ports -quiet $p]] == 0} {
        create_port -direction in $p
    }
}
for {set i 0} {$i < $NUM_CHAINS} {incr i} {
    if {[sizeof_collection [get_ports -quiet scan_in_$i]] == 0} {
        create_port -direction in  scan_in_$i
    }
    if {[sizeof_collection [get_ports -quiet scan_out_$i]] == 0} {
        create_port -direction out scan_out_$i
    }
}

# ---------------------------------------------------------------- DFT signals
set_dft_signal -view existing_dft -type ScanClock -port $CLK_PORT \
               -timing [list [expr $CLK_PERIOD*0.45] [expr $CLK_PERIOD*0.55]]
set_dft_signal -view existing_dft -type Reset     -port $RST_PORT -active_state 0
set_dft_signal -view existing_dft -type Constant  -port test_mode -active_state 1
set_dft_signal -view spec         -type ScanEnable -port scan_en  -active_state 1

for {set i 0} {$i < $NUM_CHAINS} {incr i} {
    set_dft_signal -view spec -type ScanDataIn  -port scan_in_$i
    set_dft_signal -view spec -type ScanDataOut -port scan_out_$i
    set_scan_path chain_$i -view spec \
        -scan_data_in scan_in_$i -scan_data_out scan_out_$i
}

set_scan_configuration -chain_count $NUM_CHAINS
set_scan_configuration -clock_mixing no_mix

# Fix uncontrollable clocks/resets automatically (AutoFix)
set_dft_configuration -fix_clock enable -fix_reset enable -fix_set enable
set_autofix_configuration -type clock -test_data test_mode
set_autofix_configuration -type reset -test_data test_mode
set_autofix_configuration -type set   -test_data test_mode

# ---------------------------------------------------------------- pre-DFT DRC
create_test_protocol
dft_drc -verbose                         > $RPT_DIR/dft_drc_pre.rpt

# ---------------------------------------------------------------- insert scan
preview_dft                              > $RPT_DIR/preview_dft.rpt
insert_dft

# Incremental optimisation after stitching the chains
compile_ultra -scan -incremental

# ---------------------------------------------------------------- post-DFT DRC
dft_drc -verbose -coverage_estimate      > $RPT_DIR/dft_drc_post.rpt

# ---------------------------------------------------------------- reports
report_scan_path -view existing_dft -chain all > $RPT_DIR/scan_chains.rpt
report_scan_path -view existing_dft -cell  all > $RPT_DIR/scan_cells.rpt
report_dft_signal -view existing_dft           > $RPT_DIR/dft_signals.rpt
report_area                                    > $RPT_DIR/area.rpt
report_timing -max_paths 10                    > $RPT_DIR/timing.rpt
report_power                                   > $RPT_DIR/power.rpt

# ---------------------------------------------------------------- outputs
change_names -rules verilog -hierarchy
write -format verilog -hierarchy -output $OUT_DIR/${DESIGN}_scan.v
write -format ddc     -hierarchy -output $OUT_DIR/${DESIGN}_scan.ddc
write_test_protocol               -output $OUT_DIR/${DESIGN}_scan.spf
write_scan_def                    -output $OUT_DIR/${DESIGN}_scan.def
write_sdc                                 $OUT_DIR/${DESIGN}_scan.sdc

echo "DFT insertion done: netlist + SPF written to $OUT_DIR"
exit
