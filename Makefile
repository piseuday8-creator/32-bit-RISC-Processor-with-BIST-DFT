# Makefile for the RISC-V DFT flow
#   make sim      - run scan-chain testbench (Icarus Verilog)
#   make sim_vcs  - run scan-chain testbench (Synopsys VCS)
#   make dft      - synthesis + scan insertion (Design Compiler)
#   make atpg     - ATPG + fault coverage (TetraMAX)
#   make clean

RTL = $(wildcard rtl/*.v)
TB  = tb/tb_scan_chain.v

sim:
	iverilog -g2005 -o sim.out $(TB) $(RTL)
	vvp sim.out

sim_vcs:
	vcs -full64 -sverilog -debug_access+all $(TB) $(RTL) -o simv
	./simv

dft:
	mkdir -p reports outputs
	cd scripts && dc_shell -f dc_dft.tcl | tee ../reports/dc_dft.log

atpg:
	cd scripts && tmax -shell tmax_atpg.tcl | tee ../reports/tmax.log

clean:
	rm -rf sim.out simv simv.daidir csrc ucli.key *.vcd *.vpd \
	       scripts/*.svf scripts/command.log scripts/default.svf

.PHONY: sim sim_vcs dft atpg clean
