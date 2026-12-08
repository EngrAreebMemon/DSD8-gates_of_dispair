#!/bin/bash
set -euo pipefail
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK=/home/hamadullah/dsd8-gds
NIX="source /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh"
rm -rf "$WORK"; mkdir -p "$WORK/gds/dsd8" "$WORK/rtl"
cp -a "$REPO_ROOT/rtl/." "$WORK/rtl/"
cp "$REPO_ROOT/tb/cpu_test.hex" "$WORK/rtl/cpu_test.hex"
cp "$REPO_ROOT/gds/dsd8/synth/instr_memory.v" "$WORK/rtl/instr_memory.v"
cp "$REPO_ROOT/gds/dsd8/config.json" "$WORK/gds/dsd8/config.json"
cd "$WORK/gds/dsd8"
eval "$NIX"
nix-shell ~/librelane/shell.nix --run "librelane --log-level ERROR --pdk sky130A config.json"
echo "GDS output: $WORK/gds/dsd8/runs/*/final/gds/dsd8_top.gds"
