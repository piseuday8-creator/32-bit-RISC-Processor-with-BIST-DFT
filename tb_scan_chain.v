// -----------------------------------------------------------------------------
// tb_scan_chain.v
// Testbench for riscv_pc_scan_demo. Runs the three standard scan tests:
//
//   1. Chain integrity (flush) test : shift a known pattern through the whole
//      chain and check it comes out unchanged after CHAIN_LEN clocks.
//   2. Load / unload test           : shift a value into PC/IR, check the
//      registers hold it, then shift it back out.
//   3. Capture test                 : load PC by scan, pulse one functional
//      clock (scan_en = 0), unload, and check PC captured PC + 4.
//
// Run with Icarus:   iverilog -o sim tb/tb_scan_chain.v rtl/*.v && vvp sim
// Run with VCS:      vcs -full64 tb/tb_scan_chain.v rtl/*.v && ./simv
// -----------------------------------------------------------------------------
`timescale 1ns/1ps

module tb_scan_chain;

    localparam CHAIN_LEN = 64;   // 32 (PC) + 32 (IR)
    localparam CLK_PER   = 10;

    reg         clk = 0;
    reg         rst_n;
    reg         branch_taken;
    reg  [31:0] branch_target;
    reg  [31:0] imem_rdata;
    reg         scan_en;
    reg         scan_in;
    wire        scan_out;
    wire [31:0] pc, instr;

    integer errors = 0;
    integer i;

    riscv_pc_scan_demo dut (
        .clk(clk), .rst_n(rst_n),
        .branch_taken(branch_taken), .branch_target(branch_target),
        .imem_rdata(imem_rdata),
        .pc(pc), .instr(instr),
        .scan_en(scan_en), .scan_in(scan_in), .scan_out(scan_out)
    );

    always #(CLK_PER/2) clk = ~clk;

    // ---------------------------------------------------------------- helpers
    // Shift a 64-bit vector in (bit 0 first). The bit shifted in first ends
    // up in the LAST flop of the chain (IR[31]); so to load {IR,PC} we shift
    // the vector MSB first.
    task shift_in(input [CHAIN_LEN-1:0] vec);
        begin
            scan_en = 1;
            for (i = CHAIN_LEN-1; i >= 0; i = i - 1) begin
                scan_in = vec[i];
                @(posedge clk); #1;
            end
        end
    endtask

    // Shift the chain out, collecting bits; returns {IR,PC} as loaded.
    task shift_out(output [CHAIN_LEN-1:0] vec);
        begin
            scan_en = 1;
            scan_in = 0;
            for (i = CHAIN_LEN-1; i >= 0; i = i - 1) begin
                vec[i] = scan_out;
                @(posedge clk); #1;
            end
        end
    endtask

    task check(input [255:0] name, input [63:0] got, input [63:0] exp);
        begin
            if (got !== exp) begin
                $display("  FAIL %0s : got %h, expected %h", name, got, exp);
                errors = errors + 1;
            end else
                $display("  PASS %0s : %h", name, got);
        end
    endtask

    // ------------------------------------------------------------------ test
    reg [CHAIN_LEN-1:0] pattern, result;
    reg [63:0]          flush_bits;

    initial begin
        $dumpfile("scan_chain.vcd");
        $dumpvars(0, tb_scan_chain);

        rst_n = 0; scan_en = 0; scan_in = 0;
        branch_taken = 0; branch_target = 0; imem_rdata = 32'h0000_0013; // NOP
        repeat (2) @(posedge clk);
        #1 rst_n = 1;

        // ---- 1. chain integrity (flush) test --------------------------------
        $display("[1] Chain integrity (flush) test, chain length = %0d", CHAIN_LEN);
        scan_en = 1;
        // fill chain with 0011 pattern, then keep shifting and watch scan_out
        for (i = 0; i < 2*CHAIN_LEN; i = i + 1) begin
            scan_in = (i % 4) >= 2;
            if (i >= CHAIN_LEN)
                flush_bits[i-CHAIN_LEN] = scan_out;
            @(posedge clk); #1;
        end
        // bit k coming out should equal bit k that went in
        check("flush 0011 pattern", flush_bits, 64'hCCCC_CCCC_CCCC_CCCC);

        // ---- 2. load / unload test -----------------------------------------
        $display("[2] Load / unload test");
        pattern = {32'hDEAD_BEEF, 32'h0000_1000};   // {IR, PC}
        shift_in(pattern);
        check("PC  after load", {32'h0, pc},    {32'h0, 32'h0000_1000});
        check("IR  after load", {32'h0, instr}, {32'h0, 32'hDEAD_BEEF});
        shift_out(result);
        check("unloaded chain", result, pattern);

        // ---- 3. capture test -----------------------------------------------
        $display("[3] Capture test (PC + 4, IR <= imem_rdata)");
        shift_in({32'h0, 32'h0000_2000});          // PC = 0x2000
        imem_rdata = 32'h00A0_0093;                // addi x1, x0, 10
        scan_en = 0;                               // capture cycle
        @(posedge clk); #1;
        shift_out(result);
        check("captured PC", {32'h0, result[31:0]},  {32'h0, 32'h0000_2004});
        check("captured IR", {32'h0, result[63:32]}, {32'h0, 32'h00A0_0093});

        // ---------------------------------------------------------------------
        if (errors == 0) $display("\nALL SCAN TESTS PASSED");
        else             $display("\n%0d SCAN TEST(S) FAILED", errors);
        $finish;
    end

endmodule
