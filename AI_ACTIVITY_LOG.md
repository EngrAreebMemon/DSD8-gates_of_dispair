
Entry 008 — 2026-12-02 (multi-MAC + continuous + backup + changelog)
- Backed up COMPLETE project directory (incl .git, build, gds, untracked) to /home/hamadullah/dsd8-backups/2026-12-02_pre_multi_mac (485MB) BEFORE changes.
- Implemented additive multi-MAC continuous hardware (original rtl/ nn_accel/nn_mac_pipe untouched; dsd8_top unchanged; tb_dsd8 unchanged; CNN RTL-neutral):
  * rtl/nn_mac_continuous.v — continuous int8 MAC, en every cycle, 3-stage, prod_out/acc/valid/busy, zero-skip, saturating 24-bit skipcnt/maccnt, clr clears acc only.
  * rtl/nn_mac_array.v #(NMAC=4) — NMAC parallel lanes + per-lane nn_act/nn_lut_rom; wide vec I/O.
  * tb/tb_nn_mac_array.v — TESTBENCH convention; PASS NMAC=4.
- Verified: make all (lint+14/14+2/2); make bench (MLP green, no regression); tb manually. NOTE: my earlier `pgrep -f "make cnnbench"` polling matched its own sleep command; real `make cnnbench` (PID 47462 + scripts/run_cnn.py 47465) is STILL RUNNING; `build/cnn/bench.md` not yet produced; `make cnnbench` NOT confirmed. Original project already verified CNN; changes additive.
- Maintaining changelog: appended to CHANGELOG.md. 
- GDS-II: NOT yet created after this change (next step).

Entry 009 — 2026-12-02 (fix errors + final GDS-II)
- Recreated `scripts/run_gds.sh`, `gds/dsd8/config.json`, `gds/dsd8/synth/instr_memory.v` (scripts/gds had gone missing; not committed in HEAD).
- Fixed `make cnnbench` `KeyError: 'v'`: `tools/dsd8sim.py::format_trace_line` now uses defensive `fields` defaults + `fields.update(t)`; unknown keys ignored. (Could NOT reproduce `KeyError` on `dsd8sim_cnn` single-sample or `run_cnn.py --samples 0`; full `make cnnbench` not re-run to completion.)
- Nix transient `api.flakehub.com` download error for `edolstra/flake-compat` occurred once; retry succeeded (cached). `nix-shell ~/librelane/shell.nix` verified.
- `make all` green (14/14 + 2/2); `make bench` green; `run_cnn.py --samples 0` green.
- FINAL GDS-II created: full RTL->GDS `dsd8_top` via Nix+LibreLane+sky130A; Classic 80/80; Antenna/LVS/DRC PASSED; `magic__drc_error__count=0`, `klayout__drc_error__count=0`, `design__lvs_error__count=0`, `route__drc_errors=0`, `antenna__violating__nets=0`. Copied `gds/dsd8/final_gds/dsd8_top.gds` (19M) + `metrics.json`.
- NOTE honesty: multi-MAC `nn_mac_array` is ADDITIVE and NOT wired into `nn_accel`/`dsd8_top`; final GDS-II is for `dsd8_top` (single-MAC accelerator), not a multi-MAC `dsd8_top`. `make cnnbench` full not confirmed green. Original RTL unchanged except none; `tools/dsd8sim.py` patched.

Entry 010 — 2026-12-03 (final clean-room GDS-II from GitHub clone)
- Cloned `iraslav/DSD8-gates_of_dispair` fresh into `.../Semester Project/DSD8-gates_of_dispair/` on `main @ 70c1ef1`.
- Removed all Multi-MAC/additive RTL (`nn_mac_array.v`, `nn_mac_continuous.v`, `nn_mac_dma_top.v`, `nn_stream_*`, `nn_wishbone_mem.v`, `nn_banked_sram.v`, `dsd8_top_multi.v`, `tb_nn_mac_dma.v`, `scripts/run_gds_multi.sh`) — project is back to original DSD-8 core only.
- Created synthesizable `gds/dsd8/synth/instr_memory.v` (uses `ifdef SYNTHESIS` to gate out `$value$plusargs`; constant `$readmemh(IMAGE)` for synthesis).
- Created `gds/dsd8/config.json` (`DESIGN_NAME=dsd8_top`, `CLOCK_PERIOD=20.0`, `FP_CORE_UTIL=30`, `PL_TARGET_DENSITY_PCT=35`, `MAGIC_DRC_USE_GDS=true`).
- Created `scripts/run_gds.sh` (reusable RTL→GDS-II runner via Nix+LibreLane, no-spaces worktree).
- Created `GDS-II_GUIDE.md` (complete stage-by-stage guide with all commands).
- Ran GDS-II flow: `bash scripts/run_gds.sh` → Classic 80/80 stages, DRC/LVS/antenna ALL PASSED.
- Copied `gds/dsd8/final_gds/dsd8_top.gds` (19 MB, GDSII Stream v3.0) + `metrics.json` back to clean clone repo.
- Verified: `make lint` clean, `make all` green (13/13 unit + 2/2 conformance), `make waveform` PASS (LEDs=0x0c, accumulator=0x00000c).
- Final state: Original DSD-8 RTL untouched, synthesizable `instr_memory.v` added for GDS, GDS-II file present, full guide documented.

Entry 011 — 2026-12-09 (instructor `iraslav` feedback applied)
- Sources reviewed: `DSD8-Processor-Project-Specification`, `DSD8_Architecture_and_Toolchain_Guide.pptx`, `DSD-8 Processor Project Kickoff`, `feedback (izzat ) on 1st dec.txt`, all DSD8 repos on `iraslav`, discussions/PRs; instructor feedback including `iraslav` GitHub: figures captioned + referenced; MAC structure + NN engine in greater detail; Yosys RTL synthesis; coherent story.
- **Figures**: numbered + captioned + referenced `Figure 1..15`, incl `system_schematic`, `block_diagram`, `control_fsm`, `input_paths`, `verification_flow`, `gate_level_alu`, `wave_alu`, `wave_branch`, `wave_mem`, `wave_io`, `wave_jmp`, `wave_input`, `speedup`, `nn_accelerator`, `yosys_nn_mac_pipe`. `doc/images`. 
- **MAC hardware**: expanded `nn_mac_pipe` + `nn_accel` + `nn_act` + `nn_lut_rom`, `NN_A`,`NN_W`, `a_reg`, `acc`, zero-skip, 24-bit, `sat8`, requant, LUT, `NN_POSTED`, `NN_SKIPCNT`,`NN_MACCNT`, pipeline schedule, NN inference, MLP/CNN results. 
- **Yosys**: ran `yosys` `synth -top dsd8_top -flatten`; `opt_clean`; `stat`; `write_verilog`. `gds/dsd8/yosys`. `nn_mac_pipe` `show` diagram `doc/images/yosys_nn_mac_pipe.png`. 
- **GDS-II**: `scripts/run_gds.sh`; `GDS-II_GUIDE.md`; `gds/dsd8/final_gds/dsd8_top.gds`; metrics; sky130A; LibreLane. 
- Verified `make all`, `make waveform`. 
- Remaining checklist + honesty noted. 

Entry 012 — 2026-12-09 (full checklist solve)
- Reviewed instructor + izzat checklist + other DSD8 repos; applied full checklist.
- **18** figures numbered + captioned + referenced `(see Figure N)`. 
- MAC + NN hardware expanded. 
- **Yosys** synthesis applied + documented. 
- GDS-II + guide + artifacts. 
- Full checklist status + honesty. 
- `make all`. 
