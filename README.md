# Design-for-Testability (DFT) for a 32-bit RISC-V Processor

Scan-based DFT flow for a 32-bit RISC-V core: mux-D scan flip-flops, scan-chain
stitching, test-mode control, scan-chain verification, Synopsys DFT Compiler
scan insertion, and TetraMAX ATPG for stuck-at fault coverage.

**Author:** Uday Dinkar Pise — M.Tech Microelectronics & VLSI Design, MIT ADT University, Pune

## Repository structure

```
riscv-dft/
├── rtl/
│   ├── scan_dff.v              # Mux-D scan flip-flop
│   ├── scan_reg.v              # N-bit scannable register (one chain segment)
│   ├── dft_ctrl.v              # test_mode clock/reset control (DRC fixes)
│   └── riscv_pc_scan_demo.v    # PC + IF/ID register stitched into a 64-flop chain
├── tb/
│   └── tb_scan_chain.v         # flush, load/unload and capture tests
├── constraints/
│   └── riscv_top.sdc           # timing constraints
├── scripts/
│   ├── dc_dft.tcl              # Design Compiler + DFT Compiler scan insertion
│   └── tmax_atpg.tcl           # TetraMAX ATPG, fault coverage, STIL patterns
└── Makefile
```

## DFT architecture

```
            scan_en ─────────────┬──────────────┬─────────────── ...
                                 │              │
 scan_in ──► [SDFF] ─► [SDFF] ─► ... ─► [SDFF] ─► ... ──────────► scan_out
               PC[0]    PC[1]          IR[0]          IR[31]
```

* **Scan style:** multiplexed flip-flop (mux-D). `scan_en = 1` shifts, `scan_en = 0` captures.
* **Test mode:** `dft_ctrl` gives the tester direct control of clock and reset in
  `test_mode`, so every flop is controllable and observable.
* **Chains:** 4 balanced scan chains on the full core (`NUM_CHAINS` in `dc_dft.tcl`).
* **Fault model:** single stuck-at (SA0 / SA1).

## Scan tests in the testbench

| Test | What it checks |
|------|----------------|
| Chain integrity (flush) | A `0011…` pattern passes through all 64 flops unchanged |
| Load / unload | Values shifted in appear on PC / IR and shift back out correctly |
| Capture | After one functional clock, PC captures `PC + 4` and IR captures the fetched instruction |

Simulation output:

```
[1] Chain integrity (flush) test, chain length = 64
  PASS flush 0011 pattern : cccccccccccccccc
[2] Load / unload test
  PASS PC  after load : 0000000000001000
  PASS IR  after load : 00000000deadbeef
  PASS unloaded chain : deadbeef00001000
[3] Capture test (PC + 4, IR <= imem_rdata)
  PASS captured PC : 0000000000002004
  PASS captured IR : 0000000000a00093

ALL SCAN TESTS PASSED
```

## How to run

```bash
make sim        # Icarus Verilog
make sim_vcs    # Synopsys VCS
make dft        # scan insertion  (set library paths in scripts/dc_dft.tcl first)
make atpg       # ATPG + coverage (set LIB_VERILOG in scripts/tmax_atpg.tcl first)
```

## Flow

1. RTL of the RISC-V core
2. Synthesis with `compile_ultra -scan` (flops mapped to scan flops)
3. DFT signal definition: scan clock, reset, scan enable, scan in/out, test mode
4. `dft_drc` → `insert_dft` → post-DFT DRC with coverage estimate
5. Scan netlist + STIL protocol (`.spf`) exported
6. TetraMAX: build model, DRC, stuck-at ATPG, coverage report, STIL/Verilog patterns

## Tools

Synopsys VCS, Design Compiler (DFT Compiler), TetraMAX ATPG · Icarus Verilog / GTKWave

## Results

| Metric | Value |
|--------|-------|
| Scan flops | _fill from reports/scan_chains.rpt_ |
| Scan chains | 4 |
| Fault coverage | _fill from reports/atpg_summary.rpt_ |
| Test coverage | _fill from reports/atpg_summary.rpt_ |
| Pattern count | _fill from reports/atpg_summary.rpt_ |
| Area overhead | _compare reports/area.rpt with / without scan_ |
