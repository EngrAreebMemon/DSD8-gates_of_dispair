`timescale 1ns/1ps
// tb_reset_halt.v -- reset and halt rules on the whole core (fixes R4, R5, R7)
//  * run tb/reset_halt.asm, which stores 0x77 at DMEM[0x40];
//  * while halted: halted stays high, the PC stays on the HLT (address 5),
//    nothing retires;
//  * reset in the middle of the second run, then run a third time: every run
//    must read DMEM[0x40] = 0x00 before its own store (reset clears memory).
module tb_reset_halt;
    reg clk = 0, rst_n = 0;
    wire [8:0] imem_addr; wire [15:0] imem_data;
    wire [7:0] io_port, io_wdata;
    wire io_rd, io_wr;
    wire halted, retire, retire_rf_we, retire_mem_we;
    wire [8:0] retire_pc; wire [15:0] retire_ir;
    wire [2:0] retire_rf_addr; wire [7:0] retire_rf_data, retire_mem_addr, retire_mem_data;
    wire [3:0] retire_flags;
    integer errors, run, k, cyc;
    always #5 clk = ~clk;

    dsd8_cpu dut (.clk(clk), .rst_n(rst_n), .imem_addr(imem_addr), .imem_data(imem_data),
        .io_port(io_port), .io_wdata(io_wdata), .io_rdata(8'h00), .io_rd(io_rd), .io_wr(io_wr),
        .io_ready(1'b1), .halted(halted), .retire(retire), .retire_pc(retire_pc), .retire_ir(retire_ir),
        .retire_rf_we(retire_rf_we), .retire_rf_addr(retire_rf_addr), .retire_rf_data(retire_rf_data),
        .retire_mem_we(retire_mem_we), .retire_mem_addr(retire_mem_addr),
        .retire_mem_data(retire_mem_data), .retire_flags(retire_flags));
    instr_memory #(.IMAGE("tb/reset_halt.hex")) imem (.clk(clk), .addr(imem_addr), .data(imem_data));

    // check every retired LD: PC 1 must read 0x00, PC 4 must read 0x77
    always @(posedge clk) if (rst_n && retire && retire_ir[15:12] == 4'h2) begin
        if (retire_pc == 9'd1 && retire_rf_data !== 8'h00) begin
            errors = errors + 1; $display("run %0d: LD after reset read %h, expected 00", run, retire_rf_data);
        end
        if (retire_pc == 9'd4 && retire_rf_data !== 8'h77) begin
            errors = errors + 1; $display("run %0d: LD after ST read %h, expected 77", run, retire_rf_data);
        end
    end

    task do_reset; begin rst_n = 0; repeat (2) @(posedge clk); #1 rst_n = 1; end endtask

    initial begin
        errors = 0;
        for (run = 1; run <= 3; run = run + 1) begin
            do_reset;
            if (run == 2) begin
                repeat (9) @(posedge clk);         // stop part-way (after the ST)
                #1; if (halted) begin errors = errors + 1; $display("halted too early"); end
                do_reset;
            end
            cyc = 0;
            while (!halted && cyc < 200) begin @(posedge clk); #1; cyc = cyc + 1; end
            if (!halted) begin errors = errors + 1; $display("run %0d did not halt", run); end
            for (k = 0; k < 20; k = k + 1) begin
                if (!halted || retire || imem_addr !== 9'd5) begin
                    errors = errors + 1;
                    if (errors < 8) $display("run %0d: while halted pc=%0d halted=%b retire=%b", run, imem_addr, halted, retire);
                end
                @(posedge clk); #1;
            end
        end
        if (errors == 0) $display("TESTBENCH: PASS");
        else             $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end
endmodule
