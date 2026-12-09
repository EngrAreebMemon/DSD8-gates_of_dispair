#!/usr/bin/env python3
"""
make_figures.py -- regenerate the README figures from real RTL simulations.

Nothing here is hand-drawn: every waveform, cycle count and animation frame
comes from Icarus Verilog runs of the RTL in rtl/.

  doc/images/wave_overview.png   whole timing_demo program, state by state
  doc/images/wave_alu.png        LDI, ADD, CMP
  doc/images/wave_branch.png     BEQ taken, BNE not taken
  doc/images/wave_mem.png        ST then LD
  doc/images/wave_io.png         OUT / IN with SLOW_ECHO wait states
  doc/images/wave_jmp.png        JMP and HLT
  doc/images/wave_input.png      live switches -> IN -> LEDs (input demo)
  doc/images/cpi_class.png       cycles per instruction class (measured)
  doc/images/cpi_programs.png    measured CPI of all conformance programs
  doc/images/cpu_animation.gif   clock-cycle animation of the datapath
  doc/images/baseline_addon.png  baseline DSD-8 vs the NN accelerator add-on
  build/figures/cpi.md           the measured CPI table used in the README

Usage:  python3 scripts/make_figures.py
Needs:  iverilog/vvp, numpy, matplotlib, pillow.
"""
import io
import pathlib
import re
import subprocess
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyBboxPatch, Polygon, Rectangle
from PIL import Image

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "doc" / "images"
BUILD = ROOT / "build" / "figures"
BASE_RTL = ["dsd8_cpu", "prog_counter", "instr_memory", "instr_decoder", "register_file",
            "alu", "flags_reg", "data_memory", "control_unit", "io_bus",
            "nn_accel", "nn_mac_pipe", "nn_act", "nn_lut_rom"]

STATE_NAME = {0: "F", 1: "D", 2: "E", 3: "M", 4: "W", 5: "H"}
STATE_LONG = {0: "FETCH", 1: "DECODE", 2: "EXECUTE", 3: "MEM_IO", 4: "WRITEBACK", 5: "HALTED"}
STATE_COLOR = {0: "#cfe2ff", 1: "#e2d9f3", 2: "#d1e7dd", 3: "#fff3cd", 4: "#f8d7da", 5: "#dee2e6"}
INK = "#1f2937"
RETIRE = "#d62728"
BLUE = "#1f5fbf"


def sh(cmd, cwd=ROOT):
    r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit(f"command failed: {' '.join(map(str, cmd))}\n{r.stdout}{r.stderr}")
    return r.stdout


# ------------------------------------------------------------------ VCD
def parse_vcd(path):
    """Return {name: [(time, value_int_or_None)]} for top-scope signals."""
    ids, sigs, t = {}, {}, 0
    depth = 0
    with open(path) as f:
        for line in f:
            tok = line.split()
            if not tok:
                continue
            if tok[0] == "$scope":
                depth += 1
            elif tok[0] == "$upscope":
                depth -= 1
            elif tok[0] == "$var":
                name = tok[4]
                if depth == 1 and name not in sigs:
                    ids.setdefault(tok[3], []).append(name)
                    sigs[name] = []
            elif tok[0].startswith("#"):
                t = int(tok[0][1:])
            elif tok[0][0] in "01xzXZ" and len(tok) == 1:
                v, i = tok[0][0], tok[0][1:]
                for n in ids.get(i, []):
                    sigs[n].append((t, int(v) if v in "01" else None))
            elif tok[0][0] in "bB":
                bits, i = tok[0][1:], tok[1]
                val = None if re.search("[xXzZ]", bits) else int(bits, 2)
                for n in ids.get(i, []):
                    sigs[n].append((t, val))
    return sigs


def value_at(changes, t):
    v = None
    for tt, vv in changes:
        if tt > t:
            break
        v = vv
    return v


def sample(sigs, names, times):
    return {n: [value_at(sigs[n], t) for t in times] for n in names}


# ---------------------------------------------------------- disassembly
def disasm(w):
    if w is None:
        return "?"
    op, rd, rs1, rs2 = w >> 12, (w >> 9) & 7, (w >> 6) & 7, (w >> 3) & 7
    imm, a9, port, d = w & 0xFF, w & 0x1FF, w & 0xFF, (w >> 8) & 1
    alu = {4: "ADD", 5: "SUB", 6: "AND", 7: "OR", 8: "XOR"}
    br = ["BEQ", "BNE", "BCS", "BCC", "BMI", "BPL", "BVS", "BVC"]
    if op == 0: return "NOP"
    if op == 1: return f"LDI R{rd},0x{imm:02X}"
    if op == 2: return f"LD R{rd},[R{rs1}]"
    if op == 3: return f"ST [R{rs1}],R{rd}"
    if op in alu: return f"{alu[op]} R{rd},R{rs1},R{rs2}"
    if op == 9: return f"SHL R{rd},R{rs1}"
    if op == 10: return f"SHR R{rd},R{rs1}"
    if op == 11: return f"CMP R{rs1},R{rs2}"
    if op == 12: return f"JMP 0x{a9:03X}"
    if op == 13: return f"{br[rd]} 0x{a9:03X}"
    if op == 14: return f"OUT 0x{port:02X},R{rd}" if d else f"IN R{rd},0x{port:02X}"
    return "HLT"


