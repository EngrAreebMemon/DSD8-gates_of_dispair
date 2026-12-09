// dsd8_top.v -- board top without UART pins (switches, buttons, LEDs, 7-seg)
// Owner: member A (Areeb)
//
// The same system as dsd8_top_uart; the UART receive line is held idle
// (high) and the transmit pin is left unconnected, so boards without a
// USB-UART bridge use this top. Timer and SLOW_ECHO still work.

module dsd8_top #(
    parameter IMAGE        = "program.hex",
    parameter REFRESH_BITS = 17
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] switches,
    input  wire [4:0] buttons,
    output wire [7:0] leds,
    output wire [6:0] seg,
    output wire [3:0] an,
    output wire       halted
);

    // verilator lint_off UNUSED
    wire uart_tx_unused;
    // verilator lint_on UNUSED

    dsd8_top_uart #(.IMAGE(IMAGE), .REFRESH_BITS(REFRESH_BITS)) sys (
        .clk(clk), .rst_n(rst_n),
        .switches(switches), .buttons(buttons),
        .uart_rx(1'b1),
        .leds(leds), .seg(seg), .an(an), .halted(halted),
        .uart_tx(uart_tx_unused)
    );

endmodule
