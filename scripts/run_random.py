#!/usr/bin/env python3
"""
run_random.py -- random-program differential test of the DSD-8 RTL.

Generates COUNT random programs that are guaranteed to terminate (only
forward branches, plus counted loops with a bounded trip count), runs each
on the reference simulator and on the RTL inside the unmodified conformance
harness (tb/tb_dsd8.v), and compares the two traces line by line.

The generator knows nothing about the RTL. Programs exercise:
  * every instruction class with random registers and values,
  * forward Bcc/JMP over random distances and counted loops,
  * LD/ST anywhere in the 256-byte data memory,
  * IN/OUT to local ports, unmapped ports, UART ports and SLOW_ECHO
    (random 0-7 wait cycles),
  * random traffic to the NN accelerator (ports 0x50-0x5F, with and
    without the 0xA5 unlock).
The timer (0x30/0x31) is left out on purpose: its value depends on the
clock cycle, which the instruction-level reference model does not have.

Usage:
    python3 scripts/run_random.py                 # 2000 programs, seed 1
    python3 scripts/run_random.py --count 200 --seed 7
"""
import argparse
import pathlib
import random
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
BUILD = ROOT / "build" / "random"
RTL_SOURCES = [
    "dsd8_cpu.v", "prog_counter.v", "instr_memory.v", "instr_decoder.v",
    "register_file.v", "alu.v", "flags_reg.v", "data_memory.v",
    "control_unit.v", "io_bus.v",
    "nn_accel.v", "nn_mac_pipe.v", "nn_act.v", "nn_lut_rom.v",
]

ALU3 = ["ADD", "SUB", "AND", "OR", "XOR"]
BRANCHES = ["BEQ", "BNE", "BCS", "BCC", "BMI", "BPL", "BVS", "BVC"]
OUT_PORTS = [0x02, 0x10, 0x11, 0x20, 0x40, 0x77, 0xC3]
IN_PORTS = [0x00, 0x01, 0x21, 0x22, 0x40, 0x99, 0xFF]
NN_OUT = [0x50, 0x51, 0x52, 0x56, 0x58, 0x5A]
NN_IN = [0x53, 0x54, 0x55, 0x57, 0x59, 0x5B, 0x5C, 0x5D, 0x5F]


def gen_program(rng):
    lines = []
    uid = [0]

    def label():
        uid[0] += 1
        return f"L{uid[0]}"

    def r(lo=0, hi=7):
        return f"R{rng.randint(lo, hi)}"

    def simple(hi=7):
        """One non-branching instruction writing only R0..R<hi>."""
        k = rng.random()
        if k < 0.30:
            return f"{rng.choice(ALU3)} {r(0, hi)}, {r()}, {r()}"
        if k < 0.40:
            return f"{rng.choice(['SHL', 'SHR'])} {r(0, hi)}, {r()}"
        if k < 0.50:
            return f"CMP {r()}, {r()}"
        if k < 0.62:
            return f"LDI {r(0, hi)}, {rng.randint(0, 255)}"
        if k < 0.72:
            return f"LD {r(0, hi)}, [{r()}]"
        if k < 0.82:
            return f"ST [{r()}], {r()}"
        if k < 0.88:
            return f"OUT {rng.choice(OUT_PORTS)}, {r()}"
        if k < 0.94:
            return f"IN {r(0, hi)}, {rng.choice(IN_PORTS)}"
        if k < 0.97:
            return f"OUT {rng.choice(NN_OUT)}, {r()}"
        if k < 0.99:
            return f"IN {r(0, hi)}, {rng.choice(NN_IN)}"
        return "NOP"

    for i in range(8):
        lines.append(f"LDI R{i}, {rng.randint(0, 255)}")
    if rng.random() < 0.5:
        lines += ["LDI R0, 0xA5", "OUT 0x5F, R0"]       # unlock the accelerator

    n = rng.randint(20, 90)
    while n > 0:
        k = rng.random()
        if k < 0.12:                                     # forward branch
            tgt = label()
            lines.append(f"{rng.choice(BRANCHES)} {tgt}")
            for _ in range(rng.randint(0, 5)):
                lines.append(simple())
            lines.append(f"{tgt}: NOP")
            n -= 3
        elif k < 0.15:                                   # forward jump
            tgt = label()
            lines.append(f"JMP {tgt}")
            for _ in range(rng.randint(0, 3)):
                lines.append(simple())                   # never retired
            lines.append(f"{tgt}: NOP")
            n -= 2
        elif k < 0.20:                                   # counted loop on R6/R7
            top = label()
            lines += [f"LDI R6, {rng.randint(1, 12)}", "LDI R7, 1", f"{top}: NOP"]
            for _ in range(rng.randint(1, 5)):
                lines.append(simple(hi=5))               # loop body keeps R6, R7
            lines += ["SUB R6, R6, R7", f"BNE {top}"]
            n -= 6
        else:
            lines.append(simple())
            n -= 1
    lines.append("HLT")
    return "\n".join(f"        {ln}" if ":" not in ln else ln for ln in lines) + "\n"


