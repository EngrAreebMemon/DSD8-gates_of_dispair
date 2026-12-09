`timescale 1ns/1ps
// tb_dsd8_top.v -- both board tops run a full program (fixes R2, R3)
// tb/top_test.asm: 7-seg shows 5A, SLOW_ECHO round trip, then
//  * dsd8_top_uart (switch 0 = 1, tx looped to rx): sends 'A' on the UART,
//    receives it back and puts it on the LEDs  -> LEDs = 0x41
//  * dsd8_top (switch 0 = 0, no UART):           -> LEDs = 0x3C
// Both must halt, and the multiplexed display must decode to "5A".
module tb_dsd8_top;
    reg clk = 0, rst_n = 0;
    wire [7:0] leds_u, leds_p; wire [6:0] seg_u, seg_p; wire [3:0] an_u, an_p;
    wire halt_u, halt_p, tx;
    integer errors, k;
    reg [4:0] d0, d1;
    always #5 clk = ~clk;

    dsd8_top_uart #(.IMAGE("tb/top_test.hex"), .REFRESH_BITS(3), .CLK_HZ(16), .BAUD(1)) top_u (
        .clk(clk), .rst_n(rst_n), .switches(8'h01), .buttons(5'h00), .uart_rx(tx),
        .leds(leds_u), .seg(seg_u), .an(an_u), .halted(halt_u), .uart_tx(tx));
    dsd8_top #(.IMAGE("tb/top_test.hex"), .REFRESH_BITS(3)) top_p (
        .clk(clk), .rst_n(rst_n), .switches(8'h00), .buttons(5'h00),
        .leds(leds_p), .seg(seg_p), .an(an_p), .halted(halt_p));

    function [4:0] decode; input [6:0] s; begin
        case (s)
            7'b0010010: decode = 5;  7'b0001000: decode = 10;
            default: decode = 16;
        endcase end endfunction

    task check_display; input [6:0] dummy; input integer which; begin
        d0 = 31; d1 = 31;
        for (k = 0; k < 40; k = k + 1) begin
            @(negedge clk);
            if (which == 0) begin
                if (an_u == 4'b1110) d0 = decode(seg_u);
                if (an_u == 4'b1101) d1 = decode(seg_u);
            end else begin
                if (an_p == 4'b1110) d0 = decode(seg_p);
                if (an_p == 4'b1101) d1 = decode(seg_p);
            end
        end
        if (d1 !== 5'd5 || d0 !== 5'd10) begin
            errors = errors + 1; $display("top %0d: display shows %0d %0d, expected 5 A", which, d1, d0);
        end
    end endtask

    initial begin
        errors = 0;
        repeat (3) @(posedge clk); rst_n = 1;
        k = 0;
        while (!(halt_u && halt_p) && k < 20000) begin @(posedge clk); k = k + 1; end
        #1;
        if (!halt_u || !halt_p) begin errors = errors + 1; $display("a top did not halt"); end
        if (leds_u !== 8'h41) begin errors = errors + 1; $display("dsd8_top_uart LEDs %h, expected 41", leds_u); end
        if (leds_p !== 8'h3C) begin errors = errors + 1; $display("dsd8_top LEDs %h, expected 3C", leds_p); end
        check_display(0, 0);
        check_display(0, 1);
        if (errors == 0) $display("TESTBENCH: PASS");
        else             $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
