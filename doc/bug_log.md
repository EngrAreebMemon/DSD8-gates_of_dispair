# Bug log

Every defect found in the RTL, the testbenches, the scripts or the demo
software, with how it was found and how it was fixed. Design-review
findings R1-R11 are written up in full in
[`review_fixes.md`](review_fixes.md).

## RTL

| # | Bug | Found by | Resolution |
| --- | --- | --- | --- |
| 1 | `io_bus` returned `io_ready = 1` with no request active (violates R20) | bus-protocol checker in `nn/tb_nn_system.v` | `io_ready` gated by `io_rd \| io_wr` |
| 2 | `-Wall` lint failed on an unused wire left over from the ready rework | Verilator in the pre-push hook | wire removed |
| 3 | `instr_memory` could not load a different program per test | conformance harness | `+IMEM=` plusarg (later restricted to simulation, R1) |
| R1-R11 | synthesis, board-level, reset, halt, port-list and IR-load problems | design review | see [`review_fixes.md`](review_fixes.md) |

## Testbenches and scripts

| # | Bug | Found by | Resolution |
| --- | --- | --- | --- |
| 4 | testbench cycle counters (non-blocking) raced the end-of-simulation read: off by one | inconsistent cycle counts | blocking assignments |
| 5 | on Windows, `run_conformance.py` passed `-P` string parameters with back-slashes, which Verilog reads as escape characters: 0 / 2 programs ran | running the suite on a Windows machine | paths passed with `as_posix()` |
| 6 | the same back-slash problem in `run_waveform.py` wrote the VCD to a mangled file name | running `make waveform` on Windows | `as_posix()` for the VCD and `+IMEM=` paths |
| 7 | `tb_control_unit` probed `dut.state`, so it could not run on the gate-level control unit | gate-level unit-test run | FETCH detected from the outputs (`pc_en && !pc_load`) |

## Demo software (runs on the processor; not hardware)

| # | Bug | Resolution |
| --- | --- | --- |
| 8 | argmax used `CMP new,best; BCC`, so ties went to the higher class (6 of 23 wrong LEDs) | `CMP best,new; BCS`. The RTL trace matched the reference, which proved the fault was in the program, not the hardware |
| 9 | negative weights emitted as `LDI R,-38` | immediates masked with `& 0xFF` |
| 10 | software baselines exceeded the 512-word ROM (1,306 / 1,351 words) | rewritten as nested loops (388 / 434 words) |
| 11 | CNN software multiply with w = 0 looped 256 times | `BEQ` guard |
| 12 | CNN stream pointer reset with `rst_n` | power-on state selected by `+CNNSAMP` |