def run(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, **kw)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[1])
    ap.add_argument("--count", type=int, default=2000)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--keep", action="store_true", help="keep passing programs in build/random")
    args = ap.parse_args()

    for tool in ("iverilog", "vvp"):
        if shutil.which(tool) is None:
            sys.exit(f"error: '{tool}' not on PATH (install Icarus Verilog)")

    BUILD.mkdir(parents=True, exist_ok=True)
    vvp = BUILD / "tb_dsd8.vvp"
    srcs = [str(ROOT / "rtl" / f) for f in RTL_SOURCES] + \
           [str(ROOT / "sim" / "peripherals.v"), str(ROOT / "tb" / "tb_dsd8.v")]
    r = run(["iverilog", "-g2005", "-o", str(vvp), '-Ptb_dsd8.TRACE_FILE="dut.trace"'] + srcs)
    if r.returncode != 0:
        sys.exit(f"iverilog failed:\n{r.stdout}{r.stderr}")

    rng = random.Random(args.seed)
    fails, instrs = [], 0
    for i in range(args.count):
        work = BUILD / f"p{i:04d}"
        work.mkdir(exist_ok=True)
        (work / "p.asm").write_text(gen_program(rng))
        r = run([sys.executable, str(ROOT / "tools" / "dsd8asm.py"), "p.asm", "-o", "p.hex"], cwd=work)
        if r.returncode != 0:
            fails.append(f"p{i:04d}: assembler: {r.stdout}{r.stderr}")
            continue
        r = run([sys.executable, str(ROOT / "tools" / "dsd8sim_nn.py"), "p.hex", "--trace", "gold.trace"], cwd=work)
        if r.returncode != 0:
            fails.append(f"p{i:04d}: reference model: {r.stderr}")
            continue
        run(["vvp", "-n", str(vvp), f"+IMEM={(work / 'p.hex').as_posix()}"], cwd=work)
        gold = (work / "gold.trace").read_text().split()
        dut = (work / "dut.trace").read_text().split() if (work / "dut.trace").exists() else []
        gold_l = (work / "gold.trace").read_text().splitlines()
        dut_l = (work / "dut.trace").read_text().splitlines() if (work / "dut.trace").exists() else []
        if gold != dut:
            first = next((k for k, (a, b) in enumerate(zip(gold_l, dut_l)) if a != b), min(len(gold_l), len(dut_l)))
            fails.append(f"p{i:04d}: first difference at trace line {first + 1}")
            continue
        instrs += len(gold_l)
        if not args.keep:
            shutil.rmtree(work)
        if (i + 1) % 100 == 0:
            print(f"  {i + 1} programs, {len(fails)} mismatches", flush=True)

    print(f"\nrandom programs: {args.count - len(fails)} / {args.count} traces identical "
          f"(seed {args.seed}, {instrs} instructions retired)")
    for f in fails[:20]:
        print("  " + f)
    sys.exit(0 if not fails else 1)


if __name__ == "__main__":
    main()
