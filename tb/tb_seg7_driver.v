`timescale 1ns/1ps
// tb_seg7_driver.v -- unit test for seg7_driver (fix R2)
// For all 256 values: scan the multiplexed display, decode the lit segments
// of digits 0 and 1 back to a hex digit with an independent table, and
// compare with the value. Also: disabled digits stay dark, digits 2/3 are
// never lit, at most one anode is active at a time.
module tb_seg7_driver;
    reg clk = 0, rst_n = 0;
    reg [7:0] value; reg [3:0] enable;
    wire [6:0] seg; wire [3:0] an;
    integer v, k, errors, lit;
    reg [4:0] d0, d1;
    always #5 clk = ~clk;

    seg7_driver #(.REFRESH_BITS(3)) dut (.clk(clk), .rst_n(rst_n), .value(value),
                                         .enable(enable), .seg(seg), .an(an));

    // segments {g,f,e,d,c,b,a} (active low) -> hex digit, 16 = not a digit
    function [4:0] decode; input [6:0] s; begin
        case (s)
            7'b1000000: decode = 0;  7'b1111001: decode = 1;  7'b0100100: decode = 2;
            7'b0110000: decode = 3;  7'b0011001: decode = 4;  7'b0010010: decode = 5;
            7'b0000010: decode = 6;  7'b1111000: decode = 7;  7'b0000000: decode = 8;
            7'b0010000: decode = 9;  7'b0001000: decode = 10; 7'b0000011: decode = 11;
            7'b1000110: decode = 12; 7'b0100001: decode = 13; 7'b0000110: decode = 14;
            7'b0001110: decode = 15; default: decode = 16;
        endcase end endfunction

    initial begin
        errors = 0; value = 0; enable = 4'b0011;
        repeat (2) @(posedge clk); rst_n = 1;
        for (v = 0; v < 256; v = v + 1) begin
            value = v; d0 = 31; d1 = 31;
            for (k = 0; k < 40; k = k + 1) begin
                @(negedge clk);
                lit = (an[0] == 0) + (an[1] == 0) + (an[2] == 0) + (an[3] == 0);
                if (lit > 1) begin errors = errors + 1; $display("two digits lit"); end
                if (an[3:2] != 2'b11) begin errors = errors + 1; $display("digit 2/3 lit"); end
                if (an == 4'b1110) d0 = decode(seg);
                if (an == 4'b1101) d1 = decode(seg);
            end
            if (d0 !== {1'b0, value[3:0]} || d1 !== {1'b0, value[7:4]}) begin
                errors = errors + 1;
                if (errors < 5) $display("value %h shown as %0d %0d", value, d1, d0);
            end
        end
        enable = 4'b0000;
        for (k = 0; k < 40; k = k + 1) begin
            @(negedge clk);
            if (an !== 4'b1111) begin errors = errors + 1; $display("disabled digit lit"); end
        end
        enable = 4'b0010; d0 = 31;
        for (k = 0; k < 40; k = k + 1) begin
            @(negedge clk);
            if (an == 4'b1110) d0 = 0;
        end
        if (d0 !== 31) begin errors = errors + 1; $display("digit 0 lit while disabled"); end
        if (errors == 0) $display("TESTBENCH: PASS");
        else             $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
