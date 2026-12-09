`timescale 1ns/1ps
// tb_board_peripherals.v -- unit test for board_peripherals (fix R3)
// Drives the peripheral side of the I/O bus with the same request/ready
// handshake the CPU uses. UART: tx is looped back to rx; 16 cycles per bit.
//  * UART: send 8 bytes; while busy a second write is held (ready low);
//    each byte comes back on RX, status shows rx_valid, reading clears it
//  * timer: counts only when enabled, clear works
//  * SLOW_ECHO: ready comes 1-8 cycles after the request, echoes the value
//  * unmapped ports: read 0x00, ready at once
module tb_board_peripherals;
    reg clk = 0, rst_n = 0;
    reg [7:0] port, wdata; reg rd = 0, wr = 0;
    wire [7:0] rdata; wire ready; wire tx;
    integer errors, i, waited, t0;
    reg [7:0] got;
    reg [7:0] bytes [0:7];
    always #5 clk = ~clk;

    board_peripherals #(.CLK_HZ(16), .BAUD(1)) dut (
        .clk(clk), .rst_n(rst_n), .periph_port(port), .periph_wdata(wdata),
        .periph_rdata(rdata), .periph_rd(rd), .periph_wr(wr), .periph_ready(ready),
        .uart_rx(tx), .uart_tx(tx));

    // one bus transfer: hold the request until ready, like MEM_IO does
    task xfer; input is_wr; input [7:0] p; input [7:0] d; output [7:0] q; output integer w;
        begin
            port = p; wdata = d; rd = !is_wr; wr = is_wr; w = 0; #1;
            while (!ready) begin @(posedge clk); #1; w = w + 1; end
            q = rdata;
            @(posedge clk); #1; rd = 0; wr = 0;
        end endtask

    task fail; input [8*40-1:0] m; begin errors = errors + 1; $display("FAIL: %0s", m); end endtask

    initial begin
        errors = 0; port = 0; wdata = 0;
        bytes[0] = 8'h41; bytes[1] = 8'h00; bytes[2] = 8'hFF; bytes[3] = 8'h55;
        bytes[4] = 8'hAA; bytes[5] = 8'h80; bytes[6] = 8'h01; bytes[7] = 8'h7E;
        repeat (3) @(posedge clk); #1 rst_n = 1;

        // ---- UART loopback ----
        if (tx !== 1'b1) fail("tx line not idle high");
        for (i = 0; i < 8; i = i + 1) begin
            xfer(1, 8'h20, bytes[i], got, waited);
            if (waited != 0) fail("first TX write waited");
            xfer(1, 8'h20, 8'h33, got, waited);    // second write while busy ...
            if (waited < 100) fail("TX write not held while busy");
            // ... it was accepted after the first byte finished; its echo
            // overwrites the first, so read the first one as it arrives
            t0 = 0;
            xfer(0, 8'h22, 0, got, waited);
            if (got[1] !== 1'b1) fail("rx_valid not set after a byte");
            xfer(0, 8'h21, 0, got, waited);
            if (got !== bytes[i]) begin fail("RX byte wrong"); $display("  got %h want %h", got, bytes[i]); end
            xfer(0, 8'h22, 0, got, waited);
            if (got[1] !== 1'b0) fail("reading RX did not clear rx_valid");
            while (got[0] || !got[1]) xfer(0, 8'h22, 0, got, waited);   // let the 0x33 arrive
            xfer(0, 8'h21, 0, got, waited);
            if (got !== 8'h33) fail("second byte wrong");
        end

        // ---- timer ----
        xfer(1, 8'h31, 8'h02, got, waited);                      // clear, disabled
        repeat (10) @(posedge clk);
        xfer(0, 8'h30, 0, got, waited);
        if (got !== 8'h00) fail("timer counted while disabled");
        xfer(1, 8'h31, 8'h01, got, waited);                      // enable
        repeat (20) @(posedge clk);
        xfer(0, 8'h30, 0, got, waited);
        if (got < 8'd20 || got > 8'd23) begin fail("timer count wrong"); $display("  count %0d", got); end
        xfer(1, 8'h31, 8'h02, got, waited);                      // clear + stop
        xfer(0, 8'h30, 0, got, waited);
        if (got > 8'd1) fail("timer clear failed");

        // ---- SLOW_ECHO ----
        for (i = 0; i < 16; i = i + 1) begin
            xfer(1, 8'h40, i * 17, got, waited);
            if (waited < 1 || waited > 8) begin fail("SLOW_ECHO write wait out of range"); $display("  waited %0d", waited); end
            xfer(0, 8'h40, 0, got, waited);
            if (got !== i * 17) fail("SLOW_ECHO value wrong");
        end

        // ---- unmapped ----
        xfer(0, 8'h77, 0, got, waited);
        if (got !== 8'h00 || waited != 0) fail("unmapped port");

        if (errors == 0) $display("TESTBENCH: PASS");
        else             $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
