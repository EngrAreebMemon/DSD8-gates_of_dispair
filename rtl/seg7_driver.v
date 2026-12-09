// seg7_driver.v -- 4-digit multiplexed seven-segment driver (fix R2)
// Owner: member B (Hamadullah)
//
// The I/O bus keeps two registers written by OUT:
//   0x10 SEG_VALUE  : the byte to display (shown as two hex digits)
//   0x11 SEG_ENABLE : bit i turns digit i on (digit 0 = rightmost)
// Before this fix the top level wired SEG_VALUE's raw bits straight to the
// segments, so OUT 0x10 <- 0x05 lit a meaningless pattern. This module turns
// the byte into hex digits: digit 0 = value[3:0], digit 1 = value[7:4];
// digits 2 and 3 have no data and stay dark.
//
// Board convention (Basys-3 style): segments and anodes are active low,
// seg = {g,f,e,d,c,b,a}. One digit is lit at a time; a free-running counter
// picks the digit, so each is refreshed every 2^REFRESH_BITS cycles
// (2^17 at 100 MHz ~ 1.3 ms per digit, no visible flicker).

module seg7_driver #(
    parameter REFRESH_BITS = 17
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] value,
    input  wire [3:0] enable,
    output reg  [6:0] seg,
    output reg  [3:0] an
);

    reg [REFRESH_BITS-1:0] refresh;
    always @(posedge clk) begin
        if (!rst_n) refresh <= {REFRESH_BITS{1'b0}};
        else        refresh <= refresh + 1'b1;
    end

    wire [1:0] digit = refresh[REFRESH_BITS-1:REFRESH_BITS-2];

    reg [3:0] nibble;
    reg       has_data;
    always @(*) begin
        case (digit)
            2'd0:    begin nibble = value[3:0]; has_data = 1'b1; end
            2'd1:    begin nibble = value[7:4]; has_data = 1'b1; end
            default: begin nibble = 4'h0;       has_data = 1'b0; end
        endcase
    end

    // hex digit -> segments {g,f,e,d,c,b,a}, active high (inverted below)
    reg [6:0] pattern;
    always @(*) begin
        case (nibble)
            4'h0: pattern = 7'h3F;  4'h1: pattern = 7'h06;
            4'h2: pattern = 7'h5B;  4'h3: pattern = 7'h4F;
            4'h4: pattern = 7'h66;  4'h5: pattern = 7'h6D;
            4'h6: pattern = 7'h7D;  4'h7: pattern = 7'h07;
            4'h8: pattern = 7'h7F;  4'h9: pattern = 7'h6F;
            4'hA: pattern = 7'h77;  4'hB: pattern = 7'h7C;
            4'hC: pattern = 7'h39;  4'hD: pattern = 7'h5E;
            4'hE: pattern = 7'h79;  default: pattern = 7'h71;   // F
        endcase
    end

    wire lit = has_data & enable[digit];

    always @(*) begin
        an  = 4'b1111;
        seg = 7'h7F;                         // all segments off
        if (lit) begin
            an[digit] = 1'b0;
            seg = ~pattern;
        end
    end

endmodule
