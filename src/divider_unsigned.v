`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/15/2025 08:45:50 AM
// Design Name: 
// Module Name: divider_unsigned
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////
module divu_1iter (
    input  wire [31:0] i_dividend,
    input  wire [31:0] i_divisor,
    input  wire [31:0] i_remainder,
    input  wire [31:0] i_quotient,
    output wire [31:0] o_dividend,
    output wire [31:0] o_remainder,
    output wire [31:0] o_quotient       
);
    wire [31:0] remainder_next;
    assign remainder_next = (i_remainder << 1) | ((i_dividend >> 31) & 1);
    wire [31:0] diff;
    wire condition;
    assign diff = remainder_next - i_divisor;
    assign condition = (remainder_next >= i_divisor); 
    assign o_remainder = condition ? diff : remainder_next;
    assign o_quotient  = (i_quotient << 1) | {31'b0, condition};
    assign o_dividend = i_dividend << 1;
endmodule

module divider_unsigned( 
    input  wire [31:0] i_dividend,
    input  wire [31:0] i_divisor,
    output wire [31:0] o_remainder,
    output wire [31:0] o_quotient
);
    wire [31:0] dividend_chain  [0:32];
    wire [31:0] remainder_chain [0:32];
    wire [31:0] quotient_chain  [0:32];

    assign dividend_chain[0]  = i_dividend;
    assign remainder_chain[0] = 32'd0; 
    assign quotient_chain[0]  = 32'd0; 

    genvar i;
    generate
        for (i = 0; i < 32; i = i + 1) begin : stages
            divu_1iter inst (
                .i_dividend (dividend_chain[i]),
                .i_divisor  (i_divisor),        // Divisor giữ nguyên qua các tầng
                .i_remainder(remainder_chain[i]),
                .i_quotient (quotient_chain[i]),
                
                .o_dividend (dividend_chain[i+1]),
                .o_remainder(remainder_chain[i+1]),
                .o_quotient (quotient_chain[i+1])
            );
        end
    endgenerate

    assign o_remainder = remainder_chain[32];
    assign o_quotient  = quotient_chain[32];
endmodule
