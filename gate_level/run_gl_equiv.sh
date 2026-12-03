#!/bin/sh
# Exhaustive ALU + 2M-cycle control-unit lock-step equivalence (gate level vs RTL).
# Run from the repository root:  sh gate_level/run_gl_equiv.sh
set -e
W=$(mktemp -d)
sed 's/^module alu\b/module alu_ref/' rtl/alu.v > "$W/alu_ref.v"
sed 's/^module control_unit\b/module control_unit_ref/' rtl/control_unit.v > "$W/cu_ref.v"
iverilog -g2005 -s tb_equiv -o "$W/eq.vvp" gate_level/gl_cells.v gate_level/gl_alu.v \
    gate_level/gl_control_unit.v "$W/alu_ref.v" "$W/cu_ref.v" gate_level/tb_equiv.v
vvp -n "$W/eq.vvp"
rm -rf "$W"
