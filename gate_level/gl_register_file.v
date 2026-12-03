// gl_register_file.v -- gate-level register_file (8 x 8, 2 read ports, 1 write)
// Write: 3-to-8 decoder (AND3 of true/inverted address bits) ANDed with we
//        gives one enable per register; 64 x GL_DFFRE.
// Read:  per port and per bit, an 8:1 mux tree of seven GL_MUX2 (ra[0], ra[1], ra[2]).
module register_file (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [2:0] ra1,
    input  wire [2:0] ra2,
    output wire [7:0] rd1,
    output wire [7:0] rd2,
    input  wire       we,
    input  wire [2:0] wa,
    input  wire [7:0] wd
);
    wire [2:0] wan;
    not n0 (wan[0], wa[0]);
    not n1 (wan[1], wa[1]);
    not n2 (wan[2], wa[2]);
    wire [7:0] dec, wen;
    and d0 (dec[0], wan[2], wan[1], wan[0]);
    and d1 (dec[1], wan[2], wan[1], wa[0]);
    and d2 (dec[2], wan[2], wa[1],  wan[0]);
    and d3 (dec[3], wan[2], wa[1],  wa[0]);
    and d4 (dec[4], wa[2],  wan[1], wan[0]);
    and d5 (dec[5], wa[2],  wan[1], wa[0]);
    and d6 (dec[6], wa[2],  wa[1],  wan[0]);
    and d7 (dec[7], wa[2],  wa[1],  wa[0]);

    wire [7:0] q [0:7];
    genvar r, b;
    generate for (r = 0; r < 8; r = r + 1) begin : reg_
        and e (wen[r], we, dec[r]);
        for (b = 0; b < 8; b = b + 1) begin : bit_
            GL_DFFRE ff (.clk(clk), .rst_n(rst_n), .en(wen[r]), .d(wd[b]), .q(q[r][b]));
        end
    end endgenerate

    // read ports: 8:1 mux trees
    generate for (b = 0; b < 8; b = b + 1) begin : rd_
        wire [3:0] l1a, l1b; wire [1:0] l2a, l2b;
        GL_MUX2 ga0 (.s(ra1[0]), .a0(q[0][b]), .a1(q[1][b]), .y(l1a[0]));
        GL_MUX2 ga1 (.s(ra1[0]), .a0(q[2][b]), .a1(q[3][b]), .y(l1a[1]));
        GL_MUX2 ga2 (.s(ra1[0]), .a0(q[4][b]), .a1(q[5][b]), .y(l1a[2]));
        GL_MUX2 ga3 (.s(ra1[0]), .a0(q[6][b]), .a1(q[7][b]), .y(l1a[3]));
        GL_MUX2 ga4 (.s(ra1[1]), .a0(l1a[0]),  .a1(l1a[1]),  .y(l2a[0]));
        GL_MUX2 ga5 (.s(ra1[1]), .a0(l1a[2]),  .a1(l1a[3]),  .y(l2a[1]));
        GL_MUX2 ga6 (.s(ra1[2]), .a0(l2a[0]),  .a1(l2a[1]),  .y(rd1[b]));
        GL_MUX2 b0 (.s(ra2[0]), .a0(q[0][b]), .a1(q[1][b]), .y(l1b[0]));
        GL_MUX2 b1 (.s(ra2[0]), .a0(q[2][b]), .a1(q[3][b]), .y(l1b[1]));
        GL_MUX2 b2 (.s(ra2[0]), .a0(q[4][b]), .a1(q[5][b]), .y(l1b[2]));
        GL_MUX2 b3 (.s(ra2[0]), .a0(q[6][b]), .a1(q[7][b]), .y(l1b[3]));
        GL_MUX2 b4 (.s(ra2[1]), .a0(l1b[0]),  .a1(l1b[1]),  .y(l2b[0]));
        GL_MUX2 b5 (.s(ra2[1]), .a0(l1b[2]),  .a1(l1b[3]),  .y(l2b[1]));
        GL_MUX2 b6 (.s(ra2[2]), .a0(l2b[0]),  .a1(l2b[1]),  .y(rd2[b]));
    end endgenerate
endmodule
