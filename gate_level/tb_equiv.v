`timescale 1ns/1ps
// tb_equiv.v -- equivalence of the gate-level ALU and control unit against the RTL
//  * ALU: all 2^20 combinations of a, b, op (exhaustive)
//  * control unit: both run in lockstep from reset for 2,000,000 cycles with random
//    opcode, cond, flags, io_ready (+ random resets); every output and the state
//    are compared every cycle. Requires rtl copies renamed alu_ref, control_unit_ref.
module tb_equiv;
    reg  [7:0] a, b; reg [3:0] op;
    wire [7:0] r_g, r_r; wire zg, ng, cg, vg, zr, nr, cr, vr;
    alu     g (.a(a), .b(b), .op(op), .result(r_g), .flag_z(zg), .flag_n(ng), .flag_c(cg), .flag_v(vg));
    alu_ref r (.a(a), .b(b), .op(op), .result(r_r), .flag_z(zr), .flag_n(nr), .flag_c(cr), .flag_v(vr));

    reg clk = 0, rst_n = 0, rdy;
    reg [3:0] opc, fl; reg [2:0] cnd;
    wire [10:0] og, orf; wire [1:0] wg, wr;
    control_unit     cg_ (.clk(clk), .rst_n(rst_n), .opcode(opc), .cond(cnd), .flags(fl), .io_ready(rdy),
        .pc_en(og[0]), .pc_load(og[1]), .rf_we(og[2]), .mem_we(og[3]), .io_rd(og[4]), .io_wr(og[5]),
        .flags_we(og[6]), .wb_sel(wg), .halted(og[7]), .retire(og[8]));
    control_unit_ref cr_ (.clk(clk), .rst_n(rst_n), .opcode(opc), .cond(cnd), .flags(fl), .io_ready(rdy),
        .pc_en(orf[0]), .pc_load(orf[1]), .rf_we(orf[2]), .mem_we(orf[3]), .io_rd(orf[4]), .io_wr(orf[5]),
        .flags_we(orf[6]), .wb_sel(wr), .halted(orf[7]), .retire(orf[8]));
    assign og[10:9] = 0; assign orf[10:9] = 0;

    integer i, err = 0, cyc, seen;
    reg [5:0] states_seen;
    initial begin
        for (i = 0; i < (1 << 20); i = i + 1) begin
            {op, a, b} = i; #1;
            if ({r_g, zg, ng, cg, vg} !== {r_r, zr, nr, cr, vr}) begin
                err = err + 1;
                if (err < 5) $display("ALU MISMATCH op=%h a=%h b=%h gl=%h %b%b%b%b rtl=%h %b%b%b%b", op, a, b, r_g, zg, ng, cg, vg, r_r, zr, nr, cr, vr);
            end
        end
        $display("ALU: %0d input combinations checked, %0d mismatches", 1 << 20, err);

        states_seen = 0;
        opc = 0; cnd = 0; fl = 0; rdy = 1;
        repeat (2) begin #5 clk = 1; #5 clk = 0; end
        for (cyc = 0; cyc < 2000000; cyc = cyc + 1) begin
            rst_n = ($random % 5000) != 0;
            opc = $random; cnd = $random; fl = $random; rdy = ($random % 3) != 0;
            #1;
            states_seen[cr_.state] = 1'b1;
            if ({og, wg} !== {orf, wr} || cg_.q !== cr_.state) begin
                err = err + 1;
                if (err < 5) $display("CU MISMATCH cyc %0d state %0d op %h: gl=%b %b rtl=%b %b", cyc, cr_.state, opc, og, wg, orf, wr);
            end
            #4 clk = 1; #5 clk = 0;
        end
        $display("Control unit: 2,000,000 lockstep cycles, states visited %b, total mismatches %0d", states_seen, err);
        if (err == 0) $display("TESTBENCH: PASS"); else $display("TESTBENCH: FAIL (%0d)", err);
        $finish;
    end
endmodule
