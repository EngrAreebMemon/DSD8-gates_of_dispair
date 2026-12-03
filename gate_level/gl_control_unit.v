// gl_control_unit.v -- gate-level control_unit (same frozen ports as rtl/control_unit.v)
// State encoding (as in the RTL): FETCH=000 DECODE=001 EXECUTE=010 MEM_IO=011
// WRITEBACK=100 HALTED=101; 110/111 decode to nothing and fall back to FETCH.
//
// Next-state equations (one term per arrow of the state diagram):
//   n0 = F | D.hlt | E.mem | M.~ld.~st.~rdy | H            (-> DECODE, MEM_IO, HALTED)
//   n1 = D.~nop.~hlt | E.mem | M.~ld.~st.~rdy              (-> EXECUTE, MEM_IO)
//   n2 = D.hlt | E.~mem.wbk | M.ld | H                     (-> WRITEBACK, HALTED)
//   with mem = ld|st|io and wbk = alu|shift|ldi
// Outputs:
//   pc_en    = F | D.hlt | E.jmp | E.br.taken
//   pc_load  =     D.hlt | E.jmp | E.br.taken
//   flags_we = E.(alu|shift|cmp)
//   mem_we   = M.st
//   io_rd = io_wr = M.io          (dsd8_cpu qualifies them with io_dir)
//   rf_we    = W | M.io.rdy
//   wb_sel1  = M.io | W.ldi       wb_sel0 = M.io | W.ld
//   retire   = D.(nop|hlt) | E.~mem.~wbk | M.st | M.io.rdy | W
//   halted   = H
// (M.io is written M.~ld.~st, exactly as the RTL's "else" branch in MEM_IO.)
module control_unit (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [3:0] opcode,
    input  wire [2:0] cond,
    input  wire [3:0] flags,      // {Z,N,C,V}
    input  wire       io_ready,
    output wire       pc_en,
    output wire       pc_load,
    output wire       rf_we,
    output wire       mem_we,
    output wire       io_rd,
    output wire       io_wr,
    output wire       flags_we,
    output wire [1:0] wb_sel,
    output wire       halted,
    output wire       retire
);
    // ---- state register (3 D flip-flops, synchronous reset) ----
    wire [2:0] q, n, d;
    and r0 (d[0], n[0], rst_n);
    and r1 (d[1], n[1], rst_n);
    and r2 (d[2], n[2], rst_n);
    GL_DFF s0 (.clk(clk), .d(d[0]), .q(q[0]));
    GL_DFF s1 (.clk(clk), .d(d[1]), .q(q[1]));
    GL_DFF s2 (.clk(clk), .d(d[2]), .q(q[2]));

    // ---- state decoder ----
    wire [2:0] qn;
    not iq0 (qn[0], q[0]); not iq1 (qn[1], q[1]); not iq2 (qn[2], q[2]);
    wire S_F, S_D, S_E, S_M, S_W, S_H;
    and sf (S_F, qn[2], qn[1], qn[0]);
    and sd (S_D, qn[2], qn[1], q[0]);
    and se (S_E, qn[2], q[1],  qn[0]);
    and sm (S_M, qn[2], q[1],  q[0]);
    and sw (S_W, q[2],  qn[1], qn[0]);
    and sh (S_H, q[2],  qn[1], q[0]);

    // ---- opcode decoder ----
    wire [3:0] on;
    not io0 (on[0], opcode[0]); not io1 (on[1], opcode[1]); not io2 (on[2], opcode[2]); not io3 (on[3], opcode[3]);
    wire is_nop, is_ldi, is_ld, is_st, is_alu, is_sh, is_cmp, is_jmp, is_br, is_io, is_hlt;
    and o0 (is_nop, on[3], on[2], on[1], on[0]);                 // 0
    and o1 (is_ldi, on[3], on[2], on[1], opcode[0]);             // 1
    and o2 (is_ld,  on[3], on[2], opcode[1], on[0]);             // 2
    and o3 (is_st,  on[3], on[2], opcode[1], opcode[0]);         // 3
    wire op4_7, op8;
    and o47 (op4_7, on[3], opcode[2]);                           // 4..7
    and o8  (op8,   opcode[3], on[2], on[1], on[0]);             // 8
    or  oal (is_alu, op4_7, op8);                                // ADD SUB AND OR XOR
    wire op9, opA;
    and o9 (op9, opcode[3], on[2], on[1], opcode[0]);            // 9 SHL
    and oA (opA, opcode[3], on[2], opcode[1], on[0]);            // A SHR
    or  osh (is_sh, op9, opA);
    and oB (is_cmp, opcode[3], on[2], opcode[1], opcode[0]);     // B
    and oC (is_jmp, opcode[3], opcode[2], on[1], on[0]);         // C
    and oD (is_br,  opcode[3], opcode[2], on[1], opcode[0]);     // D
    and oE (is_io,  opcode[3], opcode[2], opcode[1], on[0]);     // E
    and oF (is_hlt, opcode[3], opcode[2], opcode[1], opcode[0]); // F
    wire mem, wbk, nmem, nwbk;
    or  cm (mem, is_ld, is_st, is_io);
    or  cw (wbk, is_alu, is_sh, is_ldi);
    not nm (nmem, mem);
    not nw (nwbk, wbk);

    // ---- branch condition: AND-OR 8:1 selector on cond ----
    wire [2:0] cn;
    not ic0 (cn[0], cond[0]); not ic1 (cn[1], cond[1]); not ic2 (cn[2], cond[2]);
    wire Z = flags[3], N = flags[2], C = flags[1], V = flags[0];
    wire Zn, Nn, Cn, Vn;
    not fz (Zn, Z); not fn_ (Nn, N); not fc (Cn, C); not fv (Vn, V);
    wire [7:0] bt;
    and b0 (bt[0], cn[2], cn[1], cn[0], Z);       // BEQ
    and b1 (bt[1], cn[2], cn[1], cond[0], Zn);    // BNE
    and b2 (bt[2], cn[2], cond[1], cn[0], C);     // BCS
    and b3 (bt[3], cn[2], cond[1], cond[0], Cn);  // BCC
    and b4 (bt[4], cond[2], cn[1], cn[0], N);     // BMI
    and b5 (bt[5], cond[2], cn[1], cond[0], Nn);  // BPL
    and b6 (bt[6], cond[2], cond[1], cn[0], V);   // BVS
    and b7 (bt[7], cond[2], cond[1], cond[0], Vn);// BVC
    wire taken;
    or  bo (taken, bt[0], bt[1], bt[2], bt[3], bt[4], bt[5], bt[6], bt[7]);

    // ---- shared product terms ----
    wire D_hlt, E_mem, E_jmp, E_brt, M_wait, M_io, M_io_rdy, nld_nst, rdy_n, D_go, E_wb, E_ret;
    not  ir (rdy_n, io_ready);
    and  p1 (D_hlt, S_D, is_hlt);
    and  p2 (E_mem, S_E, mem);
    and  p3 (E_jmp, S_E, is_jmp);
    and  p4 (E_brt, S_E, is_br, taken);
    wire nld, nst;
    not  il (nld, is_ld); not is_ (nst, is_st);
    and  p5 (nld_nst, nld, nst);
    and  p6 (M_io, S_M, nld_nst);                     // MEM_IO, I/O instruction
    and  p7 (M_wait, M_io, rdy_n);                     // stall
    and  p8 (M_io_rdy, M_io, io_ready);
    wire nnop, nhlt;
    not  in_ (nnop, is_nop); not ih (nhlt, is_hlt);
    and  p9 (D_go, S_D, nnop, nhlt);
    and  pa (E_wb, S_E, nmem, wbk);
    and  pb (E_ret, S_E, nmem, nwbk);

    // ---- next state ----
    or  n0g (n[0], S_F, D_hlt, E_mem, M_wait, S_H);
    or  n1g (n[1], D_go, E_mem, M_wait);
    wire M_ld;
    and pl (M_ld, S_M, is_ld);
    or  n2g (n[2], D_hlt, E_wb, M_ld, S_H);

    // ---- outputs ----
    or  g_pcl (pc_load, D_hlt, E_jmp, E_brt);
    or  g_pce (pc_en, S_F, pc_load);
    wire alu_cmp;
    or  g_ac (alu_cmp, is_alu, is_sh, is_cmp);
    and g_fw (flags_we, S_E, alu_cmp);
    wire M_st;
    and g_ms (M_st, S_M, is_st);
    assign mem_we = M_st;
    assign io_rd  = M_io;
    assign io_wr  = M_io;
    or  g_rf (rf_we, S_W, M_io_rdy);
    wire W_ldi, W_ld;
    and g_wi (W_ldi, S_W, is_ldi);
    and g_wl (W_ld,  S_W, is_ld);
    or  g_w1 (wb_sel[1], M_io, W_ldi);
    or  g_w0 (wb_sel[0], M_io, W_ld);
    wire D_ret, nh;
    or  g_nh (nh, is_nop, is_hlt);
    and g_dr (D_ret, S_D, nh);
    or  g_rt (retire, D_ret, E_ret, M_st, M_io_rdy, S_W);
    assign halted = S_H;
endmodule
