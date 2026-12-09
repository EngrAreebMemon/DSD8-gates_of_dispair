// instr_memory.v -- 512 x 16 read-only memory, loaded from a hex image
// Owner: member A (Areeb)
// Spec: Section 5.4. Port list is FROZEN.
//
// The program image is chosen in one of two ways:
//   * simulation: the IMAGE parameter, overridden at run time by the
//     +IMEM=<file> plusarg (one compiled testbench, many programs);
//   * synthesis:  `define SYNTHESIS (Yosys/Vivado set it) and the image is
//     read with a plain $readmemh(IMAGE, mem), which every FPGA flow maps
//     to an initialised ROM. $value$plusargs is not synthesisable (fix R1).
// Unfilled words read as 16'h0000 (NOP), never X.

module instr_memory #(
    parameter IMAGE = "program.hex"
) (
    input  wire        clk,
    input  wire [8:0]  addr,
    output wire [15:0] data
);

    reg [15:0] mem [0:511];
    integer i;

`ifdef SYNTHESIS
    initial begin
        for (i = 0; i < 512; i = i + 1)
            mem[i] = 16'h0000;
        $readmemh(IMAGE, mem);
    end
`else
    reg [8191:0] image_path;

    initial begin
        for (i = 0; i < 512; i = i + 1)
            mem[i] = 16'h0000;
        // verilator lint_off WIDTH
        image_path = IMAGE;
        // verilator lint_on WIDTH
        if (!$value$plusargs("IMEM=%s", image_path))
            image_path = image_path;
        $readmemh(image_path, mem);
    end
`endif

    assign data = mem[addr];

    // combinational ROM: the clock is part of the frozen port list only
    wire unused_clk = clk;

endmodule
