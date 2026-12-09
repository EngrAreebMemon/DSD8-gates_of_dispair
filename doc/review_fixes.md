# Design-review fixes R1-R11

The review asked one question of every part of the design: *what does
the conformance suite not touch?* All 24 conformance traces already
matched before any of these fixes, so none of the problems below were
visible to conformance. Each fix therefore comes with a testbench that
**fails on the old RTL and passes on the new one**. For example, the
pre-review `dsd8_cpu` fails `tb_reset_halt` with 63 errors.

Owner letters: A = Areeb (fetch, top level), B = Hamadullah (datapath,
board modules), C = Sarang (memory, I/O, control).

| # | Owner | Problem | Fix | Proof |
| --- | :-: | --- | --- | --- |
| R1 | A | `instr_memory` used `$value$plusargs`, which a synthesis tool cannot accept | `` `ifdef SYNTHESIS``: plain `$readmemh(IMAGE, mem)`; in simulation `+IMEM=` overrides `IMAGE`; unused words read `0000` (NOP) | Yosys `synth` of `dsd8_top` and `dsd8_top_uart` passes with no latches; `tb_instr_memory` |
| R2 | B | the 7-segment port showed raw segment bits, not hex digits | new `rtl/seg7_driver.v`: multiplexes two hex digits of the `0x10` value, active-low `seg`/`an`, digits 2-3 dark | `tb_seg7_driver` checks all 256 values |
| R3 | B | UART, timer and SLOW_ECHO existed only in the simulation model `sim/peripherals.v`, so the board had none | synthesisable `rtl/board_peripherals.v` (UART TX/RX `0x20`-`0x22`, timer `0x30`/`0x31`, SLOW_ECHO `0x40`, unmapped ports ready at once) and the full board top `rtl/dsd8_top_uart.v`; `dsd8_top` is now a wrapper with `uart_rx` tied high | `tb_board_peripherals` (UART loopback, timer, slow echo, unmapped); `tb_dsd8_top` runs a program on both tops |
| R4 | C | data memory kept the previous run's bytes after a second reset (the spec requires `0x00` before the first write after reset) | 256-bit `dmem_valid` vector in `dsd8_cpu`: cleared on reset, set on `mem_we`; reads of unwritten bytes return `0x00`. `data_memory`'s frozen ports unchanged | `tb_reset_halt` (run twice with a reset between) |
| R5 | A | while halted the PC showed HLT + 1 | in DECODE, HLT asserts `pc_en` and `pc_load` with `branch_addr = ir_pc`, so the PC reloads its own address | `tb_reset_halt` checks PC = 5 while halted; `tb_control_unit` HLT case |
| R6 | C | an extra `io_dir` input had been added to `control_unit`, which broke its frozen port list | `control_unit` treats every non-LD/ST MEM_IO opcode as I/O; `dsd8_cpu` qualifies `io_rd = ctrl_io_rd & ~io_dir`, `io_wr = ctrl_io_wr & io_dir`, `rf_we = ctrl_rf_we & ~is_out`. IN now writes in the ready cycle itself (4 cycles instead of 5) | `tb_control_unit` (no internal probes, so it also runs on the gate-level control unit); conformance 24/24 |
| R7 | A | on a taken JMP/branch the IR captured a stray word | `ir_load = pc_en & ~pc_load`: IR and `ir_pc` load only on a sequential fetch | conformance + `tb_reset_halt` |
| R8 | all | `doc/` was git-ignored, so documentation images were never committed | `.gitignore` fixed | - |
| R9 | all | stale file references in docs and scripts | corrected | - |
| R10 | A, B | no unit testbench for `instr_memory`, `seg7_driver`, `board_peripherals`, the board tops or the reset/halt rules | `tb_instr_memory`, `tb_seg7_driver`, `tb_board_peripherals`, `tb_dsd8_top`, `tb_reset_halt` | 18 / 18 unit testbenches pass |
| R11 | C | the control-unit testbench skipped IN/OUT, the MEM_IO stall and most branch conditions | rewritten: every class's cycle count and enables, all 8 conditions x 16 flag values (128 cases), stalls of 0-7 cycles, HLT | `tb_control_unit` |

## Checks after the fixes

| Check | Result |
| --- | --- |
| RTL unit testbenches | 18 / 18 PASS |
| Conformance (24 programs, reference trace vs RTL trace) | 24 / 24 identical |
| Random programs vs reference (`scripts/run_random.py`, seed 1) | 2,000 / 2,000 identical, 257,330 instructions |
| Gate-level unit testbenches / conformance | 18 / 18, 24 / 24 |
| Gate-level equivalence (`gate_level/run_gl_equiv.sh`) | ALU exhaustive; control unit 2,000,000 lock-step cycles, 0 mismatches |
| Yosys `synth` of both board tops | passes, no latches |
| Iris benchmark (23 samples x 5 variants x 2 bus modes) | 230 / 230 runs: trace == reference, LEDs == expected class |
