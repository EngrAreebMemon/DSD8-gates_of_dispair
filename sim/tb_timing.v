`timescale 1ns/1ps
// tb_timing.v -- cycle-counting bench (not the conformance harness).
// Runs a program (+IMEM=<hex>) on dsd8_cpu + instr_memory + io_bus + the
// reference peripherals, counts clock cycles from reset release until
// `halted`, and prints "cycles <n> retired <m>". With +VCD=<file> it also
// dumps the signals used by the README timing diagrams, the GTKWave view
// (sim/dsd8_timing.gtkw) and the clock-cycle animation.
module tb_timing;
    reg clk = 0, rst_n = 0;
    reg [7:0] switches = 8'h00;
    reg [4:0] buttons = 5'h00;
    wire [8:0] imem_addr; wire [15:0] imem_data;
    wire [7:0] io_port, io_wdata, io_rdata; wire io_rd, io_wr, io_ready;
    wire [7:0] leds, seg_value, seg_enable;
    wire [7:0] periph_port, periph_wdata, periph_rdata; wire periph_rd, periph_wr, periph_ready;
    wire halted, retire, retire_rf_we, retire_mem_we;
    wire [8:0] retire_pc; wire [15:0] retire_ir;
    wire [2:0] retire_rf_addr; wire [7:0] retire_rf_data, retire_mem_addr, retire_mem_data;
    wire [3:0] retire_flags;
    integer cycles = 0, retired = 0;
    reg [1023:0] vcd;

    always #5 clk = ~clk;

    dsd8_cpu cpu (.clk(clk), .rst_n(rst_n), .imem_addr(imem_addr), .imem_data(imem_data),
        .io_port(io_port), .io_wdata(io_wdata), .io_rdata(io_rdata), .io_rd(io_rd), .io_wr(io_wr),
        .io_ready(io_ready), .halted(halted), .retire(retire), .retire_pc(retire_pc),
        .retire_ir(retire_ir), .retire_rf_we(retire_rf_we), .retire_rf_addr(retire_rf_addr),
        .retire_rf_data(retire_rf_data), .retire_mem_we(retire_mem_we),
        .retire_mem_addr(retire_mem_addr), .retire_mem_data(retire_mem_data),
        .retire_flags(retire_flags));
    instr_memory imem (.clk(clk), .addr(imem_addr), .data(imem_data));
    io_bus iobus (.clk(clk), .rst_n(rst_n), .io_port(io_port), .io_wdata(io_wdata),
        .io_rdata(io_rdata), .io_rd(io_rd), .io_wr(io_wr), .io_ready(io_ready),
        .switches(switches), .buttons(buttons), .leds(leds), .seg_value(seg_value),
        .seg_enable(seg_enable), .periph_port(periph_port), .periph_wdata(periph_wdata),
        .periph_rdata(periph_rdata), .periph_rd(periph_rd), .periph_wr(periph_wr),
        .periph_ready(periph_ready));
    dsd8_ref_peripherals periphs (.clk(clk), .rst_n(rst_n), .periph_port(periph_port),
        .periph_wdata(periph_wdata), .periph_rdata(periph_rdata), .periph_rd(periph_rd),
        .periph_wr(periph_wr), .periph_ready(periph_ready));

    // readable aliases for the waveform viewer
    wire [3:0]  state    = cpu.ctrl_inst.state;
    wire [8:0]  pc       = cpu.pc;
    wire [15:0] ir       = cpu.ir;
    wire        pc_en    = cpu.pc_en;
    wire        pc_load  = cpu.pc_load;
    wire        rf_we    = cpu.rf_we;
    wire        flags_we = cpu.flags_we;
    wire        mem_we   = cpu.mem_we;
    wire [1:0]  wb_sel   = cpu.wb_sel;
    wire [7:0]  alu_result = cpu.alu_result;
    wire [7:0]  wb_data  = cpu.writeback_data;
    wire [3:0]  flags    = cpu.flags_out;
    wire [7:0]  dmem_addr  = cpu.dmem_addr;
    wire [7:0]  dmem_wdata = cpu.dmem_wdata;
    wire [7:0]  dmem_rdata = cpu.dmem_rdata;
    wire [7:0]  r1 = cpu.rf_inst.regs[1], r2 = cpu.rf_inst.regs[2], r3 = cpu.rf_inst.regs[3];
    wire [7:0]  r4 = cpu.rf_inst.regs[4], r5 = cpu.rf_inst.regs[5], r6 = cpu.rf_inst.regs[6];

    initial begin
        if ($value$plusargs("VCD=%s", vcd)) begin
            $dumpfile(vcd);
            $dumpvars(1, tb_timing);
        end
        repeat (2) @(posedge clk);
        #1 rst_n = 1;
        while (!halted && cycles < 100000) begin
            @(posedge clk); #1;
            cycles = cycles + 1;
        end
        repeat (3) @(posedge clk);
        $display("cycles %0d retired %0d", cycles, retired);
        $finish;
    end
    always @(posedge clk) if (rst_n && retire) retired = retired + 1;
endmodule