# ------------------------------------------------------- simulations
def run_timing(asm, vcd=None):
    BUILD.mkdir(parents=True, exist_ok=True)
    hexf = BUILD / (asm.stem + ".hex")
    sh([sys.executable, str(ROOT / "tools/dsd8asm.py"), str(asm), "-o", str(hexf)])
    vvp = BUILD / "tb_timing.vvp"
    if not vvp.exists():
        srcs = [str(ROOT / "rtl" / f"{m}.v") for m in BASE_RTL]
        sh(["iverilog", "-g2005", "-s", "tb_timing", "-o", str(vvp)] + srcs +
           [str(ROOT / "sim/peripherals.v"), str(ROOT / "sim/tb_timing.v")])
    args = ["vvp", "-n", str(vvp), f"+IMEM={hexf.as_posix()}"]
    if vcd:
        args.append(f"+VCD={vcd.as_posix()}")
    out = sh(args)
    m = re.search(r"cycles (\d+) retired (\d+)", out)
    return int(m.group(1)), int(m.group(2))


def cycles_of(sigs):
    """Sample each clock cycle in the middle (falling edge) after reset."""
    rst = sigs["rst_n"]
    t0 = next(t for t, v in rst if v == 1)
    end = max(t for ch in sigs.values() for t, _ in ch)
    falls = [t for t, v in sigs["clk"] if v == 0 and t > t0]
    period = falls[1] - falls[0]          # VCD time units per clock
    return list(range(falls[0], end + 1, period))


