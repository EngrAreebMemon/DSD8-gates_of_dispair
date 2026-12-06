# RTL-to-GDS-II Guide — DSD-8 Project

> **Project:** DSD-8 Processor with int8 Neural-Network Accelerator  
> **Repo:** `DSD8-gates_of_dispair/` (clean clone of `iraslav/DSD8-gates_of_dispair`)  
> **PDK:** SkyWater 130 nm (`sky130A`)  
> **Flow:** Yosys synthesis → OpenROAD floorplan/P&R/CTS/routing → Magic/KLayout signoff → GDS-II  
> **Tooling:** Nix + LibreLane 3.0.17

---

## Table of Contents

1. [Overview](#overview)
2. [Prerequisites & Setup](#prerequisites--setup)
3. [Stage 1: Synthesizable RTL Preparation](#stage-1-synthesizable-rtl-preparation)
4. [Stage 2: LibreLane Configuration](#stage-2-librelane-configuration)
5. [Stage 3: Running the GDS-II Flow](#stage-3-running-the-gds-ii-flow)
6. [Stage 4: Verification & Outputs](#stage-4-verification--outputs)
7. [Complete Command Reference](#complete-command-reference)
8. [Troubleshooting](#troubleshooting)
9. [Design Guidelines](#design-guidelines)

---

## Overview

The RTL-to-GDS-II flow converts the DSD-8 Verilog RTL into a physical GDS-II layout file using the SkyWater 130 nm PDK. The flow uses **LibreLane** (successor to OpenLane 2), which chains together open-source EDA tools:

| Stage | Tool | Purpose |
|-------|------|---------|
| Synthesis | Yosys | RTL → gate-level netlist (sky130_fd_sc_hd cells) |
| Floorplan | OpenROAD | Define die/core area, power grid, I/O placement |
| Global Placement | OpenROAD | Rough placement of standard cells |
| Detailed Placement | OpenROAD | Precise cell placement |
| CTS | OpenROAD | Clock tree synthesis |
| Global Routing | OpenROAD | Rough wire routing |
| Detailed Routing | OpenROAD | Final wire routing |
| DRC (Magic) | Magic | Design rule check |
| DRC (KLayout) | KLayout | Design rule check |
| LVS | Netgen | Layout vs. schematic verification |
| GDS-II Output | Magic/KLayout | Write final GDS-II file |

---

## Prerequisites & Setup

### Install Nix

```bash
curl --proto '=https' --tlsv1.2 -fsSL https://artifacts.nixos.org/nix-installer | sh -s -- install --no-confirm --extra-conf "
    extra-substituters = https://nix-cache.fossi-foundation.org
    extra-trusted-public-keys = nix-cache.fossi-foundation.org:3+K59iFwXqKsL7BNu6Guy0v+uTlwsxYQxjspXzqLYQs=
    extra-experimental-features = nix-command flakes
"

source /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
```

### Clone LibreLane

```bash
git clone https://github.com/librelane/librelane/ ~/librelane
cd ~/librelane
librelane --version
# Expected: LibreLane v3.0.17

librelane --smoke-test
# Expected: 80/80 stages pass
```

---

## Stage 1: Synthesizable RTL Preparation

### Problem

The original `rtl/instr_memory.v` uses `$value$plusargs("IMEM=%s", ...)` for runtime image loading. This is **not synthesizable** — Yosys cannot handle system tasks like `$value$plusargs`.

### Solution

Create a synthesis-only copy at `gds/dsd8/synth/instr_memory.v` that uses `ifdef SYNTHESIS`:

```verilog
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
        $readmemh(IMAGE, mem);
`else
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
```

**Key points:**
- `SYNTHESIS` is defined by LibreLane during synthesis
- Simulation builds use `$value$plusargs` for runtime image override
- Synthesis builds use constant `$readmemh(IMAGE)`
- Module ports remain **frozen** — no port changes

### Frozen RTL Files (do not modify)

```
alu.v              control_unit.v   data_memory.v
dsd8_cpu.v         dsd8_top.v       flags_reg.v
instr_decoder.v    instr_memory.v   io_bus.v
nn_accel.v         nn_act.v         nn_lut_rom.v
nn_mac_pipe.v      prog_counter.v   register_file.v
```

---

## Stage 2: LibreLane Configuration

Create `gds/dsd8/config.json`:

```json
{
  "DESIGN_NAME": "dsd8_top",
  "VERILOG_FILES": ["dir::../../rtl/*.v"],
  "CLOCK_PORT": "clk",
  "CLOCK_PERIOD": 20.0,
  "FP_CORE_UTIL": 30,
  "PL_TARGET_DENSITY_PCT": 35,
  "RUN_KLAYOUT_XOR": false,
  "RUN_KLAYOUT_DRC": true,
  "MAGIC_DRC_USE_GDS": true
}
```

| Parameter | Value | Meaning |
|-----------|-------|---------|
| `DESIGN_NAME` | `dsd8_top` | Top module name |
| `VERILOG_FILES` | `dir::../../rtl/*.v` | RTL sources (relative to config dir) |
| `CLOCK_PORT` | `clk` | Clock pin name |
| `CLOCK_PERIOD` | `20.0` | 20 ns = 50 MHz target |
| `FP_CORE_UTIL` | `30` | Core utilization target (%) |
| `PL_TARGET_DENSITY_PCT` | `35` | Placement density (%) |
| `RUN_KLAYOUT_XOR` | `false` | Skip KLayout XOR check |
| `RUN_KLAYOUT_DRC` | `true` | Run KLayout DRC |
| `MAGIC_DRC_USE_GDS` | `true` | Run Magic DRC on GDS |

> **Note:** `PL_TARGET_DENSITY` is deprecated — use `PL_TARGET_DENSITY_PCT` instead.

---

## Stage 3: Running the GDS-II Flow

### Why a No-Spaces Worktree

LibreLane/Yosys misparses file paths containing spaces. The project path (`Local Disk/CSE Material/...`) has spaces, so we use a no-spaces worktree at `/home/hamadullah/dsd8-gds/`.

### Step 3.1: Run the Flow

```bash
cd /path/to/DSD8-gates_of_dispair/
bash scripts/run_gds.sh
```

### What `scripts/run_gds.sh` Does

```bash
#!/bin/bash
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK=/home/hamadullah/dsd8-gds
NIX="source /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh"

# 1. Create clean no-spaces worktree
rm -rf "$WORK"; mkdir -p "$WORK/gds/dsd8" "$WORK/rtl"

# 2. Copy RTL + config from repo
cp -a "$REPO_ROOT/rtl/." "$WORK/rtl/"
cp "$REPO_ROOT/tb/cpu_test.hex" "$WORK/rtl/cpu_test.hex"
cp "$REPO_ROOT/gds/dsd8/synth/instr_memory.v" "$WORK/rtl/instr_memory.v"
cp "$REPO_ROOT/gds/dsd8/config.json" "$WORK/gds/dsd8/config.json"

# 3. Run LibreLane
cd "$WORK/gds/dsd8"
eval "$NIX"
nix-shell ~/librelane/shell.nix --run "librelane --log-level ERROR --pdk sky130A config.json"

echo "GDS output: $WORK/gds/dsd8/runs/*/final/gds/dsd8_top.gds"
```

### Step 3.2: Monitor Progress

The flow runs **80 stages**. Watch for:

```
──────────────────────────────── Verilator Lint ────────────────────────────────
────────────────────────────────── Synthesis ───────────────────────────────────
──────────────────────────────── Floorplan Initialization ──────────────────────
─────────────────────────────────── Cut Rows ───────────────────────────────────
───────────────────────────────── Tap/Decap Insertion ─────────────────────────
──────────────────── Power Distribution Network Generation ─────────────────────
─────────────────────────────── Global Placement ───────────────────────────────
───────────────────────────────── Clock Tree Synthesis ─────────────────────────
─────────────────────── Static Timing Analysis (Mid-PnR) ───────────────────────
─────────────────────────────────── Detailed Routing ───────────────────────────
─────────────────────────────────── Magic Stream Out ───────────────────────────
────────────────────────────── KLayout Stream Out ──────────────────────────────
─────────────────────────────── Magic Design Rule Checker ──────────────────────
───────────────────────────── KLayout Design Rule Checker ──────────────────────
──────────────────────────────────── Netgen LVS ────────────────────────────────
─────────────────── Report Manufacturability (DRC, LVS, Antenna) ───────────────
```

Expected result:

```
Classic - Stage 80 - Report Manufacturability ━━━━━━━━━━━━━━━━━━━━━ 80/80 0:22:55

* Antenna   Passed ✅
* LVS       Passed ✅
* DRC       Passed ✅
```

### Timing

| Design | Complexity | Typical Duration |
|--------|-----------|------------------|
| DSD-8 top | ~62K instances | ~20-30 minutes |
| Smoke test | Tiny design | ~1-2 minutes |

---

## Stage 4: Verification & Outputs

### Output Files

| File | Description |
|------|-------------|
| `final/gds/dsd8_top.gds` | Final GDS-II binary layout (~19 MB) |
| `final/mag_gds/dsd8_top.magic.gds` | Magic GDS output |
| `final/klayout_gds/dsd8_top.klayout.gds` | KLayout GDS output |
| `final/metrics.json` | Run metrics (DRC/LVS counts, area, etc.) |
| `final/lef/*.lef` | Magic LEF view |
| `final/gds/*.spef` | Parasitic extraction |

### Viewing GDS-II

```bash
# View with KLayout
klayout gds/dsd8/final_gds/dsd8_top.gds \
  -l /path/to/sky130A/libs.tech/klayout/tech/sky130A.lyp

# View with Magic
magic -T /path/to/sky130A/libs.tech/magic/sky130A.magicrc \
      gds/dsd8/final_gds/dsd8_top.gds
```

### Verification Results (Expected)

```
Antenna:   PASSED ✅
LVS:       PASSED ✅
DRC:       PASSED ✅
Stages:    80/80
Metrics:   magic__drc_error__count=0
           klayout__drc_error__count=0
           design__lvs_error__count=0
           route__drc_errors=0
           antenna__violating__nets=0
```

---

## Complete Command Reference

### Prerequisites

```bash
# Install Nix
curl --proto '=https' --tlsv1.2 -fsSL https://artifacts.nixos.org/nix-installer | sh -s -- install --no-confirm

source /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh

# Clone LibreLane
git clone https://github.com/librelane/librelane/ ~/librelane

# Verify
librelane --version
librelane --smoke-test
```

### Create Worktree & Run Flow

```bash
# From the DSD8-gates_of_dispair/ repo root:
bash scripts/run_gds.sh
```

This automatically:
1. Creates `/home/hamadullah/dsd8-gds/` no-spaces worktree
2. Copies RTL + config + synthesis-friendly instr_memory.v
3. Runs LibreLane via Nix shell
4. Outputs GDS-II to `gds/dsd8/runs/*/final/gds/dsd8_top.gds`

---

## Troubleshooting

| Problem | Cause | Fix |
|---------|-------|-----|
| Path with spaces | LibreLane/Yosys misparses spaces | Use no-spaces worktree (`/home/hamadullah/dsd8-gds/`) |
| `PL_TARGET_DENSITY` deprecated | Renamed variable | Use `PL_TARGET_DENSITY_PCT` |
| `nixpkgs not found` | Nix search path | Harmless warning; LibreLane works anyway |
| `api.flakehub.com` download error | Nix cache transient | Retry; packages cached after first fetch |
| Timing violations | Clock too fast | Increase `CLOCK_PERIOD` (e.g., 20ns → 25ns) |

---

## Design Guidelines

### RTL Guidelines
- Verilog-2005 only
- No `$value$plusargs` or `$readmemh(variable)` in synthesis path
- Gate simulation-only code with `` `ifdef SYNTHESIS ``
- Keep frozen module port names unchanged
- Provide synthesis-only `instr_memory.v` in `gds/dsd8/synth/`

### PDK Guidelines
- Use `sky130A` / `sky130_fd_sc_hd` standard cells
- `CLOCK_PERIOD` ≥ 20 ns for 50 MHz target
- `FP_CORE_UTIL` ≤ 40 to avoid routing congestion
- `PL_TARGET_DENSITY_PCT` ≤ 35

### Verification Guidelines
- Run `make all` (lint + unit tests + conformance) before GDS
- Run `make bench` / `make cnnbench` for accelerator verification
- Run `make waveform` for GTKWave demonstration
- Verify DRC/LVS/antenna pass before accepting GDS-II

---

## Files in This Flow

```
gds/dsd8/
├── config.json              # LibreLane configuration
├── synth/
│   └── instr_memory.v       # Synthesis-only instruction memory
├── final_gds/
│   ├── dsd8_top.gds         # Final GDS-II (~19 MB)
│   └── metrics.json         # Run metrics
└── runs/
    └── RUN_*/               # LibreLane run directories
        └── final/
            ├── gds/dsd8_top.gds
            ├── metrics.json
            └── ...          # Other final views

scripts/
└── run_gds.sh               # Reusable RTL→GDS-II runner
```

---

## Reproducing the Work

```bash
# 1. Install Nix + LibreLane (see Prerequisites)
# 2. Copy RTL + config to no-spaces worktree
# 3. Source Nix shell
# 4. Run: librelane --log-level INFO --pdk sky130A config.json
# 5. Verify: 80/80 stages, DRC/LVS/antenna PASS
# 6. View: klayout final/gds/dsd8_top.gds
```
