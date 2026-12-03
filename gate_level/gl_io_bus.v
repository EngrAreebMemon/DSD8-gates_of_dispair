// gl_io_bus.v -- gate-level io_bus (same ports/parameters as rtl/io_bus.v; NN_ENABLE = 1)
// Address decoder from port bits, local output registers (LEDs, 7-seg value,
// 7-seg enable) as GL_DFFRE, AND-OR read-data and ready multiplexers.
module io_bus #(
    parameter NN_ENABLE = 1,
    parameter NN_POSTED = 0
) (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [7:0]  io_port,
    input  wire [7:0]  io_wdata,
    output wire [7:0]  io_rdata,
    input  wire        io_rd,
    input  wire        io_wr,
    output wire        io_ready,
    input  wire [7:0]  switches,
    input  wire [4:0]  buttons,
    output wire [7:0]  leds,
    output wire [7:0]  seg_value,
    output wire [7:0]  seg_enable,
    output wire [7:0]  periph_port,
    output wire [7:0]  periph_wdata,
    input  wire [7:0]  periph_rdata,
    output wire        periph_rd,
    output wire        periph_wr,
    input  wire        periph_ready
);
    wire [7:0] p, pn;
    assign p = io_port;
    genvar i;
    generate for (i = 0; i < 8; i = i + 1) begin : inv_
        not n (pn[i], p[i]);
    end endgenerate

    wire request;
    or  rq (request, io_rd, io_wr);

    // ---- address decoder ----
    wire nn_hit, is_local, is_periph, low4_0, is_sw, is_btn, is_led, is_seg_v, is_seg_e, hi_0x1, hi_0x0;
    and an (nn_hit,  pn[7], p[6], pn[5], p[4]);                 // 0x50-0x5F
    and al (is_local, pn[7], pn[6], pn[5]);                     // 0x00-0x1F
    wire nn_n, loc_n;
    not nl (loc_n, is_local); not nh (nn_n, nn_hit);
    and ap (is_periph, loc_n, nn_n);                            // 0x20+, not NN
    and h0 (hi_0x0, pn[7], pn[6], pn[5], pn[4]);                // upper nibble 0
    and h1 (hi_0x1, pn[7], pn[6], pn[5], p[4]);                 // upper nibble 1
    and l0 (low4_0, pn[3], pn[2], pn[1]);                       // xxxx000x
    and s0 (is_sw,    hi_0x0, low4_0, pn[0]);                   // 0x00
    and s1 (is_btn,   hi_0x0, low4_0, p[0]);                    // 0x01
    and s2 (is_led,   hi_0x0, pn[3], pn[2], p[1], pn[0]);       // 0x02
    and s3 (is_seg_v, hi_0x1, low4_0, pn[0]);                   // 0x10
    and s4 (is_seg_e, hi_0x1, low4_0, p[0]);                    // 0x11

    // ---- local registers ----
    wire loc_req, loc_wr, loc_rd, we_led, we_sv, we_se;
    and lr (loc_req, request, is_local);
    and lw (loc_wr, loc_req, io_wr);
    and ld (loc_rd, loc_req, io_rd);
    and wl (we_led, loc_wr, is_led);
    and wv (we_sv,  loc_wr, is_seg_v);
    and we (we_se,  loc_wr, is_seg_e);
    generate for (i = 0; i < 8; i = i + 1) begin : reg_
        GL_DFFRE f_led (.clk(clk), .rst_n(rst_n), .en(we_led), .d(io_wdata[i]), .q(leds[i]));
        GL_DFFRE f_sv  (.clk(clk), .rst_n(rst_n), .en(we_sv),  .d(io_wdata[i]), .q(seg_value[i]));
        GL_DFFRE f_se  (.clk(clk), .rst_n(rst_n), .en(we_se),  .d(io_wdata[i]), .q(seg_enable[i]));
    end endgenerate

    // ---- accelerator (kept at register-transfer level, see sheet 8) ----
    wire [7:0] nn_rdata;
    wire       nn_ready;
    nn_accel #(.POSTED(NN_POSTED)) nn (
        .clk(clk), .rst_n(rst_n),
        .io_port(io_port), .io_wdata(io_wdata), .io_rdata(nn_rdata),
        .io_rd(io_rd), .io_wr(io_wr), .io_ready(nn_ready)
    );

    // ---- peripheral strobes ----
    wire per_req;
    and pr (per_req, request, is_periph);
    and prd (periph_rd, per_req, io_rd);
    and pwr (periph_wr, per_req, io_wr);
    assign periph_port  = io_port;
    assign periph_wdata = io_wdata;

    // ---- read data: nn_hit ? nn : is_local ? local : periph (AND-OR) ----
    wire rd_sw, rd_btn;
    and q1 (rd_sw,  loc_rd, is_sw);
    and q2 (rd_btn, loc_rd, is_btn);
    generate for (i = 0; i < 8; i = i + 1) begin : rdat_
        wire t_nn, t_sw, t_bt, t_pe;
        and ga1 (t_nn, nn_hit, nn_rdata[i]);
        and ga2 (t_sw, rd_sw, switches[i]);
        if (i < 5) begin : b_ and a3 (t_bt, rd_btn, buttons[i]); end
        else       begin : z_ assign t_bt = 1'b0;                 end
        and ga4 (t_pe, is_periph, periph_rdata[i]);
        or  o1 (io_rdata[i], t_nn, t_sw, t_bt, t_pe);
    end endgenerate

    // ---- ready: !request ? 0 : nn_hit ? nn_ready : is_local ? 1 : periph_ready ----
    wire r_nn, r_pe, r_any;
    and y1 (r_nn, nn_hit, nn_ready);
    and y2 (r_pe, is_periph, periph_ready);
    or  y3 (r_any, r_nn, is_local, r_pe);
    and y4 (io_ready, request, r_any);
endmodule
