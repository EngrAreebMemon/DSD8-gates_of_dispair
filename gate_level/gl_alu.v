// gl_alu.v -- gate-level ALU (same ports and behaviour as rtl/alu.v)
//  adder      : 8 x GL_FA, carry-in 0            -> sum,  c_add (= add9[8])
//  subtractor : 8 x GL_FA on ~b, carry-in 1      -> diff, c_sub (= sub9[8], 1 = no borrow)
//  logic      : per bit AND, OR, XOR
//  shifter    : wiring (SHL takes a[i-1], SHR takes a[i+1])
//  op decoder : one-hot selects from op[3:0]
//  result     : per bit AND-OR multiplexer of the seven candidates
//  flags      : Z = NOR of result; N = result[7]; C and V by AND-OR of selects
module alu (
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire [3:0] op,
    output wire [7:0] result,
    output wire       flag_z,
    output wire       flag_n,
    output wire       flag_c,
    output wire       flag_v
);
    // ---- op decoder ----
    wire [3:0] opn;
    not i0 (opn[0], op[0]); not i1 (opn[1], op[1]); not i2 (opn[2], op[2]); not i3 (opn[3], op[3]);
    wire s_add, s_sub5, s_cmp, s_sub, s_and, s_or, s_xor, s_shl, s_shr;
    and k4 (s_add,  opn[3], op[2],  opn[1], opn[0]);   // 0100 ADD
    and k5 (s_sub5, opn[3], op[2],  opn[1], op[0]);    // 0101 SUB
    and kB (s_cmp,  op[3],  opn[2], op[1],  op[0]);    // 1011 CMP
    or  kS (s_sub,  s_sub5, s_cmp);
    and k6 (s_and,  opn[3], op[2],  op[1],  opn[0]);   // 0110 AND
    and k7 (s_or,   opn[3], op[2],  op[1],  op[0]);    // 0111 OR
    and k8 (s_xor,  op[3],  opn[2], opn[1], opn[0]);   // 1000 XOR
    and k9 (s_shl,  op[3],  opn[2], opn[1], op[0]);    // 1001 SHL
    and kA (s_shr,  op[3],  opn[2], op[1],  opn[0]);   // 1010 SHR

    // ---- adder and subtractor ----
    wire [8:0] ca, cs;
    wire [7:0] sum, diff, bn;
    assign ca[0] = 1'b0;
    assign cs[0] = 1'b1;
    genvar i;
    generate for (i = 0; i < 8; i = i + 1) begin : bit_
        not     nb  (bn[i], b[i]);
        GL_FA   fa  (.a(a[i]), .b(b[i]),  .ci(ca[i]), .s(sum[i]),  .co(ca[i+1]));
        GL_FA   fs  (.a(a[i]), .b(bn[i]), .ci(cs[i]), .s(diff[i]), .co(cs[i+1]));
        wire l_and, l_or, l_xor;
        and la (l_and, a[i], b[i]);
        or  lo (l_or,  a[i], b[i]);
        xor lx (l_xor, a[i], b[i]);
        wire t_add, t_sub, t_and, t_or, t_xor, t_shl, t_shr;
        and m1 (t_add, s_add, sum[i]);
        and m2 (t_sub, s_sub, diff[i]);
        and m3 (t_and, s_and, l_and);
        and m4 (t_or,  s_or,  l_or);
        and m5 (t_xor, s_xor, l_xor);
        if (i > 0) begin : shl_ and m6 (t_shl, s_shl, a[i-1]); end
        else       begin : shl0 assign t_shl = 1'b0;          end
        if (i < 7) begin : shr_ and m7 (t_shr, s_shr, a[i+1]); end
        else       begin : shr7 assign t_shr = 1'b0;          end
        or  m8 (result[i], t_add, t_sub, t_and, t_or, t_xor, t_shl, t_shr);
    end endgenerate

    // ---- flags ----
    wire z_lo, z_hi;
    or  z1 (z_lo, result[0], result[1], result[2], result[3]);
    or  z2 (z_hi, result[4], result[5], result[6], result[7]);
    nor z3 (flag_z, z_lo, z_hi);
    assign flag_n = result[7];

    wire c1, c2, c3, c4;
    and cc1 (c1, s_add, ca[8]);
    and cc2 (c2, s_sub, cs[8]);
    and cc3 (c3, s_shl, a[7]);
    and cc4 (c4, s_shr, a[0]);
    or  cc5 (flag_c, c1, c2, c3, c4);

    wire same_sign, diff_sign, r_flip, v1, v2;
    xnor vs (same_sign, a[7], b[7]);
    xor  vd (diff_sign, a[7], b[7]);
    xor  vr (r_flip, result[7], a[7]);
    and  va (v1, s_add, same_sign, r_flip);
    and  vb (v2, s_sub, diff_sign, r_flip);
    or   vo (flag_v, v1, v2);
endmodule