# ------------------------------------------------------- waveform plot
def draw_waves(path, sigs, times, c0, c1, rows, title, notes=None):
    """rows: list of (label, signal, kind) kind in {'clk','bit','bus','state'}."""
    idx = list(range(c0, c1 + 1))
    data = sample(sigs, [r[1] for r in rows if r[2] != "clk"] + ["state", "ir", "retire"],
                  [times[i] for i in idx])
    n = len(idx)
    h = 0.42 * len(rows) + 1.6
    fig, ax = plt.subplots(figsize=(max(8.5, 0.42 * n + 2.4), h), dpi=130)
    ax.set_xlim(-2.6, n + 0.1)
    ax.set_ylim(-len(rows) - (1.1 if notes else 0.5), 2.3)
    ax.axis("off")
    # cycle numbers and instruction brackets
    for k, c in enumerate(idx):
        ax.text(k + 0.5, 1.75, str(c + 1), ha="center", va="center", fontsize=7, color="#6b7280")
        ax.axvline(k, color="#e5e7eb", lw=0.6, zorder=0)
    ax.axvline(n, color="#e5e7eb", lw=0.6, zorder=0)
    ax.text(-2.5, 1.75, "cycle", fontsize=8, color="#6b7280", va="center")
    # instruction spans: from a FETCH cycle to the next FETCH
    st = data["state"]
    starts = [k for k in range(n) if st[k] == 0] + [n]
    for a, b in zip(starts, starts[1:]):
        if b - a < 1:
            continue
        w = data["ir"][min(a + 1, n - 1)]
        ax.add_patch(Rectangle((a + 0.06, 0.95), b - a - 0.12, 0.5, fc="#f3f4f6", ec="#9ca3af", lw=0.6))
        ax.text((a + b) / 2, 1.2, disasm(w), ha="center", va="center", fontsize=7.2, color=INK,
                family="monospace")
    if st[0] != 0 and starts[0] > 0:
        ax.text(starts[0] / 2, 1.2, "...", ha="center", va="center", fontsize=8)
    for r, (label, name, kind) in enumerate(rows):
        y = -r - 0.5
        ax.text(-2.5, y, label, va="center", fontsize=8.5, color=INK, family="monospace")
        if kind == "clk":
            xs, ys = [], []
            for k in range(n):
                xs += [k, k, k + 0.5, k + 0.5]
                ys += [y - 0.3, y + 0.3, y + 0.3, y - 0.3]
            xs.append(n); ys.append(y - 0.3)
            ax.plot(xs, ys, color=INK, lw=1)
            continue
        vals = data[name]
        if kind == "state":
            for k, v in enumerate(vals):
                ax.add_patch(Rectangle((k + 0.04, y - 0.3), 0.92, 0.6, fc=STATE_COLOR.get(v, "white"),
                                       ec="#9ca3af", lw=0.5))
                ax.text(k + 0.5, y, STATE_NAME.get(v, "?"), ha="center", va="center", fontsize=8,
                        weight="bold", color=INK)
        elif kind == "bit":
            color = RETIRE if name == "retire" else BLUE
            xs, ys = [0], [y - 0.3 + 0.6 * (vals[0] or 0)]
            for k, v in enumerate(vals):
                yy = y - 0.3 + 0.6 * (v or 0)
                xs += [k, k + 1]; ys += [yy, yy]
                if v:
                    ax.add_patch(Rectangle((k, y - 0.3), 1, 0.6, fc=color, alpha=0.12, lw=0))
            ax.plot(xs, ys, color=color, lw=1.3)
        else:
            k = 0
            while k < n:
                j = k
                while j + 1 < n and vals[j + 1] == vals[k]:
                    j += 1
                x0, x1 = k + 0.04, j + 1 - 0.04
                e = 0.12
                ax.add_patch(Polygon([(x0, y), (x0 + e, y + 0.3), (x1 - e, y + 0.3), (x1, y),
                                      (x1 - e, y - 0.3), (x0 + e, y - 0.3)],
                                     closed=True, fc="#fffbeb", ec="#b45309", lw=0.8))
                v = vals[k]
                txt = "x" if v is None else (f"{v:03X}" if name == "pc" else
                                             f"{v:04X}" if name == "ir" else
                                             f"{v:04b}" if name == "flags" else
                                             f"{v:X}" if name == "wb_sel" else f"{v:02X}")
                if x1 - x0 > 0.55:
                    ax.text((x0 + x1) / 2, y, txt, ha="center", va="center", fontsize=7,
                            family="monospace", color="#78350f")
                k = j + 1
    ax.text(-2.5, 2.15, title, fontsize=10.5, weight="bold", color=INK, va="center")
    legend = "states: F fetch  D decode  E execute  M mem/io  W writeback  H halted    red = retire"
    ax.text(-2.5, -len(rows) - 0.05, legend, fontsize=7, color="#6b7280", va="top")
    if notes:
        ax.text(-2.5, -len(rows) - 0.45, notes, fontsize=7.5, color="#374151", va="top", wrap=True)
    fig.savefig(path, bbox_inches="tight", facecolor="white")
    plt.close(fig)


def find_cycle(sigs, times, pc_value, state=0):
    """Index of the first cycle whose state is `state` and PC (after fetch) matches."""
    st = sample(sigs, ["state", "pc"], times)
    for k in range(len(times) - 1):
        if st["state"][k] == state and st["pc"][k] == pc_value:
            return k
    raise SystemExit(f"pc {pc_value:#x} not found")


# --------------------------------------------------------- CPI charts
def cpi_figures():
    rows = []
    for asm in sorted((ROOT / "tests/conformance").glob("*.asm")):
        c, r = run_timing(asm)
        rows.append((asm.stem, r, c, c / r))
    md = ["| Program | Instructions | Cycles | CPI |", "| --- | --: | --: | --: |"]
    md += [f"| `{n}` | {r} | {c:,} | {cpi:.2f} |" for n, r, c, cpi in rows]
    (BUILD / "cpi.md").write_text("\n".join(md) + "\n")
    fig, ax = plt.subplots(figsize=(9, 3.6), dpi=130)
    names = [n.replace("sample0", "s0").split("_", 1)[0] if n.startswith("x") else n.split("_")[0]
             for n, *_ in rows]
    vals = [cpi for *_, cpi in rows]
    colors = ["#e07b39" if "slow" in n[0] else BLUE for n in rows]
    ax.bar(range(len(rows)), vals, color=colors, width=0.7)
    ax.set_xticks(range(len(rows)))
    ax.set_xticklabels(names, rotation=60, fontsize=7.5)
    ax.set_ylabel("cycles per instruction")
    ax.set_title("Measured CPI of the 24 conformance programs (orange: SLOW_ECHO wait states)",
                 fontsize=10)
    for s in ("top", "right"):
        ax.spines[s].set_visible(False)
    ax.grid(axis="y", color="#e5e7eb")
    ax.set_axisbelow(True)
    fig.savefig(OUT / "cpi_programs.png", bbox_inches="tight", facecolor="white")
    plt.close(fig)

    classes = [("NOP, HLT", 2), ("CMP, JMP, Bcc", 3), ("LDI, ALU, shift", 4),
               ("ST", 4), ("IN, OUT", 4), ("LD", 5)]
    fig, ax = plt.subplots(figsize=(7, 2.8), dpi=130)
    ax.barh(range(len(classes)), [c for _, c in classes], color=BLUE, height=0.6)
    ax.set_yticks(range(len(classes)))
    ax.set_yticklabels([n for n, _ in classes])
    ax.invert_yaxis()
    for i, (_, c) in enumerate(classes):
        ax.text(c + 0.05, i, f"{c}" + (" + wait" if i == 4 else ""), va="center", fontsize=9)
    ax.set_xlim(0, 6)
    ax.set_xlabel("clock cycles")
    ax.set_title("Cycles per instruction class (no wait states)", fontsize=10)
    for s in ("top", "right"):
        ax.spines[s].set_visible(False)
    fig.savefig(OUT / "cpi_class.png", bbox_inches="tight", facecolor="white")
    plt.close(fig)
    return rows


