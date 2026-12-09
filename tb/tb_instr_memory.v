`timescale 1ns/1ps
// tb_instr_memory.v -- unit test for instr_memory (member A)
// Loads tb/imem_test.hex (4 words) and checks every one of the 512
// addresses: the four loaded words, then 0x0000 (NOP) everywhere else,
// never X. The read is combinational: data follows addr with no clock.
module tb_instr_memory;
    reg        clk = 0;
    reg  [8:0] addr;
    wire [15:0] data;
    integer i, errors;
    reg [15:0] expect;

    instr_memory #(.IMAGE("tb/imem_test.hex")) dut (.clk(clk), .addr(addr), .data(data));

    initial begin
        errors = 0;
        for (i = 0; i < 512; i = i + 1) begin
            addr = i; #1;
            case (i)
                0: expect = 16'h1234;  1: expect = 16'hABCD;
                2: expect = 16'h0000;  3: expect = 16'hFFFF;
                default: expect = 16'h0000;
            endcase
            if (data !== expect) begin
                errors = errors + 1;
                if (errors < 5) $display("addr %0d: got %h expected %h", i, data, expect);
            end
        end
        // combinational: changing the address changes data without a clock edge
        addr = 9'd1; #1;
        if (data !== 16'hABCD) begin errors = errors + 1; $display("no combinational read"); end
        if (errors == 0) $display("TESTBENCH: PASS");
        else             $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
