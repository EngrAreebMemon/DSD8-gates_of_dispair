`timescale 1ns/1ps
// tb_control_unit.v -- self-checking unit test for control_unit (member C)
//
//  1. every instruction class: the cycle in which it retires, the total
//     cycle count back to FETCH, and the enables raised on the way
//     (NOP/HLT 2, CMP/JMP/Bcc 3, LDI/ALU/shift/ST/IN/OUT 4, LD 5);
//  2. all 8 branch conditions x all 16 flag values (128 cases): pc_load
//     and pc_en must equal the expected condition;
//  3. the MEM_IO stall: with io_ready low for N cycles the I/O instruction
//     stays in MEM_IO, keeps both strobes up and retires only when ready;
//  4. HLT: retires in DECODE with pc_en = pc_load = 1, then halted stays
//     high and no enable is raised until reset.
// Expected values are written from the spec's control-signal table, not
// from the RTL.

module tb_control_unit;

    reg clk, rst_n, io_ready;
    reg [3:0] opcode;
    reg [2:0] cond;
    reg [3:0] flags;
    wire pc_en, pc_load, rf_we, mem_we, io_rd, io_wr, flags_we, halted, retire;
    wire [1:0] wb_sel;
    integer errors, i, f, c, n;

    control_unit dut (
        .clk(clk), .rst_n(rst_n), .opcode(opcode), .cond(cond),
        .flags(flags), .io_ready(io_ready),
        .pc_en(pc_en), .pc_load(pc_load), .rf_we(rf_we), .mem_we(mem_we),
        .io_rd(io_rd), .io_wr(io_wr), .flags_we(flags_we), .wb_sel(wb_sel),
        .halted(halted), .retire(retire)
    );

    initial clk = 0;
    always #5 clk = ~clk;

    task tick;
        begin @(posedge clk); #1; end
    endtask

    task check;
        input cond_ok;
        input [8*48-1:0] msg;
        begin
            if (!cond_ok) begin
                errors = errors + 1;
                $display("FAIL: %0s (op=%h cond=%0d flags=%b)", msg, opcode, cond, flags);
            end
        end
    endtask

    task reset_dut;
        begin
            rst_n = 0; io_ready = 1; tick; tick;
            rst_n = 1;                      // now in FETCH
        end
    endtask

    // Run one instruction from FETCH; return the number of cycles until the
    // FSM is back in FETCH (or HALTED). Records whether each enable was ever
    // high, and the cycle number (1-based) in which retire was high.
    reg saw_rf, saw_mem, saw_flags, saw_load, saw_rd, saw_wr;
    integer retire_cycle, retires;
    task run_instr;
        input [3:0] op;
        output integer cycles;
        integer k;
        begin
            opcode = op;
            saw_rf = 0; saw_mem = 0; saw_flags = 0; saw_load = 0; saw_rd = 0; saw_wr = 0;
            retire_cycle = 0; retires = 0; cycles = 0;
            for (k = 1; k <= 12 && (k == 1 || !(pc_en && !pc_load)) && !halted; k = k + 1) begin
                saw_rf = saw_rf | rf_we;       saw_mem = saw_mem | mem_we;
                saw_flags = saw_flags | flags_we; saw_load = saw_load | pc_load;
                saw_rd = saw_rd | io_rd;       saw_wr = saw_wr | io_wr;
                if (retire) begin retire_cycle = k; retires = retires + 1; end
                cycles = k;
                tick;
            end
        end
    endtask

    initial begin
        errors = 0;
        cond = 0; flags = 0; opcode = 0;

        // ---- 1. every class ----
        reset_dut;
        check(pc_en === 1'b1 && retire === 1'b0, "FETCH raises pc_en only");

        reset_dut; run_instr(4'h0, n);
        check(n == 2 && retire_cycle == 2 && retires == 1, "NOP: 2 cycles, retires in DECODE");
        check(!saw_rf && !saw_mem && !saw_flags && !saw_load, "NOP writes nothing");

        reset_dut; run_instr(4'h1, n);
        check(n == 4 && retire_cycle == 4 && retires == 1, "LDI: 4 cycles, retires in WRITEBACK");
        check(saw_rf && !saw_flags && !saw_mem, "LDI writes register, not flags");

        for (i = 4; i <= 10; i = i + 1) begin
            reset_dut; run_instr(i[3:0], n);
            check(n == 4 && retire_cycle == 4 && retires == 1, "ALU/shift: 4 cycles");
            check(saw_rf && saw_flags && !saw_mem, "ALU/shift writes register + flags");
        end

        reset_dut; run_instr(4'hB, n);
        check(n == 3 && retire_cycle == 3 && retires == 1, "CMP: 3 cycles, retires in EXECUTE");
        check(!saw_rf && saw_flags, "CMP writes flags only");

        reset_dut; run_instr(4'hC, n);
        check(n == 3 && retire_cycle == 3 && saw_load, "JMP: 3 cycles, loads PC");
        check(!saw_rf && !saw_flags, "JMP writes no register or flag");

        reset_dut; run_instr(4'h2, n);
        check(n == 5 && retire_cycle == 5 && retires == 1, "LD: 5 cycles");
        check(saw_rf && !saw_mem && !saw_flags && !saw_rd, "LD writes register only");

        reset_dut; run_instr(4'h3, n);
        check(n == 4 && retire_cycle == 4 && saw_mem && !saw_rf, "ST: 4 cycles, mem_we in MEM_IO");

        reset_dut; run_instr(4'hE, n);
        check(n == 4 && retire_cycle == 4 && saw_rd && saw_wr, "IN/OUT: 4 cycles with ready");

        // WRITEBACK source select
        reset_dut; opcode = 4'h2; tick; tick; tick; tick;
        check(retire && wb_sel == 2'b01 && rf_we, "LD selects DMEM in WRITEBACK");
        reset_dut; opcode = 4'h1; tick; tick; tick;
        check(retire && wb_sel == 2'b10 && rf_we, "LDI selects imm8 in WRITEBACK");
        reset_dut; opcode = 4'h4; tick; tick; tick;
        check(retire && wb_sel == 2'b00 && rf_we, "ALU selects result in WRITEBACK");

        // ---- 2. 8 conditions x 16 flag values ----
        for (c = 0; c < 8; c = c + 1) begin
            for (f = 0; f < 16; f = f + 1) begin
                reset_dut;
                cond = c; flags = f; opcode = 4'hD;
                tick; tick;                              // FETCH, DECODE -> EXECUTE
                case (c)
                    0: n = flags[3];  1: n = !flags[3];   // Z
                    2: n = flags[1];  3: n = !flags[1];   // C
                    4: n = flags[2];  5: n = !flags[2];   // N
                    6: n = flags[0];  default: n = !flags[0]; // V
                endcase
                check(pc_load === n[0] && pc_en === n[0] && retire === 1'b1 && flags_we === 1'b0,
                      "branch decision");
            end
        end
        cond = 0; flags = 0;

        // ---- 3. MEM_IO stall ----
        for (i = 0; i < 8; i = i + 1) begin
            reset_dut;
            opcode = 4'hE; io_ready = 0;
            tick; tick; tick;                            // F, D, E -> MEM_IO
            for (n = 0; n < i; n = n + 1) begin
                check(io_rd && io_wr && !retire && !rf_we, "stall holds strobes");
                tick;
            end
            io_ready = 1; #1;
            check(retire && rf_we && wb_sel == 2'b11, "retires and writes in the ready cycle");
            tick;
            check(pc_en && !pc_load && !retire, "back to FETCH after ready");
        end

        // ---- 4. HLT ----
        reset_dut;
        opcode = 4'hF; tick;                             // DECODE
        check(retire && pc_en && pc_load, "HLT retires in DECODE and reloads its PC");
        tick;
        for (i = 0; i < 20; i = i + 1) begin
            opcode = i[3:0];
            #1;
            check(halted && !pc_en && !rf_we && !mem_we && !io_rd && !io_wr && !retire,
                  "HALTED holds everything");
            tick;
        end
        rst_n = 0; tick; rst_n = 1;
        check(!halted && pc_en, "reset leaves HALTED");

        if (errors == 0) $display("TESTBENCH: PASS");
        else             $display("TESTBENCH: FAIL (%0d errors)", errors);
        $finish;
    end

endmodule