# ------------------------------------------------------- animation
BLOCKS = {                       # name: (x, y, w, h, label)
    "pc":   (0.3, 5.0, 1.3, 1.0, "PC"),
    "imem": (2.1, 5.0, 1.9, 1.0, "Instruction\nROM 512x16"),
    "ir":   (4.5, 5.0, 1.5, 1.0, "IR"),
    "dec":  (6.5, 5.0, 1.7, 1.0, "Decoder"),
    "ctrl": (8.7, 4.6, 2.6, 1.8, "Control unit"),
    "rf":   (2.1, 2.2, 2.4, 2.0, "Register file"),
    "alu":  (5.0, 2.4, 1.6, 1.6, "ALU"),
    "flags": (7.1, 2.9, 1.3, 0.9, "Flags"),
    "wb":   (5.0, 0.4, 1.6, 1.2, "Write-back\nmux"),
    "dmem": (7.1, 0.4, 1.7, 1.6, "Data RAM\n256x8"),
    "io":   (9.3, 0.4, 2.0, 1.6, "I/O bus\n(SLOW_ECHO)"),
}
ARROWS = [("pc", "imem"), ("imem", "ir"), ("ir", "dec"), ("dec", "ctrl"), ("dec", "rf"),
          ("rf", "alu"), ("alu", "flags"), ("alu", "wb"), ("dmem", "wb"), ("io", "wb"),
          ("wb", "rf"), ("rf", "dmem"), ("rf", "io"), ("ctrl", "pc")]


def active_blocks(state, op, s):
    if state == 0: return {"pc", "imem", "ir"}, {("pc", "imem"), ("imem", "ir")}
    if state == 1:
        b = {"ir", "dec", "ctrl", "rf"}
        if op == 15: b |= {"pc"}
        return b, {("ir", "dec"), ("dec", "ctrl"), ("dec", "rf")}
    if state == 2:
        b, a = {"ctrl", "rf", "alu"}, {("rf", "alu")}
        if s["flags_we"]: b.add("flags"); a.add(("alu", "flags"))
        if s["pc_load"]: b.add("pc"); a.add(("ctrl", "pc"))
        if op in (12, 13): b.add("flags")
        return b, a
    if state == 3:
        if op in (2, 3): return {"rf", "dmem", "ctrl"}, {("rf", "dmem")}
        b, a = {"rf", "io", "ctrl"}, {("rf", "io")}
        if s["rf_we"]: b |= {"wb"}; a |= {("io", "wb"), ("wb", "rf")}
        return b, a
    if state == 4:
        src = {0: "alu", 1: "dmem", 2: "dec", 3: "io"}.get(s["wb_sel"], "alu")
        a = {("wb", "rf")}
        if src in ("alu", "dmem", "io"): a.add((src, "wb"))
        return {"wb", "rf", src}, a
    return {"ctrl"}, set()


