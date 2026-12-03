#!/usr/bin/env python3
"""Run DSD-8 programs on the GATE-LEVEL netlist inside the unmodified
conformance harness tb/tb_dsd8.v and compare each trace with the golden model.
Usage: python3 gate_level/run_gl_conformance.py [asm files...]
(default: tests/conformance/*.asm)"""
import subprocess, sys, pathlib, tempfile
ROOT = pathlib.Path(__file__).resolve().parent.parent
GL = sorted((ROOT / "gate_level").glob("gl_*.v"))
KEEP = ["instr_decoder", "instr_memory", "data_memory", "nn_accel", "nn_mac_pipe", "nn_act", "nn_lut_rom"]
SRC = [str(p) for p in GL] + [str(ROOT / "rtl" / f"{m}.v") for m in KEEP] + \
      [str(ROOT / "sim/peripherals.v"), str(ROOT / "tb/tb_dsd8.v")]
tests = [pathlib.Path(a) for a in sys.argv[1:]] or sorted((ROOT / "tests/conformance").glob("*.asm"))
work = pathlib.Path(tempfile.mkdtemp(prefix="gl_conf_"))
vvp = work / "tb.vvp"
subprocess.run(["iverilog", "-g2005", "-s", "tb_dsd8", "-o", str(vvp), '-Ptb_dsd8.TRACE_FILE="dut.trace"'] + SRC, check=True)
ok = 0
for t in tests:
    d = work / t.stem; d.mkdir()
    subprocess.run([sys.executable, str(ROOT / "tools/dsd8asm.py"), str(t), "-o", "p.hex"], cwd=d, check=True, capture_output=True)
    subprocess.run([sys.executable, str(ROOT / "tools/dsd8sim.py"), "p.hex", "--trace", "gold.trace"], cwd=d, check=True, capture_output=True)
    subprocess.run(["vvp", "-n", str(vvp), f"+IMEM={d}/p.hex"], cwd=d, capture_output=True)
    g = [x.upper() for x in (d / "gold.trace").read_text().split("\n") if x.strip()]
    r = [x.upper() for x in (d / "dut.trace").read_text().split("\n") if x.strip()]
    same = g == r
    ok += same
    print(f"{'PASS' if same else 'FAIL'}  {t.name}  ({len(r)} instructions)")
print(f"gate-level conformance: {ok} / {len(tests)} passed")
sys.exit(0 if ok == len(tests) else 1)
