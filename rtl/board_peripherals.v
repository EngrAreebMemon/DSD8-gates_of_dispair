// board_peripherals.v -- synthesisable UART, timer and SLOW_ECHO (fix R3)
// Owner: member B (Hamadullah)
//
// sim/peripherals.v holds the instructor's reference models of the standard
// port map (Section 7.2); they are simulation-only. Before this fix the board
// top tied the peripheral side of the I/O bus off (rdata = 0, ready = 1), so
// on the FPGA the UART, timer and SLOW_ECHO ports did nothing. This module is
// the hardware version, with the same register behaviour:
//
//   0x20 W  UART_TX      send a byte; io_ready stays low while the
//                        transmitter is busy, so OUT simply waits
//   0x21 R  UART_RX      last received byte; reading clears rx_valid
//   0x22 R  UART_STATUS  {6'b0, rx_valid, tx_busy}
//   0x30 R  TIMER        free-running 8-bit count (when enabled)
//   0x31 W  TIMER_CTRL   bit 0 enable, bit 1 clear
//   0x40 RW SLOW_ECHO    echoes the last written byte after 0-7 wait cycles
//   other   unmapped     reads 0x00, writes ignored, never stall
//
// UART: 8 data bits, no parity, 1 stop bit, LSB first, CLK_HZ / BAUD
// cycles per bit; the RX line is synchronised by two flip-flops and sampled
// in the middle of each bit.

module board_peripherals #(
    parameter CLK_HZ = 100_000_000,
    parameter BAUD   = 115_200
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] periph_port,
    input  wire [7:0] periph_wdata,
    output reg  [7:0] periph_rdata,
    input  wire       periph_rd,
    input  wire       periph_wr,
    output reg        periph_ready,
    input  wire       uart_rx,
    output wire       uart_tx
);

    localparam integer DIV = CLK_HZ / BAUD;          // cycles per bit
    localparam integer DW  = 16;                     // divider counter width

    wire request = periph_rd | periph_wr;

    // ------------------------------------------------------------ UART TX
    reg [9:0]    tx_shift;                           // {stop, data, start}
    reg [3:0]    tx_bits;                            // bits still to send
    reg [DW-1:0] tx_cnt;
    wire         tx_busy = (tx_bits != 4'd0);
    wire         tx_go   = periph_wr && (periph_port == 8'h20) && !tx_busy;

    assign uart_tx = tx_busy ? tx_shift[0] : 1'b1;

    always @(posedge clk) begin
        if (!rst_n) begin
            tx_shift <= 10'h3FF;
            tx_bits  <= 4'd0;
            tx_cnt   <= {DW{1'b0}};
        end else if (tx_go) begin
            tx_shift <= {1'b1, periph_wdata, 1'b0};
            tx_bits  <= 4'd10;
            tx_cnt   <= DIV[DW-1:0] - 1'b1;
        end else if (tx_busy) begin
            if (tx_cnt == {DW{1'b0}}) begin
                tx_shift <= {1'b1, tx_shift[9:1]};
                tx_bits  <= tx_bits - 4'd1;
                tx_cnt   <= DIV[DW-1:0] - 1'b1;
            end else begin
                tx_cnt <= tx_cnt - 1'b1;
            end
        end
    end

    // ------------------------------------------------------------ UART RX
    reg          rx_s1, rx_s2;                       // synchroniser
    reg          rx_active;
    reg [3:0]    rx_bits;
    reg [DW-1:0] rx_cnt;
    reg [7:0]    rx_shift, rx_data;
    reg          rx_valid;
    wire         rx_take = periph_rd && (periph_port == 8'h21);

    always @(posedge clk) begin
        if (!rst_n) begin
            rx_s1 <= 1'b1; rx_s2 <= 1'b1;
            rx_active <= 1'b0;
            rx_bits <= 4'd0;
            rx_cnt <= {DW{1'b0}};
            rx_shift <= 8'h00;
            rx_data <= 8'h00;
            rx_valid <= 1'b0;
        end else begin
            rx_s1 <= uart_rx;
            rx_s2 <= rx_s1;
            if (rx_take)
                rx_valid <= 1'b0;
            if (!rx_active) begin
                if (!rx_s2) begin                    // start bit edge
                    rx_active <= 1'b1;
                    rx_bits   <= 4'd9;               // 8 data + stop
                    rx_cnt    <= DIV[DW-1:0] + (DIV[DW-1:0] >> 1) - 1'b1;  // to mid of bit 0
                end
            end else if (rx_cnt != {DW{1'b0}}) begin
                rx_cnt <= rx_cnt - 1'b1;
            end else if (rx_bits != 4'd1) begin
                rx_shift <= {rx_s2, rx_shift[7:1]};
                rx_bits  <= rx_bits - 4'd1;
                rx_cnt   <= DIV[DW-1:0] - 1'b1;
            end else begin                           // middle of the stop bit
                rx_active <= 1'b0;
                if (rx_s2) begin
                    rx_data  <= rx_shift;
                    rx_valid <= 1'b1;
                end
            end
        end
    end

    // ------------------------------------------------------------ timer
    reg [7:0] timer_count;
    reg       timer_enable;
    always @(posedge clk) begin
        if (!rst_n) begin
            timer_count  <= 8'h00;
            timer_enable <= 1'b0;
        end else if (periph_wr && periph_port == 8'h31) begin
            timer_enable <= periph_wdata[0];
            if (periph_wdata[1]) timer_count <= 8'h00;
        end else if (timer_enable) begin
            timer_count <= timer_count + 8'h01;
        end
    end

    // ------------------------------------------------------------ SLOW_ECHO
    reg [2:0] free_counter;
    always @(posedge clk) begin
        if (!rst_n) free_counter <= 3'b000;
        else        free_counter <= free_counter + 3'b001;
    end

    reg [7:0] echo_value;
    reg [2:0] echo_delay;
    reg       echo_busy;
    wire      is_echo = (periph_port == 8'h40);

    always @(posedge clk) begin
        if (!rst_n) begin
            echo_busy  <= 1'b0;
            echo_delay <= 3'h0;
            echo_value <= 8'h00;
        end else if (is_echo && request && !echo_busy) begin
            echo_busy  <= 1'b1;
            echo_delay <= free_counter;              // 0-7, varies per request
            if (periph_wr) echo_value <= periph_wdata;
        end else if (echo_busy) begin
            if (echo_delay == 3'h0) echo_busy <= 1'b0;
            else                    echo_delay <= echo_delay - 3'h1;
        end
    end

    // ------------------------------------------------------------ decode
    always @(*) begin
        periph_rdata = 8'h00;
        periph_ready = 1'b0;
        if (request) begin
            case (periph_port)
                8'h20: periph_ready = !tx_busy;
                8'h21: begin periph_rdata = rx_data; periph_ready = 1'b1; end
                8'h22: begin periph_rdata = {6'b000000, rx_valid, tx_busy}; periph_ready = 1'b1; end
                8'h30: begin periph_rdata = timer_count; periph_ready = 1'b1; end
                8'h31: periph_ready = 1'b1;
                8'h40: begin
                    periph_rdata = echo_value;
                    periph_ready = echo_busy && (echo_delay == 3'h0);
                end
                default: periph_ready = 1'b1;
            endcase
        end
    end

endmodule