def explain(state, op, s):
    txt = disasm(s["ir"])
    if state == 0: return f"FETCH: IR <- ROM[PC]; PC <- PC + 1"
    if state == 1:
        if op == 0: return f"DECODE: {txt} -- nothing to do, retires"
        if op == 15: return f"DECODE: {txt} -- retires, PC reloads its own address, CPU halts"
        return f"DECODE: fields of {txt} are valid; registers are read"
    if state == 2:
        if op == 11: return f"EXECUTE: ALU computes R{(s['ir']>>6)&7} - R{(s['ir']>>3)&7}; only flags written; retires"
        if op == 12: return "EXECUTE: JMP -- PC <- target; retires"
        if op == 13: return "EXECUTE: branch " + ("TAKEN, PC <- target" if s["pc_load"] else "not taken") + "; retires"
        if op in (2, 3, 14): return "EXECUTE: address/port ready, go to MEM_IO"
        if op == 1: return "EXECUTE: immediate ready for write-back"
        return f"EXECUTE: ALU result = 0x{s['alu_result']:02X}; flags written"
    if state == 3:
        if op == 3: return f"MEM_IO: DMEM[0x{s['dmem_addr']:02X}] <- 0x{s['dmem_wdata']:02X}; retires"
        if op == 2: return f"MEM_IO: read DMEM[0x{s['dmem_addr']:02X}]"
        rw = "OUT" if (s["ir"] >> 8) & 1 else "IN"
        if not s["io_ready"]: return f"MEM_IO: {rw} port 0x{s['io_port']:02X} -- device not ready, WAIT"
        return f"MEM_IO: {rw} port 0x{s['io_port']:02X} -- ready, transfer done; retires"
    if state == 4: return f"WRITEBACK: R{(s['ir']>>9)&7} <- 0x{s['wb_data']:02X}; retires"
    return "HALTED: nothing changes until reset"


def animation(sigs, times):
    names = ["state", "pc", "ir", "retire", "flags_we", "pc_load", "rf_we", "wb_sel", "alu_result",
             "wb_data", "flags", "dmem_addr", "dmem_wdata", "io_port", "io_ready",
             "r1", "r2", "r3", "r4", "r5", "r6"]
    d = sample(sigs, names, times)
    last = next(k for k in range(len(times)) if d["state"][k] == 5) + 2
    frames = []
    for k in range(last):
        s = {n: d[n][k] for n in names}
        state = s["state"]
        op = (s["ir"] or 0) >> 12
        act, arr = active_blocks(state, op, s)
        fig, ax = plt.subplots(figsize=(9.0, 5.6), dpi=80)
        ax.set_xlim(0, 11.6); ax.set_ylim(-1.7, 7.3); ax.axis("off")
        ax.text(0.2, 7.0, f"DSD-8, clock cycle {k + 1}", fontsize=13, weight="bold", color=INK)
        ax.add_patch(Rectangle((6.3, 6.7), 2.6, 0.55, fc=STATE_COLOR[state], ec="#6b7280"))
        ax.text(7.6, 6.97, STATE_LONG[state], ha="center", va="center", fontsize=11, weight="bold")
        if s["retire"]:
            ax.text(9.1, 6.97, "RETIRE", color="white", fontsize=10, weight="bold", va="center",
                    bbox=dict(fc=RETIRE, ec=RETIRE, boxstyle="round,pad=0.25"))
        for a, b in ARROWS:
            xa, ya, wa, ha_, _ = BLOCKS[a]; xb, yb, wb, hb, _ = BLOCKS[b]
            on = (a, b) in arr
            ax.annotate("", xy=(xb + wb / 2, yb + hb / 2), xytext=(xa + wa / 2, ya + ha_ / 2),
                        arrowprops=dict(arrowstyle="-|>", color=RETIRE if on else "#cbd5e1",
                                        lw=2.2 if on else 1, shrinkA=22, shrinkB=22), zorder=1)
        for name, (x, y, w, h, label) in BLOCKS.items():
            on = name in act
            ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.03",
                                        fc="#fde68a" if on else "#f8fafc",
                                        ec="#b45309" if on else "#94a3b8", lw=2 if on else 1, zorder=2))
            ax.text(x + w / 2, y + h - 0.22, label, ha="center", va="top", fontsize=8.5,
                    weight="bold", color=INK, zorder=3)
        val = lambda v, f: "x" if v is None else format(v, f)
        ax.text(0.95, 5.15, val(s["pc"], "03X"), ha="center", fontsize=10, family="monospace", zorder=3)
        ax.text(5.25, 5.15, val(s["ir"], "04X"), ha="center", fontsize=10, family="monospace", zorder=3)
        ax.text(7.35, 5.15, disasm(s["ir"]), ha="center", fontsize=7.5, family="monospace", zorder=3)
        ax.text(10.0, 4.85, STATE_LONG[state], ha="center", fontsize=9, family="monospace", zorder=3)
        regs = "  ".join(f"R{i}={val(s[f'r{i}'], '02X')}" for i in (1, 2, 3))
        regs2 = "  ".join(f"R{i}={val(s[f'r{i}'], '02X')}" for i in (4, 5, 6))
        ax.text(3.3, 2.95, regs, ha="center", fontsize=7.5, family="monospace", zorder=3)
        ax.text(3.3, 2.5, regs2, ha="center", fontsize=7.5, family="monospace", zorder=3)
        ax.text(5.8, 2.6, val(s["alu_result"], "02X"), ha="center", fontsize=10, family="monospace", zorder=3)
        f = s["flags"] or 0
        ax.text(7.75, 3.0, f"Z{f>>3&1} N{f>>2&1} C{f>>1&1} V{f&1}", ha="center", fontsize=7.5,
                family="monospace", zorder=3)
        ax.text(0.2, -0.6, explain(state, op, s), fontsize=10.5, color=INK, family="monospace")
        # progress strip of states so far
        for j in range(last):
            stj = d["state"][j]
            ax.add_patch(Rectangle((0.2 + j * (11.2 / last), -1.55), 11.2 / last * 0.92, 0.45,
                                   fc=STATE_COLOR[stj] if j <= k else "#f3f4f6",
                                   ec=RETIRE if (j <= k and d["retire"][j]) else "#d1d5db", lw=0.8))
        buf = io.BytesIO()
        fig.savefig(buf, format="png", facecolor="white")
        plt.close(fig)
        buf.seek(0)
        frames.append(Image.open(buf).convert("P", palette=Image.ADAPTIVE, colors=64))
    durations = [900] * len(frames)
    durations[-1] = 2500
    frames[0].save(OUT / "cpu_animation.gif", save_all=True, append_images=frames[1:],
                   duration=durations, loop=0, optimize=True)
    return last


