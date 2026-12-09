# tb/ -- testbenches

## `tb_dsd8.v` -- the conformance harness

This is "the supplied harness" from Section 8.3 of the spec. It is run
by `scripts/run_conformance.py`, not by hand, and you do not modify it
-- everyone is graded against the same file. See the comments at the
top of `tb_dsd8.v` for exactly what it wires up.

## Your own unit testbenches (Section 8.5, R24)

Every module in `rtl/` needs its own self-checking testbench, written
by its owner. `tb_alu_example.v` is a worked example of the pattern:

1. Instantiate the DUT.
2. Compute the expected result **independently** -- do not copy the
   DUT's own logic into the testbench, or a bug you make once will
   agree with itself twice.
3. Apply a set of vectors (directed for a first pass; the ALU
   additionally needs a **constrained-random** loop of at least 10,000
   operand pairs per R24, covering the corner-case operands in R25).
4. Count mismatches and print exactly one final line:
   `TESTBENCH: PASS` or `TESTBENCH: FAIL (N errors)`.

`scripts/run_unit_tests.py` looks for those two exact strings on
stdout -- keep the convention in every testbench you add, and name
files `tb_<module>.v` so the script finds them automatically.

`tb_alu_example.v` will **fail** against the placeholder `alu.v` in
this template. That is correct: the module is not implemented yet.

## The 18 unit testbenches in this repository

| Testbench | Module(s) | Owner |
| --- | --- | :-: |
| `tb_prog_counter.v` | `prog_counter` | A |
| `tb_instr_memory.v` | `instr_memory` (`imem_test.hex`) | A |
| `tb_instr_decoder.v` | `instr_decoder` | A |
| `tb_cpu.v` | `dsd8_cpu` with ROM and I/O bus | A |
| `tb_register_file.v` | `register_file` | B |
| `tb_alu.v`, `tb_alu_example.v` | `alu` (200 corner pairs + 10,000 random; template example) | B |
| `tb_flags_reg.v` | `flags_reg` | B |
| `tb_nn_mac.v`, `tb_nn_act.v`, `tb_nn_accel.v` | accelerator | B |
| `tb_seg7_driver.v` | `seg7_driver` (all 256 values) | B |
| `tb_board_peripherals.v` | `board_peripherals` (UART loopback, timer, SLOW_ECHO) | B |
| `tb_dsd8_top.v` | both board tops running `top_test.hex` | A |
| `tb_data_memory.v` | `data_memory` | C |
| `tb_control_unit.v` | `control_unit` (every class, 128 branch cases, stalls, HLT) | C |
| `tb_io_bus.v` | `io_bus` | C |
| `tb_reset_halt.v` | reset clears DMEM, PC holds on HLT (`reset_halt.hex`) | C |

`tb_alu_example.v`, the template's worked example, is the 18th: it passes now that `alu` is implemented.
Run them all with `make test` (or `python3 scripts/run_unit_tests.py`).
`gate_level/run_gl_unit_tests.py` runs the same 18 with the gate-level
modules swapped in.
