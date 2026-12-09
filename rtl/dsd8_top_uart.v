// dsd8_top_uart.v -- complete board-level system with the UART pins (fix R3)
// Owner: member A (Areeb)
// Top-level wiring: member A (Areeb)
//
//   U1 instr_memory      512 x 16 program ROM (IMAGE)
//   U2 dsd8_cpu          the processor core
//   U3 io_bus            port decoder: switches, buttons, LEDs, 7-seg
//                        registers, NN accelerator (U4, inside io_bus)
//   U5 board_peripherals UART, timer, SLOW_ECHO on ports 0x20-0x40
//   U6 seg7_driver       SEG_VALUE/SEG_ENABLE -> multiplexed hex digits
//
// Everything the processor needs is on the chip: the program is in U1, the
// NN weights and test inputs are in ROMs inside U4, and run-time input comes
// from the switches, buttons and UART through IN instructions.

module dsd8_top_uart #(
    parameter IMAGE        = "program.hex",
    parameter REFRESH_BITS = 17,
    parameter CLK_HZ       = 100_000_000,
    parameter BAUD         = 115_200
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] switches,
    input  wire [4:0] buttons,
    input  wire       uart_rx,
    output wire [7:0] leds,
    output wire [6:0] seg,
    output wire [3:0] an,
    output wire       halted,
    output wire       uart_tx
);

    wire [8:0]  imem_addr;
    wire [15:0] imem_data;
    wire [7:0]  io_port, io_wdata, io_rdata;
    wire        io_rd, io_wr, io_ready;
    wire [7:0]  seg_value, seg_enable;
    wire [7:0]  periph_port, periph_wdata, periph_rdata;
    wire        periph_rd, periph_wr, periph_ready;

    // trace outputs exist for verification only; unused on the board
    // verilator lint_off UNUSED
    wire        retire;
    wire [8:0]  retire_pc;
    wire [15:0] retire_ir;
    wire        retire_rf_we;
    wire [2:0]  retire_rf_addr;
    wire [7:0]  retire_rf_data;
    wire        retire_mem_we;
    wire [7:0]  retire_mem_addr;
    wire [7:0]  retire_mem_data;
    wire [3:0]  retire_flags;
    wire [3:0]  unused_seg_enable = seg_enable[7:4];
    // verilator lint_on UNUSED

    instr_memory #(.IMAGE(IMAGE)) imem (
        .clk(clk), .addr(imem_addr), .data(imem_data)
    );

    dsd8_cpu cpu (
        .clk(clk), .rst_n(rst_n),
        .imem_addr(imem_addr), .imem_data(imem_data),
        .io_port(io_port), .io_wdata(io_wdata),
        .io_rdata(io_rdata), .io_rd(io_rd), .io_wr(io_wr), .io_ready(io_ready),
        .halted(halted),
        .retire(retire), .retire_pc(retire_pc), .retire_ir(retire_ir),
        .retire_rf_we(retire_rf_we), .retire_rf_addr(retire_rf_addr),
        .retire_rf_data(retire_rf_data),
        .retire_mem_we(retire_mem_we), .retire_mem_addr(retire_mem_addr),
        .retire_mem_data(retire_mem_data),
        .retire_flags(retire_flags)
    );

    io_bus iobus (
        .clk(clk), .rst_n(rst_n),
        .io_port(io_port), .io_wdata(io_wdata),
        .io_rdata(io_rdata), .io_rd(io_rd), .io_wr(io_wr), .io_ready(io_ready),
        .switches(switches), .buttons(buttons),
        .leds(leds), .seg_value(seg_value), .seg_enable(seg_enable),
        .periph_port(periph_port), .periph_wdata(periph_wdata),
        .periph_rdata(periph_rdata), .periph_rd(periph_rd),
        .periph_wr(periph_wr), .periph_ready(periph_ready)
    );

    board_peripherals #(.CLK_HZ(CLK_HZ), .BAUD(BAUD)) periphs (
        .clk(clk), .rst_n(rst_n),
        .periph_port(periph_port), .periph_wdata(periph_wdata),
        .periph_rdata(periph_rdata), .periph_rd(periph_rd),
        .periph_wr(periph_wr), .periph_ready(periph_ready),
        .uart_rx(uart_rx), .uart_tx(uart_tx)
    );

    seg7_driver #(.REFRESH_BITS(REFRESH_BITS)) sevenseg (
        .clk(clk), .rst_n(rst_n),
        .value(seg_value), .enable(seg_enable[3:0]),
        .seg(seg), .an(an)
    );

endmodule
