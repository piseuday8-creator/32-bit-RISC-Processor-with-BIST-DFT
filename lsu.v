`timescale 1ns/1ps
// =============================================================================
// Module      : lsu
// Description : Load/store unit (MEM stage). Purely combinational.
//   Stores : builds byte enables and places the data on the right byte lanes
//            for SB / SH / SW.
//   Loads  : picks the byte or half-word out of the 32-bit memory word and
//            sign- or zero-extends it for LB / LH / LW / LBU / LHU.
//   Addresses are assumed naturally aligned (misaligned access is not
//   supported and is not trapped).
// =============================================================================
module lsu (
    input  wire [2:0]  funct3,
    input  wire [1:0]  addr_lo,      // address bits [1:0]
    input  wire        mem_write,
    input  wire [31:0] store_data,   // rs2
    output reg  [3:0]  byte_en,
    output reg  [31:0] wdata,
    input  wire [31:0] rdata,        // word read from data memory
    output reg  [31:0] load_data
);
    // ---------------- stores ----------------
    always @(*) begin
        byte_en = 4'b0000;
        wdata   = store_data;
        if (mem_write) begin
            case (funct3[1:0])
                2'b00: begin                                 // SB
                    byte_en = 4'b0001 << addr_lo;
                    wdata   = {4{store_data[7:0]}};
                end
                2'b01: begin                                 // SH
                    byte_en = addr_lo[1] ? 4'b1100 : 4'b0011;
                    wdata   = {2{store_data[15:0]}};
                end
                default: begin                               // SW
                    byte_en = 4'b1111;
                    wdata   = store_data;
                end
            endcase
        end
    end

    // ---------------- loads ----------------
    reg [7:0]  ld_byte;
    reg [15:0] ld_half;
    always @(*) begin
        case (addr_lo)
            2'd0:    ld_byte = rdata[7:0];
            2'd1:    ld_byte = rdata[15:8];
            2'd2:    ld_byte = rdata[23:16];
            default: ld_byte = rdata[31:24];
        endcase
        ld_half = addr_lo[1] ? rdata[31:16] : rdata[15:0];

        case (funct3)
            3'b000:  load_data = {{24{ld_byte[7]}},  ld_byte};   // LB
            3'b001:  load_data = {{16{ld_half[15]}}, ld_half};   // LH
            3'b100:  load_data = {24'b0, ld_byte};               // LBU
            3'b101:  load_data = {16'b0, ld_half};               // LHU
            default: load_data = rdata;                          // LW
        endcase
    end
endmodule
