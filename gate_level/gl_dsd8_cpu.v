// gl_dsd8_cpu.v -- gate-level dsd8_cpu (same ports as rtl/dsd8_cpu.v, fix/review-bugs)
// Sub-blocks are the gate-level prog_counter, register_file, alu, flags_reg and
// control_unit; instr_decoder is pure wiring; instr_memory and data_memory are
// memory macros (RAM/ROM arrays). Everything in this file is gates + GL_DFF.
module dsd8_cpu (
    input  wire        clk,
    input  wire        rst_n,
    output wire [8:0]  imem_addr,
    input  wire [15:0] imem_data,
    output wire [7:0]  io_port,
    output wire [7:0]  io_wdata,
    input  wire [7:0]  io_rdata,
    output wire        io_rd,
    output wire        io_wr,
    input  wire        io_ready,
    output wire        halted,
    output wire        retire,
    output wire [8:0]  retire_pc,
    output wire [15:0] retire_ir,
    output wire        retire_rf_we,
    output wire [2:0]  retire_rf_addr,
    output wire [7:0]  retire_rf_data,
    output wire        retire_mem_we,
    output wire [7:0]  retire_mem_addr,
    output wire [7:0]  retire_mem_data,
    output wire [3:0]  retire_flags
);
    genvar i;
    wire [15:0] ir;
    wire [8:0]  ir_pc, pc, branch_addr;
    wire [3:0]  cur_opcode;
    wire [2:0]  cur_rd, cur_rs1, cur_rs2, dec_cond, rf_ra2;
    wire [7:0]  cur_port, dec_imm8, rd1, rd2, alu_result, dmem_raw, dmem_rdata;
    wire [8:0]  dec_addr9;
    wire        io_dir, pc_en, pc_load, flags_we, rf_we, mem_we;
    wire        ctrl_rf_we, ctrl_mem_we, ctrl_io_rd, ctrl_io_wr, ctrl_halted, ctrl_retire;
    wire [1:0]  wb_sel;
    wire [3:0]  alu_flags, flags_out;
    wire [7:0]  writeback_data;

    // ---- instruction register and its PC: load on a sequential fetch ----
    wire pcl_n, ir_load;
    not g_pln (pcl_n, pc_load);
    and g_irl (ir_load, pc_en, pcl_n);
    generate for (i = 0; i < 16; i = i + 1) begin : ir_
        GL_DFFRE f (.clk(clk), .rst_n(rst_n), .en(ir_load), .d(imem_data[i]), .q(ir[i]));
    end endgenerate
    generate for (i = 0; i < 9; i = i + 1) begin : irpc_
        GL_DFFRE f (.clk(clk), .rst_n(rst_n), .en(ir_load), .d(pc[i]), .q(ir_pc[i]));
    end endgenerate

    instr_decoder dec_inst (
        .instr(ir), .opcode(cur_opcode), .rd(cur_rd), .rs1(cur_rs1), .rs2(cur_rs2),
        .imm8(dec_imm8), .addr9(dec_addr9), .cond(dec_cond), .port(cur_port), .io_dir(io_dir));

    // ---- opcode-class gates used by the glue ----
    wire [3:0] on;
    not n0 (on[0], cur_opcode[0]); not n1 (on[1], cur_opcode[1]);
    not n2 (on[2], cur_opcode[2]); not n3 (on[3], cur_opcode[3]);
    wire is_st, is_io, is_out, is_sh, is_hlt, op9, opA, st_out;
    and k3 (is_st,  on[3], on[2], cur_opcode[1], cur_opcode[0]);                 // 3
    and kE (is_io,  cur_opcode[3], cur_opcode[2], cur_opcode[1], on[0]);         // E
    and kF (is_hlt, cur_opcode[3], cur_opcode[2], cur_opcode[1], cur_opcode[0]); // F
    and k9 (op9,    cur_opcode[3], on[2], on[1], cur_opcode[0]);                 // 9
    and kA (opA,    cur_opcode[3], on[2], cur_opcode[1], on[0]);                 // A
    or  ks (is_sh, op9, opA);
    and ko (is_out, is_io, io_dir);
    or  kd (st_out, is_st, is_out);

    // ---- read port 2 address: st|out ? rd : (shift ? 0 : rs2) ----
    wire sh_n;
    not g_shn (sh_n, is_sh);
    generate for (i = 0; i < 3; i = i + 1) begin : ra2_
        wire rs2_g;
        and   g (rs2_g, cur_rs2[i], sh_n);
        GL_MUX2 m (.s(st_out), .a0(rs2_g), .a1(cur_rd[i]), .y(rf_ra2[i]));
    end endgenerate

    // ---- branch address: HLT reloads its own address ----
    assign imem_addr = pc;
    generate for (i = 0; i < 9; i = i + 1) begin : ba_
        GL_MUX2 m (.s(is_hlt), .a0(dec_addr9[i]), .a1(ir_pc[i]), .y(branch_addr[i]));
    end endgenerate

    prog_counter pc_inst (.clk(clk), .rst_n(rst_n), .pc_en(pc_en), .pc_load(pc_load),
                          .branch_addr(branch_addr), .pc(pc));

    register_file rf_inst (.clk(clk), .rst_n(rst_n), .ra1(cur_rs1), .ra2(rf_ra2),
                           .rd1(rd1), .rd2(rd2), .we(rf_we), .wa(cur_rd), .wd(writeback_data));

    wire fz, fn_, fc, fv;
    alu alu_inst (.a(rd1), .b(rd2), .op(cur_opcode), .result(alu_result),
                  .flag_z(fz), .flag_n(fn_), .flag_c(fc), .flag_v(fv));
    assign alu_flags = {fz, fn_, fc, fv};

    flags_reg flags_inst (.clk(clk), .rst_n(rst_n), .flags_we(flags_we),
                          .flags_in(alu_flags), .flags_out(flags_out));

    // ---- data memory (256 x 8 RAM macro) + "written since reset" array ----
    data_memory dmem_inst (.clk(clk), .addr(rd1), .we(mem_we), .wdata(rd2), .rdata(dmem_raw));

    wire [7:0] an;
    generate for (i = 0; i < 8; i = i + 1) begin : an_
        not n (an[i], rd1[i]);
    end endgenerate
    wire [255:0] dmem_valid;
    generate for (i = 0; i < 256; i = i + 1) begin : vld_
        wire sel, set;
        and dcd (sel, i[7] ? rd1[7] : an[7], i[6] ? rd1[6] : an[6], i[5] ? rd1[5] : an[5],
                      i[4] ? rd1[4] : an[4], i[3] ? rd1[3] : an[3], i[2] ? rd1[2] : an[2],
                      i[1] ? rd1[1] : an[1], i[0] ? rd1[0] : an[0]);
        and st (set, sel, mem_we);
        wire nxt, dr;
        or  o (nxt, dmem_valid[i], set);          // once set, stays set until reset
        and r (dr, nxt, rst_n);
        GL_DFF f (.clk(clk), .d(dr), .q(dmem_valid[i]));
    end endgenerate
    // 256:1 multiplexer tree selects the valid bit of the addressed byte
    wire [510:0] vt;                              // heap-ordered tree, leaves 255..510
    generate for (i = 0; i < 256; i = i + 1) begin : vleaf_
        assign vt[255 + i] = dmem_valid[i];
    end endgenerate
    generate for (i = 254; i >= 0; i = i - 1) begin : vnode_
        // node i at depth d selects with address bit (7 - d)
        localparam integer D = (i >= 127) ? 7 : (i >= 63) ? 6 : (i >= 31) ? 5 : (i >= 15) ? 4 :
                               (i >= 7) ? 3 : (i >= 3) ? 2 : (i >= 1) ? 1 : 0;
        GL_MUX2 m (.s(rd1[7 - D]), .a0(vt[2*i + 1]), .a1(vt[2*i + 2]), .y(vt[i]));
    end endgenerate
    generate for (i = 0; i < 8; i = i + 1) begin : dm_
        and g (dmem_rdata[i], dmem_raw[i], vt[0]);
    end endgenerate

    control_unit ctrl_inst (
        .clk(clk), .rst_n(rst_n), .opcode(cur_opcode), .cond(dec_cond), .flags(flags_out),
        .io_ready(io_ready), .pc_en(pc_en), .pc_load(pc_load), .rf_we(ctrl_rf_we),
        .mem_we(ctrl_mem_we), .io_rd(ctrl_io_rd), .io_wr(ctrl_io_wr), .flags_we(flags_we),
        .wb_sel(wb_sel), .halted(ctrl_halted), .retire(ctrl_retire));

    // ---- IN / OUT qualification ----
    wire out_n, dir_n;
    not g_on (out_n, is_out);
    not g_dn (dir_n, io_dir);
    and g_rf (rf_we, ctrl_rf_we, out_n);
    and g_rd (io_rd, ctrl_io_rd, dir_n);
    and g_wr (io_wr, ctrl_io_wr, io_dir);
    assign mem_we = ctrl_mem_we;
    assign retire = ctrl_retire;
    assign halted = ctrl_halted;
    assign io_port  = cur_port;
    assign io_wdata = rd2;

    // ---- write-back 4:1 multiplexer: ALU, DMEM, imm8, io_rdata ----
    wire [1:0] wn;
    not w0 (wn[0], wb_sel[0]); not w1 (wn[1], wb_sel[1]);
    wire s_alu, s_mem, s_imm, s_io;
    and ws0 (s_alu, wn[1], wn[0]);
    and ws1 (s_mem, wn[1], wb_sel[0]);
    and ws2 (s_imm, wb_sel[1], wn[0]);
    and ws3 (s_io,  wb_sel[1], wb_sel[0]);
    generate for (i = 0; i < 8; i = i + 1) begin : wb_
        wire t0, t1, t2, t3;
        and ga0 (t0, s_alu, alu_result[i]);
        and ga1 (t1, s_mem, dmem_rdata[i]);
        and ga2 (t2, s_imm, dec_imm8[i]);
        and ga3 (t3, s_io,  io_rdata[i]);
        or  o  (writeback_data[i], t0, t1, t2, t3);
    end endgenerate

    // ---- retire trace outputs (fields zeroed when not written, R23) ----
    assign retire_pc = ir_pc;
    assign retire_ir = ir;
    assign retire_rf_we  = rf_we;
    assign retire_mem_we = mem_we;
    generate for (i = 0; i < 3; i = i + 1) begin : rta_
        and g (retire_rf_addr[i], rf_we, cur_rd[i]);
    end endgenerate
    generate for (i = 0; i < 8; i = i + 1) begin : rtd_
        and g1 (retire_rf_data[i],  rf_we,  writeback_data[i]);
        and g2 (retire_mem_addr[i], mem_we, rd1[i]);
        and g3 (retire_mem_data[i], mem_we, rd2[i]);
    end endgenerate
    generate for (i = 0; i < 4; i = i + 1) begin : rtf_
        GL_MUX2 m (.s(flags_we), .a0(flags_out[i]), .a1(alu_flags[i]), .y(retire_flags[i]));
    end endgenerate
endmodule