# ----------------------------------------------- baseline vs add-on
def baseline_addon():
    fig, ax = plt.subplots(figsize=(11, 5.2), dpi=130)
    ax.set_xlim(0, 22); ax.set_ylim(0, 10.4); ax.axis("off")

    def box(x, y, w, h, t, fc="#f8fafc", ec="#475569", fs=8.5, bold=False):
        ax.add_patch(FancyBboxPatch((x, y), w, h, boxstyle="round,pad=0.04", fc=fc, ec=ec, lw=1.2))
        ax.text(x + w / 2, y + h / 2, t, ha="center", va="center", fontsize=fs, color=INK,
                weight="bold" if bold else "normal")

    def region(x, y, w, h, title, color):
        ax.add_patch(Rectangle((x, y), w, h, fill=False, ec=color, lw=2, ls=(0, (5, 3))))
        ax.text(x + 0.2, y + h - 0.35, title, fontsize=11, weight="bold", color=color, va="top")

    region(0.2, 0.3, 14.6, 9.8, "Baseline DSD-8 (fixed by the specification)", "#1f5fbf")
    region(15.3, 0.3, 6.5, 9.8, "Add-on: NN accelerator\n(our novelty)", "#b45309")
    box(0.6, 6.6, 2.6, 1.6, "Instruction ROM\n512 x 16")
    box(3.8, 5.0, 6.6, 3.6, "", fc="#eef2ff")
    ax.text(7.1, 8.3, "dsd8_cpu", fontsize=9.5, weight="bold", ha="center", color=INK)
    cells = ["PC", "IR +\ndecoder", "Control\nFSM", "Register\nfile 8x8",
             "ALU", "Flags\nZ N C V", "Data RAM\n256 x 8", "Write-back\nmux"]
    for i, t in enumerate(cells):
        box(4.05 + (i % 4) * 1.6, 6.75 if i < 4 else 5.25, 1.45, 1.15, t, fs=7.5)
    box(3.8, 1.2, 6.6, 2.6, "io_bus: port decoder + ready mux\n"
        "0x00 switches  0x01 buttons  0x02 LEDs\n0x10/0x11 7-seg  0x20+ peripherals\n"
        "0x50-0x5F -> accelerator", fs=8)
    box(11.0, 5.6, 3.4, 2.4, "Board I/O\nswitches, buttons,\nLEDs, 7-segment")
    box(11.0, 1.8, 3.4, 2.0, "Peripherals\nUART, timer,\nSLOW_ECHO")
    box(15.7, 7.2, 5.7, 1.4, "Port decode + lock\n(write 0xA5 to 0x5F to unlock)", fc="#fff7ed", ec="#b45309")
    box(15.7, 5.2, 5.7, 1.6, "3-stage signed 8x8 MAC pipeline\nzero-skip, 24-bit accumulator",
        fc="#fff7ed", ec="#b45309")
    box(15.7, 3.2, 5.7, 1.6, "Requantise: sat8(acc >>> shift)\n4 activation LUTs (ReLU, sigmoid,\n"
        "offset binary, tanh)", fc="#fff7ed", ec="#b45309", fs=8)
    box(15.7, 1.2, 5.7, 1.6, "Read-back + io_ready\n(stall while the pipeline is busy)",
        fc="#fff7ed", ec="#b45309")
    arrow = dict(arrowstyle="-|>", color=INK, lw=1.3)
    ax.annotate("", xy=(3.8, 7.4), xytext=(3.2, 7.4), arrowprops=arrow)
    ax.annotate("", xy=(7.1, 3.8), xytext=(7.1, 5.0), arrowprops=dict(arrowstyle="<|-|>", color=INK, lw=1.3))
    ax.text(7.3, 4.4, "IN / OUT\nrequest/ready", fontsize=7.5, va="center")
    ax.annotate("", xy=(11.0, 6.2), xytext=(10.4, 3.3), arrowprops=dict(arrowstyle="<|-|>", color=INK, lw=1.1))
    ax.annotate("", xy=(11.0, 2.8), xytext=(10.4, 2.8), arrowprops=dict(arrowstyle="<|-|>", color=INK, lw=1.1))
    ax.annotate("", xy=(15.7, 1.45), xytext=(10.4, 1.45),
                arrowprops=dict(arrowstyle="<|-|>", color="#b45309", lw=2))
    ax.text(12.6, 0.75, "ports 0x50-0x5F, same handshake", fontsize=8, color="#b45309", ha="center")
    ax.text(18.55, 0.75, "no new instructions; reached with OUT / IN", fontsize=8, ha="center",
            color="#b45309", style="italic")
    fig.savefig(OUT / "baseline_addon.png", bbox_inches="tight", facecolor="white")
    plt.close(fig)


