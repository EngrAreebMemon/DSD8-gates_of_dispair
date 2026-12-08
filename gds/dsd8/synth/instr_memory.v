// instr_memory.v -- 512 x 16 read-only memory, loaded by $readmemh
// Owner: member A
// Spec: Section 5.4. Port list is FROZEN.
//
// Synthesis build: uses `ifdef SYNTHESIS` to gate out the simulation-only
// $value$plusargs construct.  Simulation build: keeps runtime +IMEM= override.
module instr_memory #(
    parameter IMAGE = "program.hex"
) (
    input  wire       clk,
    input  wire [8:0] addr,
    output wire [15:0] data
);

    reg [15:0] mem [0:511];

    initial begin
`ifdef SYNTHESIS
        // Synthesis: constant filename only — $value$plusargs is not synthesizable.
        $readmemh(IMAGE, mem);
`else
        // Simulation: allow runtime image override via +IMEM=<file>.
        reg [8191:0] image_path;
        image_path = IMAGE;
        if (!$value$plusargs("IMEM=%s", image_path))
            image_path = image_path;
        $readmemh(image_path, mem);
`endif
    end

    assign data = mem[addr];

    wire unused_clk = clk;

endmodule
