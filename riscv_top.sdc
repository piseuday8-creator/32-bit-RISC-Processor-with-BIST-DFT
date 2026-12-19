# -----------------------------------------------------------------------------
# riscv_top.sdc  -  timing constraints for the RISC-V core (functional + scan)
# -----------------------------------------------------------------------------
set CLK_PERIOD 10.0

create_clock -name clk -period $CLK_PERIOD [get_ports clk]
set_clock_uncertainty 0.2  [get_clocks clk]
set_clock_transition  0.1  [get_clocks clk]

set_input_delay  [expr $CLK_PERIOD*0.3] -clock clk \
    [remove_from_collection [all_inputs] [get_ports {clk rst_n}]]
set_output_delay [expr $CLK_PERIOD*0.3] -clock clk [all_outputs]

# Reset and test-control pins are static during capture
set_false_path -from [get_ports rst_n]
set_case_analysis 0 [get_ports -quiet test_mode]

set_load 0.05 [all_outputs]