# ------------------------------------------------------------- main
def main():
    BUILD.mkdir(parents=True, exist_ok=True)
    vcd = BUILD / "timing.vcd"
    c, r = run_timing(ROOT / "sim/timing_demo.asm", vcd)
    print(f"timing_demo: {r} instructions, {c} cycles")
    sigs = parse_vcd(vcd)
    times = cycles_of(sigs)
    std = [("clk", "clk", "clk"), ("state", "state", "state"), ("pc", "pc", "bus"), ("ir", "ir", "bus")]

    end = next(k for k in range(len(times)) if value_at(sigs["state"], times[k]) == 5) + 1
    draw_waves(OUT / "wave_overview.png", sigs, times, 0, end, std + [("retire", "retire", "bit")],
               "The whole timing_demo program, one box per clock cycle",
               notes="Each instruction starts with FETCH (F) and ends in the cycle where retire is high. "
                     "NOP/HLT take 2 cycles, CMP/JMP/Bcc 3, LDI/ALU/ST/IN/OUT 4, LD 5; OUT/IN add wait "
                     "cycles while SLOW_ECHO holds io_ready low.")
    F = lambda a: find_cycle(sigs, times, a)
    draw_waves(OUT / "wave_alu.png", sigs, times, F(0x000), F(0x004),
               std + [("rf_we", "rf_we", "bit"), ("flags_we", "flags_we", "bit"), ("wb_sel", "wb_sel", "bus"),
                      ("alu_out", "alu_result", "bus"), ("R1", "r1", "bus"), ("R2", "r2", "bus"),
                      ("R3", "r3", "bus"), ("ZNCV", "flags", "bus"), ("retire", "retire", "bit")],
               "LDI, ADD and CMP")
    draw_waves(OUT / "wave_branch.png", sigs, times, F(0x004), F(0x007),
               std + [("ZNCV", "flags", "bus"), ("pc_en", "pc_en", "bit"), ("pc_load", "pc_load", "bit"),
                      ("retire", "retire", "bit")],
               "BEQ taken (Z=1) and BNE not taken")
    draw_waves(OUT / "wave_mem.png", sigs, times, F(0x008), F(0x00A),
               std + [("dmem_addr", "dmem_addr", "bus"), ("dmem_wdata", "dmem_wdata", "bus"),
                      ("mem_we", "mem_we", "bit"), ("dmem_rdata", "dmem_rdata", "bus"),
                      ("wb_sel", "wb_sel", "bus"), ("rf_we", "rf_we", "bit"), ("R5", "r5", "bus"),
                      ("retire", "retire", "bit")],
               "ST [R4],R3 then LD R5,[R4]")
    draw_waves(OUT / "wave_io.png", sigs, times, F(0x00A), F(0x00C),
               std + [("io_port", "io_port", "bus"), ("io_wdata", "io_wdata", "bus"),
                      ("io_wr", "io_wr", "bit"), ("io_rd", "io_rd", "bit"), ("io_ready", "io_ready", "bit"),
                      ("io_rdata", "io_rdata", "bus"), ("rf_we", "rf_we", "bit"), ("R6", "r6", "bus"),
                      ("retire", "retire", "bit")],
               "OUT 0x40,R5 and IN R6,0x40 with a slow device (SLOW_ECHO)")
    draw_waves(OUT / "wave_jmp.png", sigs, times, F(0x00C), min(end + 2, len(times) - 1),
               std + [("pc_en", "pc_en", "bit"), ("pc_load", "pc_load", "bit"), ("halted", "halted", "bit"),
                      ("retire", "retire", "bit")],
               "JMP 0x00E, then HLT (PC stays on 0x00E)")

    # live input demo (board top, switches change while the program runs)
    BUILD.mkdir(parents=True, exist_ok=True)
    (ROOT / "build/input_demo").mkdir(parents=True, exist_ok=True)
    sh([sys.executable, str(ROOT / "tools/dsd8asm.py"), "sim/input_demo.asm", "-o",
        "build/input_demo/input_demo.hex"])
    rtl = sorted(str(p) for p in (ROOT / "rtl").glob("*.v"))
    sh(["iverilog", "-g2005", "-s", "tb_input_demo", "-o", "build/input_demo/input_demo.vvp"] + rtl +
       ["sim/tb_input_demo.v"])
    sh(["vvp", "-n", "build/input_demo/input_demo.vvp"])
    isig = parse_vcd(ROOT / "build/input_demo/input_demo.vcd")
    # the input-demo VCD is dumped from tb_input_demo; promote the CPU signals we need
    full = parse_vcd_all(ROOT / "build/input_demo/input_demo.vcd")
    pick = {"switches": "tb_input_demo.switches", "leds": "tb_input_demo.leds",
            "state": "tb_input_demo.dut.sys.cpu.ctrl_inst.state", "pc": "tb_input_demo.dut.sys.cpu.pc",
            "ir": "tb_input_demo.dut.sys.cpu.ir", "io_port": "tb_input_demo.dut.sys.cpu.io_port",
            "io_rd": "tb_input_demo.dut.sys.cpu.io_rd", "io_ready": "tb_input_demo.dut.sys.cpu.io_ready",
            "rf_we": "tb_input_demo.dut.sys.cpu.rf_we",
            "retire": "tb_input_demo.dut.sys.cpu.retire", "rst_n": "tb_input_demo.rst_n",
            "clk": "tb_input_demo.clk"}
    s2 = {k: full[v] for k, v in pick.items() if v in full}
    t2 = cycles_of(s2)
    sw = [value_at(s2["switches"], t) for t in t2]
    ch = next(k for k in range(1, len(sw)) if sw[k] != sw[k - 1])
    draw_waves(OUT / "wave_input.png", s2, t2, max(0, ch - 3), ch + 30,
               [("clk", "clk", "clk"), ("switches", "switches", "bus"), ("state", "state", "state"),
                ("ir", "ir", "bus"), ("io_port", "io_port", "bus"), ("io_rd", "io_rd", "bit"),
                ("io_ready", "io_ready", "bit"), ("rf_we", "rf_we", "bit"),
                ("LEDs", "leds", "bus"), ("retire", "retire", "bit")],
               "Live input: the switches change, IN R1,0x00 reads them, OUT 0x02 shows them on the LEDs")
    del isig

    rows = cpi_figures()
    print(f"CPI table: {len(rows)} programs -> build/figures/cpi.md")
    n = animation(sigs, times)
    print(f"animation: {n} frames -> doc/images/cpu_animation.gif")
    baseline_addon()
    print("figures written to doc/images/")


def parse_vcd_all(path):
    """Like parse_vcd but keeps every scope, names joined with dots."""
    ids, sigs, t, scope = {}, {}, 0, []
    with open(path) as f:
        for line in f:
            tok = line.split()
            if not tok:
                continue
            if tok[0] == "$scope":
                scope.append(tok[2])
            elif tok[0] == "$upscope":
                scope.pop()
            elif tok[0] == "$var":
                ref = tok[4] + (tok[5] if len(tok) > 6 and tok[5].startswith("[") and ":" not in tok[5] else "")
                name = ".".join(scope + [ref])
                ids.setdefault(tok[3], []).append(name)
                sigs.setdefault(name, [])
            elif tok[0].startswith("#"):
                t = int(tok[0][1:])
            elif tok[0][0] in "01xzXZ" and len(tok) == 1:
                v, i = tok[0][0], tok[0][1:]
                for n in ids.get(i, []):
                    sigs[n].append((t, int(v) if v in "01" else None))
            elif tok[0][0] in "bB":
                bits, i = tok[0][1:], tok[1]
                val = None if re.search("[xXzZ]", bits) else int(bits, 2)
                for n in ids.get(i, []):
                    sigs[n].append((t, val))
    return sigs


if __name__ == "__main__":
    main()
