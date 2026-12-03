// gl_prog_counter.v -- gate-level prog_counter (same ports as rtl/prog_counter.v)
// 9 x GL_DFFRE; incrementer = chain of half adders with carry-in 1;
// next = pc_load ? branch_addr : pc + 1.
module prog_counter (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       pc_en,
    input  wire       pc_load,
    input  wire [8:0] branch_addr,
    output wire [8:0] pc
);
    wire [9:0] c;          // carry chain, c[0] = 1
    wire [8:0] inc, nxt;
    assign c[0] = 1'b1;
    genvar i;
    generate for (i = 0; i < 9; i = i + 1) begin : bit_
        GL_HA     ha  (.a(pc[i]), .b(c[i]), .s(inc[i]), .co(c[i+1]));
        GL_MUX2   ld  (.s(pc_load), .a0(inc[i]), .a1(branch_addr[i]), .y(nxt[i]));
        GL_DFFRE  ff  (.clk(clk), .rst_n(rst_n), .en(pc_en), .d(nxt[i]), .q(pc[i]));
    end endgenerate
endmodule
