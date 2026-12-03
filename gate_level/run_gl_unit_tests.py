#!/usr/bin/env python3
"""Run every self-checking unit testbench in tb/ with the gate-level modules
(gate_level/gl_*.v) replacing their RTL versions."""
import subprocess, pathlib, re, sys, tempfile
ROOT = pathlib.Path(__file__).resolve().parent.parent
GL = sorted((ROOT / "gate_level").glob("gl_*.v"))
replaced = set()
for f in GL:
    replaced |= set(re.findall(r"^module\s+(\w+)", f.read_text(), re.M))
rtl = [p for p in sorted((ROOT / "rtl").glob("*.v"))
       if not (set(re.findall(r"^module\s+(\w+)", p.read_text(), re.M)) & replaced)]
work = pathlib.Path(tempfile.mkdtemp(prefix="gl_unit_"))
tbs = [t for t in sorted((ROOT / "tb").glob("tb_*.v")) if t.name != "tb_dsd8.v"]
ok = 0
for tb in tbs:
    top = re.search(r"^module\s+(\w+)", tb.read_text(), re.M).group(1)
    vvp = work / f"{top}.vvp"
    c = subprocess.run(["iverilog", "-g2005", "-s", top, "-o", str(vvp)] + [str(x) for x in GL + rtl] + [str(tb)],
                       capture_output=True, text=True, cwd=ROOT)
    out = c.stdout + c.stderr
    if c.returncode == 0:
        out = subprocess.run(["vvp", "-n", str(vvp)], capture_output=True, text=True, cwd=ROOT).stdout
    passed = "TESTBENCH: PASS" in out
    ok += passed
    print(f"{'PASS' if passed else 'FAIL'}  {tb.name}" + ("" if passed else "\n" + out[-600:]))
print(f"gate-level unit tests: {ok} / {len(tbs)} passed  (modules replaced: {', '.join(sorted(replaced - {'GL_DFF','GL_MUX2','GL_DFFRE','GL_HA','GL_FA'}))})")
sys.exit(0 if ok == len(tbs) else 1)
