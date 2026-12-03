// gl_cells.v -- the only building blocks of the DSD-8 gate-level netlist.
// Combinational logic uses Verilog gate primitives (and, or, not, xor, xnor,
// nor). The single storage element is a positive-edge D flip-flop (GL_DFF);
// enables and synchronous reset are built from gates around it.

module GL_DFF (input wire clk, input wire d, output reg q);
    always @(posedge clk) q <= d;
endmodule

// 2:1 multiplexer from gates: y = s ? a1 : a0
module GL_MUX2 (input wire s, input wire a0, input wire a1, output wire y);
    wire sn, t0, t1;
    not g0 (sn, s);
    and g1 (t0, a0, sn);
    and g2 (t1, a1, s);
    or  g3 (y, t0, t1);
endmodule

// D flip-flop with synchronous active-low reset and enable:
// q <= !rst_n ? 0 : (en ? d : q)
module GL_DFFRE (input wire clk, input wire rst_n, input wire en, input wire d, output wire q);
    wire hold, dr;
    GL_MUX2 m (.s(en), .a0(q), .a1(d), .y(hold));
    and     r (dr, hold, rst_n);
    GL_DFF  f (.clk(clk), .d(dr), .q(q));
endmodule

// half adder and full adder
module GL_HA (input wire a, input wire b, output wire s, output wire co);
    xor x (s, a, b);
    and c (co, a, b);
endmodule

module GL_FA (input wire a, input wire b, input wire ci, output wire s, output wire co);
    wire p, g, t;
    xor x1 (p, a, b);
    xor x2 (s, p, ci);
    and a1 (g, a, b);
    and a2 (t, p, ci);
    or  o1 (co, g, t);
endmodule
