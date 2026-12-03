// gl_flags_reg.v -- gate-level flags_reg: four GL_DFFRE {Z,N,C,V}
module flags_reg (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       flags_we,
    input  wire [3:0] flags_in,
    output wire [3:0] flags_out
);
    genvar i;
    generate for (i = 0; i < 4; i = i + 1) begin : f_
        GL_DFFRE ff (.clk(clk), .rst_n(rst_n), .en(flags_we), .d(flags_in[i]), .q(flags_out[i]));
    end endgenerate
endmodule
