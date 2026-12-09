#!/usr/bin/env bash
# Run the run-time input demo: switches/buttons -> IN -> LEDs and 7-seg.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/input_demo
${PYTHON:-python3} tools/dsd8asm.py sim/input_demo.asm -o build/input_demo/input_demo.hex
iverilog -g2005 -s tb_input_demo -o build/input_demo/input_demo.vvp rtl/*.v sim/tb_input_demo.v
vvp -n build/input_demo/input_demo.vvp | grep -v -i "readmemh"
echo "Waveform: gtkwave build/input_demo/input_demo.vcd"
