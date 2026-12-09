`timescale 1ns/1ps
// tb_input_demo.v -- video demo: the testbench plays the role of a person
// flipping switches and pressing buttons on the board. The program
// (sim/input_demo.asm) reads them with IN and shows the sum on the LEDs and
// the seven-segment display. Run:  make input_demo   (VCD for GTKWave)
module tb_input_demo;
    reg clk = 0, rst_n = 0;
    reg [7:0] switches = 8'h00;
    reg [4:0] buttons  = 5'h00;
    wire [7:0] leds; wire [6:0] seg; wire [3:0] an; wire halted;
    integer step;
    always #5 clk = ~clk;

    dsd8_top dut (.clk(clk), .rst_n(rst_n), .switches(switches), .buttons(buttons),
                  .leds(leds), .seg(seg), .an(an), .halted(halted));
    defparam dut.sys.IMAGE = "build/input_demo/input_demo.hex";
    defparam dut.sys.REFRESH_BITS = 4;

    function [7:0] hexchar; input [6:0] s; begin   // active-low pattern -> ASCII
        case (~s)
            7'h3F: hexchar = "0"; 7'h06: hexchar = "1"; 7'h5B: hexchar = "2"; 7'h4F: hexchar = "3";
            7'h66: hexchar = "4"; 7'h6D: hexchar = "5"; 7'h7D: hexchar = "6"; 7'h07: hexchar = "7";
            7'h7F: hexchar = "8"; 7'h6F: hexchar = "9"; 7'h77: hexchar = "A"; 7'h7C: hexchar = "b";
            7'h39: hexchar = "C"; 7'h5E: hexchar = "d"; 7'h79: hexchar = "E"; 7'h71: hexchar = "F";
            default: hexchar = "?";
        endcase end endfunction

    reg [7:0] d0, d1;
    task show; begin
        repeat (60) @(posedge clk);                 // let the loop run a few times
        d0 = "?"; d1 = "?";
        repeat (16) begin @(negedge clk);
            if (an == 4'b1110) d0 = hexchar(seg);
            if (an == 4'b1101) d1 = hexchar(seg);
        end
        $display("  switches=0x%02h  buttons=0x%02h  ->  LEDs=0x%02h (%b)  7-seg=\"%c%c\"",
                 switches, buttons, leds, leds, d1, d0);
    end endtask

    initial begin
        $dumpfile("build/input_demo/input_demo.vcd");
        $dumpvars(0, tb_input_demo);
        repeat (3) @(posedge clk); rst_n = 1;
        $display("DSD-8 input demo: IN R1,0x00 (switches) + IN R2,0x01 (buttons) -> LEDs and 7-seg");
        show;
        switches = 8'h05; show;
        switches = 8'h12; show;
        buttons  = 5'h01; show;          // press btnC
        switches = 8'hA5; buttons = 5'h00; show;
        switches = 8'hFF; buttons = 5'h01; show;   // 0xFF + 1 wraps to 0x00
        $finish;
    end
endmodule
