<h1 align="center">DSD-8 Microprocessor</h1>

<p align="center">
  <b>An 8-bit Harvard-architecture microprocessor in synthesisable Verilog-2005, with a memory-mapped I/O bus and an int8 neural-network accelerator</b><br>
  Digital System Design · 7th semester · Department of Electrical Engineering · Sukkur IBA University
</p>

<p align="center">
  <img alt="Verilog-2005" src="https://img.shields.io/badge/HDL-Verilog--2005-blue">
  <img alt="Unit tests" src="https://img.shields.io/badge/unit%20tests-18%2F18%20pass-brightgreen">
  <img alt="Conformance" src="https://img.shields.io/badge/conformance-24%2F24%20traces-brightgreen">
  <img alt="Random programs" src="https://img.shields.io/badge/random%20programs-2%2C000%20match-brightgreen">
  <img alt="Lint" src="https://img.shields.io/badge/Verilator%20lint-clean-brightgreen">
  <img alt="Synthesis" src="https://img.shields.io/badge/Yosys-no%20latches-brightgreen">
</p>

<p align="center">
  <a href="https://hamadbijarani.github.io/projects/sem-7/dsd8-processor.html"><b>Project website</b></a> ·
  <a href="doc/schematics/DSD8_System_Schematic_A2.pdf"><b>Schematic (PDF)</b></a> ·
  <a href="doc/schematics/DSD8_Gate_Level_Schematics.pdf"><b>Gate-level schematics (PDF)</b></a> ·
  <a href="#getting-started"><b>Getting started</b></a>
</p>

DSD-8 is an 8-bit microprocessor built from eleven Verilog modules with frozen interfaces. Its main features:

- a six-state multi-cycle control unit;
- eight 8-bit registers;
- 512 words of instruction ROM and 256 bytes of data RAM;
- a 256-port I/O space with a request/ready handshake.

Our additional hardware, a locked three-stage multiply-accumulate (MAC) accelerator, attaches to the I/O bus without changing the instruction set.

### DSD-8 in simple words

A processor is a machine that reads a list of very small commands, one at a time, and carries each one out. DSD-8 does this with three kinds of storage and one calculator:

- the **instruction ROM** holds the program (up to 512 commands);
- the **register file** holds eight small numbers the processor is working on (R0 to R7, each 0 to 255);
- the **data RAM** holds 256 more numbers for longer-term use;
- the **ALU** (arithmetic-logic unit) adds, subtracts, compares and shifts.

Every command goes through the same few steps, each taking one tick of the clock: **fetch** it from the ROM, **decode** what it asks for, **execute** it in the ALU, touch **memory or I/O** if needed, and **write back** the answer. The animation below shows a real simulation of the processor doing exactly that, one clock tick per frame.

The outside world (switches, buttons, LEDs, a 7-segment display, a serial port) is reached through 256 numbered **ports** with two commands, `IN` and `OUT`. A device that needs more time simply answers "not ready yet", and the processor waits.

**Our novelty.** An int8 neural-network accelerator added to DSD-8 as an I/O peripheral. It has a pipelined multiply-accumulate unit with zero-skipping and a lookup-table activation, all attached through the existing `io_ready` handshake. The ISA, core and conformance tests remain the same, and we measure the speedup against a software shift-and-add baseline.

(see Figure 1)

<p align="center"><img src="doc/images/cpu_animation.gif" alt="Clock-by-clock animation of DSD-8 running a program" width="720"></p>

*Figure 1. DSD-8 running `sim/timing_demo.asm`, one frame per clock cycle. Highlighted blocks are the ones working in that cycle, and the strip at the bottom shows every cycle so far (red outline = an instruction finished). Generated from the RTL simulation by `scripts/make_figures.py`.*

(see Figure 2)

[![Baseline DSD-8 and the accelerator add-on](doc/images/baseline_addon.png)](doc/images/baseline_addon.png)

*Figure 2. Baseline and add-on. Left: the baseline DSD-8 that the specification fixes for every team. Right: our add-on, which sits on ports `0x50`-`0x5F` and uses the same request/ready handshake as any other device, so the core, the instruction set and the conformance tests are untouched.*

| | Baseline DSD-8 | Add-on: NN accelerator |
| --- | --- | --- |
| What it is | the processor the specification defines: 11 frozen modules, 16 instructions | a peripheral on the I/O bus: `nn_accel`, `nn_mac_pipe`, `nn_act`, `nn_lut_rom` |
| How software uses it | ordinary instructions | `OUT` operands to ports `0x50`/`0x51`, `IN` results from `0x53`-`0x5D` |
| Changes to the ISA or core | - | none; it stays locked until `0xA5` is written to `0x5F` |
| Synthesised size (Yosys, generic cells) | CPU 7,551 cells, of which 2,048 flip-flops are the 256-byte data RAM | 1,979 cells, 98 flip-flops |
| Verified by | 18 unit testbenches, 24 conformance programs, 2,000 random programs, gate-level netlist | 3 unit testbenches (10,000 random MACs), 230 Iris runs and the CNN runs, all trace-matched |
| Result | CPI 3.00 to 4.14 | **22.7x** (Iris MLP) and **14.3x** (MNIST CNN) faster than the shift-and-add software baseline |

## System Schematic

The complete system on one sheet, with:

- the board inputs;
- the processor core: instruction ROM **U1** and CPU **U2**;
- the I/O bus **U3**;
- the accelerator **U4**.

The CPU's I/O bus (`io_port`, `io_wdata`, `io_rd`, `io_wr`) runs across the sheet through U3 into U4. The responses wire back to the CPU.

(see Figure 3)

[![DSD-8 system schematic](doc/images/system_schematic.png)](doc/schematics/DSD8_System_Schematic_A2.pdf)

*Figure 3. DSD-8 system schematic.*

### Results at a glance

| Check | Result |
| --- | --- |
| Static lint (Verilator `-Wall`) | clean on both board tops |
| Synthesis (Yosys) | 0 problems, no inferred latches |
| Unit testbenches | **18 / 18 pass** |
| Whole-program conformance (reference trace vs RTL trace) | **24 / 24 identical** |
| Random programs vs reference model | **2,000 programs, 0 mismatches** (257,330 instructions) |
| Gate-level netlist (5,238 gates, 361 flip-flops) | 18 / 18 unit tests, 24 / 24 conformance, equivalence checks pass |
| Cycles per instruction | 2 to 5 per instruction; **3.00 to 4.14** measured per program |
| Accelerator speedup vs software shift-and-add | **22.7x** Iris MLP, **14.3x** MNIST CNN (40.0x and 21.8x vs repeated addition) |

<details>
<summary><b>Table of contents</b></summary>

1. [Introduction](#1-introduction)
2. [Module-by-Module Implementation and Gradual Integration](#2-module-by-module-implementation-and-gradual-integration)
3. [Team and Delegation of Tasks](#3-team-and-delegation-of-tasks)
4. [Project Implementation Gantt Chart](#4-project-implementation-gantt-chart)
5. [Tools Used](#5-tools-used)
6. [System Design Requirements](#6-system-design-requirements)
7. [Introduction to Our Additional Part: the NN Accelerator](#7-introduction-to-our-additional-part-the-nn-accelerator)
8. [Process of Development](#8-process-of-development)
9. [Execution of Instructions: Timing Diagrams](#9-execution-of-instructions-timing-diagrams)
10. [Reported Bugs and How They Were Resolved](#10-reported-bugs-and-how-they-were-resolved)
11. [Test Bench Design Strategy](#11-test-bench-design-strategy)
12. [Performance on Our Design Testbenches](#12-performance-on-our-design-testbenches)
13. [Performance on Other Testbenches](#13-performance-on-other-testbenches)
14. [Performance Analysis: CPI, Bottlenecks and Improvements](#14-performance-analysis-cpi-bottlenecks-and-improvements)
15. [Key Takeaways, Challenges and Lessons Learned](#15-key-takeaways-challenges-and-lessons-learned)
16. [Software Toolchain and Demos](#16-software-toolchain-and-demos)
17. [Getting Started](#getting-started)
18. [Repository Layout](#repository-layout)
19. [References](#references)

</details>

---

## 1. Introduction

You cannot judge a processor's correctness by looking at waveforms: it has more reachable states than anyone could inspect. This project therefore treats processor design as two equally weighted problems:

1. **Build** a machine that implements a frozen instruction set exactly.
2. **Prove** that it does. Run the same program on the design and on an independent reference model, print one line per retired instruction from each, and compare. The first line that differs identifies the faulty instruction and the cycle on which it went wrong.

DSD-8 is deliberately small:

- sixteen opcodes in five 16-bit instruction formats;
- four condition flags (Z, N, C, V);
- no multiply, stack or add-immediate.

### Instruction-set summary (frozen)

**Format.** 16-bit instructions; opcode `[15:12]`. **5 formats:** **R** (`rd`,`rs1`,`rs2`); **I** (`rd`,`imm8`); **M** (`rd`,`rs1`); **J** (`cond`,`addr9`); **P** (`rd/rs`,`io_dir`,`port`). Registers `R0..R7`. Flags **Z N C V**. **I**-format immediates unsigned `0..255` (encode negative int8 two's-complement); `MOV`/`NOT` assembler pseudo ops. 

| Op | Instr | Meaning | Op | Instr | Meaning |
|--:|---|---|--:|---|---|
| `0x0` | `NOP` | no operation | `0x8` | `XOR` | bitwise xor + flags |
| `0x1` | `LDI` | `rd ← imm8` | `0x9` | `SHL` | shift left + flags |
| `0x2` | `LD` | `rd ← DMEM[R[rs1]]` | `0xA` | `SHR` | shift right + flags |
| `0x3` | `ST` | `DMEM[R[rs1]] ← rs2` | `0xB` | `CMP` | compare + flags |
| `0x4` | `ADD` | `rd ← rs1+rs2` + flags | `0xC` | `JMP` | jump `addr9` |
| `0x5` | `SUB` | `rd ← rs1-rs2` + flags | `0xD` | `Bcc` | `BEQ/BNE/BCS/BCC/BMI/BPL/BVS/BVC` |
| `0x6` | `AND` | bitwise and + flags | `0xE` | `IN`/`OUT` | I/O + `io_ready` |
| `0x7` | `OR` | bitwise or + flags | `0xF` | `HLT` | halt |

That makes it easy to understand completely, but slow at arithmetic-heavy work. This weakness motivated our additional part: a hardware MAC accelerator reached through ordinary IN/OUT instructions.

**Objectives**

1. Implement the eleven frozen modules with their exact port lists, in lint-clean, latch-free Verilog.
2. Choose and justify a microarchitecture, and produce its control-signal table.
3. Produce a cycle-accurate retire trace that matches the reference model for every program.
4. Build a self-checking unit testbench for every module, including a 10,000-vector random ALU test with corner-case coverage.
5. Design, attach and verify an additional hardware block: the NN accelerator.
6. Quantify performance (CPI, bottlenecks) and reflect on the development process.

---

## 2. Module-by-Module Implementation and Gradual Integration

The port lists were frozen, so each owner built and unit-tested their modules in isolation.

| Module | Owner | Implementation | Unit TB |
| --- | :-: | --- | --- |
| `prog_counter` | A | 9-bit register; `pc_load` selects `branch_addr`, otherwise PC+1 | `tb_prog_counter.v` |
| `instr_memory` | A | 512 x 16 combinational ROM | `tb_instr_memory.v` |
| `instr_decoder` | A | pure field slicing | `tb_instr_decoder.v` |
| `register_file` | B | 8 x 8, synchronous write, two combinational reads | `tb_register_file.v` |
| `alu` | B | 9-bit add/sub; V from sign bits; shifted-out bit to C | `tb_alu.v` (10k random) |
| `flags_reg` | B | `{Z,N,C,V}`, written when `flags_we` | `tb_flags_reg.v` |
| `data_memory` | C | 256 x 8, synchronous write, combinational read | `tb_data_memory.v` |
| `control_unit` | C | six-state FSM; branch decision; MEM_IO stall | `tb_control_unit.v` |
| `io_bus` | C | local ports, accelerator decode, peripheral forwarding | `tb_io_bus.v` |
| `dsd8_cpu` | all | IR, write-back mux, IN/OUT qualification, DMEM valid vector, trace outputs | `tb_cpu.v`, `tb_reset_halt.v` |
| board tops and drivers | A, B | `dsd8_top(_uart)` (A); `seg7_driver`, `board_peripherals` (B) | `tb_dsd8_top.v`, `tb_seg7_driver.v`, `tb_board_peripherals.v` |
| NN accelerator | B | `nn_accel`, `nn_mac_pipe`, `nn_act`, `nn_lut_rom` | `tb_nn_accel.v`, `tb_nn_mac.v`, `tb_nn_act.v` |

**Module pictures.** Click a module to open its schematic sheet; click the picture for the full-size image. The sheets are drawn from the gate-level netlist in [`gate_level/`](gate_level/), which is checked against the RTL (see [Gate-level implementation](#gate-level-implementation) below); all eight are in [the gate-level PDF](doc/schematics/DSD8_Gate_Level_Schematics.pdf).

<details>
<summary><b>System top level</b> (<code>dsd8_top</code>): ROM, CPU, I/O bus, accelerator and board pins (sheet 1)</summary>

[![Sheet 1, system top level](doc/images/modules/sheet1_system.png)](doc/images/modules/sheet1_system.png)

The board top connects the instruction ROM to the CPU's fetch port and the CPU's I/O bus to `io_bus`, which fans out to the switches, buttons, LEDs, the 7-segment driver, the peripherals and the accelerator.
</details>

<details>
<summary><b>CPU datapath</b> (<code>dsd8_cpu</code>): how the modules are wired, write-back mux, IN/OUT qualification (sheet 2)</summary>

[![Sheet 2, CPU datapath](doc/images/modules/sheet2_cpu_datapath.png)](doc/images/modules/sheet2_cpu_datapath.png)

`dsd8_cpu` holds the IR and `ir_pc`, chooses what is written back to the register file (`wb_sel`: ALU, data memory, immediate or I/O), and turns the control unit's generic I/O request into `io_rd` or `io_wr` using the instruction's direction bit.
</details>

<details>
<summary><b>Fetch</b> (<code>prog_counter</code>, IR, <code>ir_pc</code>): owner A (sheet 3)</summary>

[![Sheet 3, program counter and instruction register](doc/images/modules/sheet3_pc_ir.png)](doc/images/modules/sheet3_pc_ir.png)

The 9-bit PC either counts up by one or loads `branch_addr`. The IR and `ir_pc` load only on a sequential fetch (`pc_en & ~pc_load`), so the decoder always sees a stable instruction and the trace reports the right address.
</details>

<details>
<summary><b>ALU</b> (<code>alu</code>): owner B (sheet 4)</summary>

[![Sheet 4, ALU](doc/images/modules/sheet4_alu.png)](doc/images/modules/sheet4_alu.png)

A 9-bit adder does ADD and SUB (SUB adds the inverted operand plus one, so C = 1 means no borrow). V comes from the operand and result sign bits; shifts put the bit that falls out into C. 265 gates, no flip-flops.
</details>

<details>
<summary><b>Register file and flags</b> (<code>register_file</code>, <code>flags_reg</code>): owner B (sheet 5)</summary>

[![Sheet 5, register file and flags](doc/images/modules/sheet5_regfile_flags.png)](doc/images/modules/sheet5_regfile_flags.png)

Eight 8-bit registers with one synchronous write port and two combinational read ports; the 4-bit flags register (Z N C V) is written only when `flags_we` is high.
</details>

<details>
<summary><b>Control unit</b> (<code>control_unit</code>): owner C (sheet 6)</summary>

[![Sheet 6, control unit](doc/images/modules/sheet6_control_unit.png)](doc/images/modules/sheet6_control_unit.png)

A six-state FSM (3 flip-flops). The opcode decides which states an instruction visits; MEM_IO repeats while `io_ready` is low; the branch condition is one of eight AND terms on the flags. 153 gates.
</details>

<details>
<summary><b>I/O bus and data memory</b> (<code>io_bus</code>, <code>data_memory</code> valid bits): owner C (sheet 7)</summary>

[![Sheet 7, I/O bus and data-memory valid array](doc/images/modules/sheet7_io_bus_dmem.png)](doc/images/modules/sheet7_io_bus_dmem.png)

`io_bus` decodes the port number: local registers (switches, buttons, LEDs, 7-segment), the accelerator range `0x50`-`0x5F`, and everything else forwarded to the peripherals. It returns `io_ready` only while a request is active. The 256 valid bits make unwritten data-memory bytes read as `0x00` after every reset.
</details>

<details>
<summary><b>NN accelerator</b> (<code>nn_accel</code>, <code>nn_mac_pipe</code>, <code>nn_act</code>, <code>nn_lut_rom</code>): owner B (sheet 8)</summary>

[![Sheet 8, NN accelerator](doc/images/modules/sheet8_nn_accel.png)](doc/images/modules/sheet8_nn_accel.png)

The add-on: port decode and lock, the three-stage MAC pipeline with zero-skip, requantisation and the activation look-up tables. Described in detail in the accelerator section.
</details>

**Gradual integration.** Each step proved one new path through the machine, so a failure could only come from what had just been added:

1. **NOP and HLT:** fetch, PC increment and trace timing.
2. **LDI:** register-file write and the immediate write-back input.
3. **JMP:** the branch path; retire before the PC moves.
4. **ALU and CMP:** operand routing and flag timing (the D3 bypass was added here).
5. **LD and ST:** data-memory addressing.
6. **IN and OUT:** the handshake, first with zero-wait ports, then with SLOW_ECHO's random stalls.
7. **Whole programs:** the specification samples, then our directed suite.

(see Figure 4)

![Verification flow used at every integration step](doc/images/verification_flow.png)

*Figure 4. Verification flow used at every integration step.*

### Gate-level implementation

The verified RTL was rebuilt as a **structural gate-level netlist** ([`gate_level/`](gate_level/)) using only AND, OR, NOT, XOR, XNOR and NOR primitives plus one D flip-flop cell. The module names and ports are the same as the RTL, so it drops into the existing testbenches unchanged. The ROM, RAM and accelerator stay as macros.

| Block | Gates | Flip-flops |
| --- | --: | --: |
| ALU | 265 | 0 |
| Control unit | 153 | 3 |
| Program counter | 98 | 9 |
| Register file | 795 | 64 |
| Flags register | 20 | 4 |
| I/O bus (excluding accelerator) | 224 | 24 |
| **Whole CPU** | **5,238** | **361** |

**Netlist of the baseline.** The gate-level files in [`gate_level/`](gate_level/) are the netlist of the baseline CPU: `gl_alu.v`, `gl_control_unit.v`, `gl_prog_counter.v`, `gl_register_file.v`, `gl_flags_reg.v`, `gl_io_bus.v` and `gl_dsd8_cpu.v` replace their RTL modules one-for-one. They pass the same tests as the RTL:

| Gate-level check | Command | Result |
| --- | --- | --- |
| unit testbenches with the gate-level modules swapped in | `python3 gate_level/run_gl_unit_tests.py` | 18 / 18 |
| whole-program conformance on the gate-level CPU | `python3 gate_level/run_gl_conformance.py` | 24 / 24 traces identical |
| ALU against the RTL, every input combination | `sh gate_level/run_gl_equiv.sh` | 2^20 cases equal |
| control unit in lock-step with the RTL, random stimulus | `sh gate_level/run_gl_equiv.sh` | 2,000,000 cycles, 0 mismatches |

Yosys also synthesises the RTL to generic cells, which separates the baseline from the add-on:

| Block (flattened, `synth`) | Cells | of which flip-flops |
| --- | --: | --: |
| `dsd8_cpu` (baseline core, including the 256 x 8 data RAM) | 7,551 | 2,415 (2,048 are the data RAM) |
| `io_bus` without the accelerator (`NN_ENABLE = 0`) | 104 | 24 |
| `nn_accel` (add-on) | 1,979 | 98 |

(see Figure 5)

[![Gate-level ALU, sheet 4 of 8](doc/images/gate_level_alu.png)](doc/schematics/DSD8_Gate_Level_Schematics.pdf)

*Figure 5. Gate-level ALU, sheet 4 of 8.*

### Yosys RTL synthesis (applied)

Synthesis was run, not only lint/simulation. `instr_memory` is synthesisable as it stands (with `SYNTHESIS` defined it uses a constant `$readmemh(IMAGE)`; `$value$plusargs` is simulation-only, fix R1). Both board tops, `dsd8_top` and `dsd8_top_uart`, synthesise with `yowasp-yosys` and `synth` with no latches (`select -assert-none t:$dlatch`). Full `dsd8_top` was also synthesized with **Yosys 0.71+** (`yosys`; LibreLane bundles Yosys 0.62 for GDS-II): 

```yosys
read_verilog rtl/*.v
hierarchy -check -top dsd8_top
synth -top dsd8_top -flatten
opt_clean -purge
tee -o synth_stat.txt stat
write_verilog -noattr -noexpr -nohex -nodec dsd8_top_synth.v
show -format dot -prefix dsd8_top_overview dsd8_top
```

Reproducible script `gds/dsd8/yosys/synth_dsd8.ys`. Artifacts (also verified `make lint`, `make test`, `make conformance`): `gds/dsd8/yosys/yosys_synth.log`, `synth_stat.txt`, `dsd8_top_synth.v`. 
- **Original `make lint`** uses Verilator `-Wall`. 
- **Yosys `synth`** reports no inferred latches; `design__inferred_latch__count=0`. 
- **Output gate-level netlist** `dsd8_top_synth.v`. 
- Synthesis counts shown in `synth_stat.txt`. 

**MAC synthesis diagram.** The `nn_mac_pipe` synthesized logic diagram (rendered by Yosys `show` + Graphviz from `proc; opt`) shows stage-1 registers → `$mul` → `prod_s2` → `$add`/`acc_r`, `v1/v2/v3`, `a_s1/w_s1`, `prod_s2`, `acc_r`, `clr`, `start`, `a`,`w`, `zero`. 

(see Figure 6)

![Yosys-synthesized `nn_mac_pipe` logic diagram](doc/images/yosys_nn_mac_pipe.png)

*Figure 6. Yosys-synthesized `nn_mac_pipe` logic diagram.*

**GDS-II** `dsd8_top` then uses Nix + LibreLane + sky130A `scripts/run_gds.sh`; final `gds/dsd8/final_gds/dsd8_top.gds`, `metrics.json`; DRC/LVS/antenna PASSED. Full GDS-II stage-by-stage commands in `GDS-II_GUIDE.md`. The GDS-II run (2 December) was made before the review fixes R1-R11 were applied to the RTL, so it must be re-run with `scripts/run_gds.sh` to reflect the current design. 

---

## 3. Team and Delegation of Tasks

The specification assigns the eleven frozen modules to three owners, so the team can work in parallel behind frozen interfaces. Each owner is examined individually on their modules at the oral defence.

| Member | Role | Core modules | Additional responsibilities |
| --- | --- | --- | --- |
| **Areeb Ur Rehman Memon** | A - Fetch | `prog_counter`, `instr_memory`, `instr_decoder` | instruction register and `ir_pc` scheme in `dsd8_cpu`; top-level wiring (`dsd8_top`); report |
| **Hamadullah Bijarani** | B - Datapath | `register_file`, `alu`, `flags_reg` | accelerator RTL (`nn_accel`, `nn_mac_pipe`, `nn_act`, `nn_lut_rom`) and its testbenches; repository, build flow and CI; project website |
| **Sarang Haider Khoso** | C - Memory, I/O, Control | `data_memory`, `control_unit`, `io_bus` | six-state FSM and branch logic; request/ready handshake; accelerator port decoding in `io_bus` |
| **Whole team** | - | `dsd8_cpu` integration | design review and fixes, gate-level netlist and schematics, video and defence preparation |

<table align="center">
<tr>
<td align="center"><img src="doc/team/areeb.jpg" width="160" alt="Areeb Ur Rehman Memon"><br><b>Areeb Ur Rehman Memon</b><br>A - Fetch and top level</td>
<td align="center"><img src="doc/team/hamadullah.jpg" width="160" alt="Hamadullah Bijarani"><br><b>Hamadullah Bijarani</b><br>B - Datapath and accelerator</td>
<td align="center"><img src="doc/team/sarang.jpg" width="160" alt="Sarang Haider Khoso"><br><b>Sarang Haider Khoso</b><br>C - Memory, I/O and control</td>
</tr>
</table>

**Who wrote what.** Every file has one owner, who wrote it, tests it and answers for it at the defence. The owner is also named in a comment at the top of each RTL file.

| Owner | RTL | Testbenches | Other |
| --- | --- | --- | --- |
| **A - Areeb** | `prog_counter.v`, `instr_memory.v`, `instr_decoder.v`; in `dsd8_cpu.v` the IR / `ir_pc` load and the HLT branch address; `dsd8_top.v`, `dsd8_top_uart.v` | `tb_prog_counter.v`, `tb_instr_memory.v`, `tb_instr_decoder.v`, `tb_cpu.v`, `tb_dsd8_top.v` | review fixes R1, R5, R7; README and report |
| **B - Hamadullah** | `register_file.v`, `alu.v`, `flags_reg.v`, `nn_accel.v`, `nn_mac_pipe.v`, `nn_act.v`, `nn_lut_rom.v`, `seg7_driver.v`, `board_peripherals.v` | `tb_register_file.v`, `tb_alu.v`, `tb_flags_reg.v`, `tb_nn_*.v`, `tb_seg7_driver.v`, `tb_board_peripherals.v` | review fixes R2, R3; NN/CNN demo software; input demo; build flow, CI; website |
| **C - Sarang** | `data_memory.v`, `control_unit.v`, `io_bus.v`; in `dsd8_cpu.v` the I/O qualification and the data-memory valid bits | `tb_data_memory.v`, `tb_control_unit.v`, `tb_io_bus.v`, `tb_reset_halt.v` | review fixes R4, R6, R11; conformance programs |

Work was merged through pull requests ([#1](../../pull/1) to [#6](../../pull/6)). A pre-push hook runs `make lint` and `make test`, so a change that broke another member's module could not reach the shared branch.

---

## 4. Project Implementation Gantt Chart

M1-M6 are the specification's graded milestones. Bar end dates are merge dates from the Git history.

```mermaid
gantt
    title DSD-8 project schedule
    dateFormat  YYYY-MM-DD
    axisFormat  %d %b

    section Whole team
    Kick-off and spec study M1          :done, t1, 2026-10-19, 2026-10-26
    Core integration and conformance    :done, t2, 2026-11-09, 2026-11-17
    Website and report M6               :done, t3, 2026-11-16, 2026-11-29
    Design review fixes R1-R11          :done, t4, 2026-11-24, 2026-11-26
    Gate-level netlist and schematics   :done, t5, 2026-11-29, 2026-12-01

    section A - Areeb
    Fetch modules                       :done, a1, 2026-10-27, 2026-11-10
    dsd8_cpu and dsd8_top               :done, a2, 2026-11-02, 2026-11-10

    section B - Hamadullah
    Repository and build flow           :done, b1, 2026-10-23, 2026-10-26
    Accelerator RTL and unit TBs        :done, b2, 2026-10-26, 2026-10-29
    Datapath modules M2                 :done, b3, 2026-10-27, 2026-11-10
    Accelerator workloads               :done, b4, 2026-11-14, 2026-11-18
    CI workflows and lint               :done, b5, 2026-11-17, 2026-11-20

    section C - Sarang
    Memory, I/O bus, control unit       :done, c1, 2026-11-02, 2026-11-12

    section Milestones
    M1                                  :milestone, m1, 2026-10-26, 0d
    M2 and M3                           :milestone, m2, 2026-11-10, 0d
    M4                                  :milestone, m4, 2026-11-13, 0d
    M5                                  :milestone, m5, 2026-11-17, 0d
    M6                                  :milestone, m6, 2026-12-01, 0d
```

| Milestone | Requirement | Status |
| --- | --- | --- |
| M1 | team, ownership, block diagram, control-signal table, CI | Done |
| M2 | `alu`, `register_file`, `instr_decoder` + unit TBs; 10k-vector ALU test | Done |
| M3 | core integrated and fetching; trace format correct | Done |
| M4 | test groups T1-T4 passing; bug log | Done |
| M5 | all conformance; verification report; partner review | 24/24 on our suite; official suite pending |
| M6 | final repository, report, presentation, defence | Done |

---

## 5. Tools Used

| Tool | How we used it |
| --- | --- |
| **ModelSim** | GUI simulation and waveform debugging. When a unit testbench failed, we stepped `control_unit` cycle by cycle and watched `state`, `pc_en` and `retire`. |
| **Visual Studio Code** | Editor for all Verilog and scripts, with a Verilog extension for highlighting and lint-on-save; integrated terminal for `make`; Git diff review before every pull request |
| **EDA Playground** | Browser-based quick experiments on single modules (e.g. the 9-bit carry trick for subtraction) and sharing a minimal failing case as a link |
| Icarus Verilog 12 | Runs every testbench and the conformance harness |
| Verilator `--lint-only -Wall` | Static lint: latches, width mismatches, unused signals |
| Yosys | Synthesis check of both board tops; gate counts of the gate-level netlist |
| GTKWave | Viewing VCD waveforms |
| Software toolchain | assembler and reference simulators, described in [Section 16](#16-software-toolchain-and-demos) |
| GNU Make, Git hooks, GitHub Actions | One-command checks locally (`make all`) and on every push/PR (`.github/workflows/ci.yml`) |

---

## 6. System Design Requirements

The architecture is frozen by the specification and is identical for every team. In the table, Rn refers to the specification's numbered requirements.

| Property | Value |
| --- | --- |
| Data / instruction width | 8 / 16 bits; opcode always in `IR[15:12]` |
| Registers (R1, R2) | `R0`-`R7`, 8 bits, all general purpose |
| Program counter | 9 bits (512 words), wraps |
| Instruction memory (R4) | 512 x 16 ROM, loaded from a hex image |
| Data memory (R5, R16) | 256 x 8; reads `0x00` before the first write |
| I/O (R11, R19-R21) | 256 ports via IN/OUT; request/ready handshake; unmapped reads return `0x00` |
| Flags (R3) | Z, N, C, V; written only by ADD, SUB, AND, OR, XOR, SHL, SHR, CMP |
| Reset (R6, R7) | synchronous, active-low `rst_n` clears PC, registers, flags and data memory |
| Halt (R8, R9) | HLT stops the PC and holds `halted` until reset |
| Structure (R12, R13, R22, R23) | eleven named modules with frozen ports; one trace line per retired instruction |
| Verification (R24, R25) | unit TB for every module; >= 10,000 random ALU vectors with corner coverage |

(see Figure 7)

<p align="center"><img src="doc/images/instruction_formats.png" alt="Instruction formats" width="700"></p>

*Figure 7. Instruction formats.*

**Notation used in the formats and tables**

| Symbol | Meaning |
| --- | --- |
| `opcode` | bits `[15:12]`, which instruction this is (`0x0`-`0xF`) |
| `rd` | bits `[11:9]`, destination register number (0-7). For `ST` and `OUT` the same field names the register that is *read* (the data to store or send) |
| `rs1`, `rs2` | bits `[8:6]` and `[5:3]`, source register numbers |
| `imm8` | bits `[7:0]`, an 8-bit constant inside the instruction (0-255; a negative int8 is written as its two's-complement byte) |
| `addr9` | bits `[8:0]`, an absolute instruction address (0-511) |
| `cond` | bits `[11:9]` of a branch: 0 EQ, 1 NE, 2 CS, 3 CC, 4 MI, 5 PL, 6 VS, 7 VC |
| `dir` | bit 8 of `IN`/`OUT`: 0 = IN (port to register), 1 = OUT (register to port) |
| `port8` | bits `[7:0]`, the I/O port number (0-255) |
| `R[n]` | the value in register n |
| `DMEM[a]` | the data-memory byte at address a |
| `<-` | "is written with" |
| `Z N C V` | flags: Zero, Negative (bit 7), Carry (C = 1 means no borrow for SUB/CMP), oVerflow (signed) |
| `0`, `000`, `000000` | bits that must be zero |

**Each format, decoded from a real instruction word** (all words are from `sim/timing_demo.asm`, the program in the timing diagrams):

| Format | Used by | Example | Binary, split into fields | Fields | What the processor does |
| --- | --- | --- | --- | --- | --- |
| **R** (register) | ADD, SUB, AND, OR, XOR, SHL, SHR, CMP | `4650` = `ADD R3, R1, R2` | `0100 011 001 010 000` | opcode 4, rd 3, rs1 1, rs2 2 | `R[3] <- R[1] + R[2]`, flags written. CMP (`B050` = `1011 000 001 010 000`) uses rs1/rs2 the same way but writes no register |
| **I** (immediate) | LDI | `1205` = `LDI R1, 5` | `0001 001 0 00000101` | opcode 1, rd 1, imm8 `0x05` | `R[1] <- 0x05`, flags unchanged |
| **M** (memory) | LD, ST | `2B00` = `LD R5, [R4]`; `3700` = `ST [R4], R3` | `0010 101 100 000000`; `0011 011 100 000000` | rd 5 / data reg 3, rs1 = address reg 4 | LD: `R[5] <- DMEM[R[4]]`; ST: `DMEM[R[4]] <- R[3]` |
| **J** (jump) | JMP, Bcc | `D006` = `BEQ 0x006`; `C00E` = `JMP 0x00E` | `1101 000 000000110`; `1100 000 000001110` | cond 0 (EQ), addr9 `0x006` | BEQ: if Z = 1 then PC <- `0x006`. JMP ignores `cond` and always jumps |
| **P** (port) | IN, OUT | `EB40` = `OUT 0x40, R5`; `EC40` = `IN R6, 0x40` | `1110 101 1 01000000`; `1110 110 0 01000000` | reg 5 / 6, dir 1 / 0, port `0x40` | OUT: port `0x40` <- `R[5]`; IN: `R[6]` <- port `0x40`; both wait for `io_ready` |
| (none) | NOP, HLT | `0000`, `F000` | `0000 ...`, `1111 ...` | opcode only | do nothing / stop with the PC on the HLT |

| Op | Instruction | Operation | Flags |
| :-: | --- | --- | :-: |
| 0 | `NOP` | none | - |
| 1 | `LDI Rd, imm8` | `R[rd] <- imm8` | - |
| 2 | `LD Rd, [Rs1]` | `R[rd] <- DMEM[R[rs1]]` | - |
| 3 | `ST [Rs1], Rs2` | `DMEM[R[rs1]] <- R[rs2]` | - |
| 4 / 5 | `ADD / SUB Rd, Rs1, Rs2` | 9-bit add; SUB = a + ~b + 1 | Z N C V |
| 6-8 | `AND / OR / XOR Rd, Rs1, Rs2` | bitwise | Z N, C = V = 0 |
| 9 / A | `SHL / SHR Rd, Rs1` | shift by one (SHR logical) | Z N, C = bit out |
| B | `CMP Rs1, Rs2` | flags of Rs1 - Rs2, no write | Z N C V |
| C | `JMP addr9` | absolute jump | - |
| D | `BEQ BNE BCS BCC BMI BPL BVS BVC addr9` | conditional branch | - |
| E | `IN Rd, port` / `OUT port, Rs` | I/O transfer (bit 8 = direction) | - |
| F | `HLT` | stop, assert `halted` | - |

> [!NOTE]
> For SUB and CMP, `{C, result} = a + ~b + 1`, so **C = 1 means no borrow** (a >= b unsigned). This convention is the most common source of mistakes; test `x09_sub_borrow` checks it.

| Port | Access | Device |
| --: | :-: | --- |
| `0x00` / `0x01` | R | slide switches / push buttons |
| `0x02` | W | LEDs |
| `0x10` / `0x11` | W | 7-segment value / digit enable |
| `0x20`-`0x22` | R/W | UART TX, RX, status |
| `0x30` / `0x31` | R/W | timer |
| `0x40` | R/W | SLOW_ECHO (0-7 wait cycles) |
| `0x50`-`0x5F` | R/W | NN accelerator |

---

## 7. Introduction to Our Additional Part: the NN Accelerator

Neural-network inference is dominated by multiply-accumulate operations, and DSD-8 has no multiply instruction: even the specification's 13 x 7 example retires 51 instructions. Our additional part is a hardware MAC engine on the existing I/O bus, reached with ordinary OUT/IN instructions, with **no change to the instruction set**.

(see Figure 8)

<p align="center"><img src="doc/images/nn_accelerator.png" alt="NN accelerator datapath" width="800"></p>

*Figure 8. NN accelerator datapath.*

**Hardware** (`rtl/nn_accel.v`, `nn_mac_pipe.v`, `nn_act.v`, `nn_lut_rom.v`):

- **Port decoding:** `io_bus` routes ports `0x50`-`0x5F` to the accelerator.
- **Lock:** locked after reset until `0xA5` is written to `0x5F`. Programs that do not use the accelerator see an unchanged DSD-8.
- **MAC pipeline:** writing an activation to `0x50`, then a weight to `0x51`, starts one signed 8 x 8 MAC in a three-stage pipeline.
- **Zero skipping:** a multiply with a zero operand is skipped and counted.
- **Accumulator:** 24 bits, wraps on overflow.
- **Results:** read raw, requantised (arithmetic right shift, saturated to int8), or through one of four 256-entry activation tables (ReLU, sigmoid, offset binary, tanh).
- **Bus modes:** the `NN_POSTED` parameter selects blocking or posted writes. Dependent reads are hazard-safe in both modes.

| Port | Name | Access | Function |
| --: | --- | :-: | --- |
| `0x50` | `NN_A` | W | signed int8 activation |
| `0x51` | `NN_W` | W | signed int8 weight; starts one MAC |
| `0x52` | `NN_CTRL` | W | bit 0 clears accumulator, bit 1 clears counters |
| `0x53`-`0x55` | `NN_ACC0-2` | R | accumulator bytes |
| `0x56` / `0x57` | `NN_SHIFT` / `NN_QOUT` | W / R | requantisation shift / `sat8(acc >>> shift)` |
| `0x58` / `0x59` | `NN_LUT_SEL` / `NN_ACT` | W / R | activation bank / activated result |
| `0x5A` / `0x5B` | `NN_LUT_IDX` / `NN_LUT_VAL` | W / R | direct table look-up |
| `0x5C` / `0x5D` | `NN_SKIPCNT` / `NN_MACCNT` | R | skipped / executed MACs |
| `0x5F` | `NN_KEY` | R/W | write `0xA5` to unlock; read busy/unlocked |

### MAC structure in hardware (clock level)

`nn_mac_pipe` is a **3-stage signed int8 multiply-accumulate pipeline** (see Figure 8 and Figure 6), not a software multiply. One `start` pulse carries one `(a,w)` pair into stage 1; pairs can enter back-to-back while pipeline is busy, subject to `io_ready`. `a`/`w` are **two's-complement int8**. A pair is **zero-skipped** when `a==0 || w==0`. 

```
// stage 1: capture                          stage 2: multiply              stage 3: accumulate
a_s1 <= a;  w_s1 <= w;  v1 <= start && !zero
prod_s2 <= $signed(a_s1) * $signed(w_s1);    v2
acc_r   <= acc_r + {{8{prod_s2[15]}}, prod_s2};   v3   // prod_s2 sign-extended to 24 bits
```
Actual `prod_s2` width is **signed 16-bit**; `acc_r` is **signed 24-bit wrapping**. `clr` clears `acc_r`. `busy = v1|v2|v3`. `zero` suppresses both multiplication work and accumulation. 

**Pipeline schedule (non-zero pair):**

| Cycle | Stage 1 | Stage 2 | Stage 3 |
|------:|---------|---------|---------|
| `k`   | latch `a`,`w` | — | — |
| `k+1` | next pair | `prod_s2 <= a_s1 * w_s1` | — |
| `k+2` | next pair | next product | `acc_r <= acc_r + prod_s2` |

### `nn_accel` drives the MAC

`nn_accel` maps **OUT/IN** bytes onto `nn_mac_pipe`; no instruction-set change. 

1. Write `0xA5` to `NN_KEY` (`0x5F`). 
2. `OUT NN_A (0x50), a` latches `a_reg`. 
3. `OUT NN_W (0x51), w` triggers one MAC with `w=io_wdata`, `a=a_reg`. `mac_start = unlocked && io_wr && io_ready && port==0x51 && !zero`. 
4. `zero = (a_reg==0) || (w==0)`. Zero pairs are counted in `NN_SKIPCNT`; non-zero in `NN_MACCNT`. 
5. `NN_CTRL` `0x52`: bit0 `acc_clr`, bit1 clear counters. 
6. **`NN_POSTED=0` blocking:** `NN_W` `io_ready` waits `!busy` (zero pairs are always ready); CPU can't write next pair while pipe has work. **`NN_POSTED=1` posted:** `NN_W` `io_ready=1`; `mac_start` can pulse while `busy`; no external queue is added; the pipeline accepts `start` pulses when emitted; **dependent reads** (`NN_ACC*`,`NN_QOUT`,`NN_ACT`,`NN_SKIPCNT`,`NN_MACCNT`,`NN_CTRL`,`NN_KEY`,...) remain hazard-safe. `NN_CTRL` `io_ready` waits `!busy`. `NN_ACC*`/`NN_QOUT`/`NN_ACT` wait `!busy`. 

### Requantization + activation (`nn_act` + `nn_lut_rom`)

```
shifted = $signed(acc) >>> shift          // shift = NN_SHIFT[3:0], 0..15
sat     = sat8(shifted)                   // signed saturation to -128..127
qout    = sat                             // NN_QOUT
act     = LUT[NN_LUT_SEL][sat]            // NN_ACT; also direct LUT read NN_LUT_IDX/NN_LUT_VAL
```
**LUT banks** `0` ReLU, `1` sigmoid (scaled), `2` offset-binary identity, `3` tanh. LUTs are **ROM**, generated; not trained hardware; no floating point. 

### How MACs build NN inference

- **Dot product / FC layer:** `acc` accumulates `Σ a_i·w_i`; `NN_CTRL` clears accumulator; stream `NN_A`,`NN_W`; `NN_W` adds `a_i·w_i`. Then `NN_QOUT`/`NN_ACT` read output. 
- **ReLU/sigmoid/tanh** etc. activation uses `NN_LUT_SEL`. **Requantization** uses power-of-two `NN_SHIFT`. 
- **Small MLP** verified: **4-6-3 int8 Iris**; `a0`/`a2`/`a4`; **4-class CNN** `8x8→conv3x3→ReLU→maxpool→FC`; `a0`/`a2`. 
- **Fewer cycles:** hardware MAC + pipeline + **zero-skipping** + LUT + **unrolled** (`a4`) against the software **shift-and-add baseline (b1)**: **22.7x** on the Iris MLP. Against the slower repeated-addition baseline (b0) it is 40.0x. These are speedups over this processor running software, **not** over a GPU or desktop CPU.
- **Scope:** int8 inference only, with the four built-in activations; no training and no floating point.

### Memory budget: where the weights live

DSD-8 has 512 words of instruction ROM and 256 bytes of data RAM, and the accelerator itself stores **no weights**: it holds one activation byte, a 24-bit accumulator and a few control registers. A neural network's coefficients therefore have to come from somewhere else, and that limits the size of network that fits. The NN and CNN programs are **demonstrations** that the accelerator works and how much faster it is; they are not meant to show that DSD-8 can hold a real-sized network.

| Demo | Parameters | Where the weights are kept | Program size (of 512 words) | Data RAM used (of 256 bytes) |
| --- | --- | --- | --- | --- |
| Iris 4-6-3 MLP | 51 int8 values (bias folded in as a 5th / 7th input) | inside the program, as `LDI` immediates | a4 303, a2 253, a0 258; software b1 434, b0 388 | inputs, hidden layer, scratch |
| MNIST 0-3 CNN (8x8 image, 4 kernels 3x3, FC 36x4) | 188 int8 values + a 64-byte image per sample | **streamed in** through a simulation-only peripheral (`sim/cnn_periph.v`, ports `0x45`/`0x46`); the FC weights are used as they arrive and never stored | a2 233, a0 239; software b1 510, b0 388 | image 64 B, conv weights 40 B, row buffers, 36 pooled features, logits |

So the Iris network fits entirely in DSD-8's own memories, and the CNN only fits because its data arrives through the I/O bus. A larger network on the board would need the same idea in hardware: a weight memory (for example a ROM or serial flash behind its own port) that streams coefficients into `NN_W` through the existing handshake. We have not built that; the CNN stream exists only in simulation, and no RTL file was changed for it.

---

## 8. Process of Development

**Microarchitecture.** The specification allows single-cycle, multi-cycle or pipelined designs. We chose a **multi-cycle FSM** for three reasons:

- each instruction gets separate phases that map one-to-one onto the control-signal table;
- the critical path stays short (no memory access and ALU operation in the same cycle);
- `retire` is asserted in exactly one state per instruction.

Instructions that need no memory or I/O skip states.

(see Figure 9)

![DSD-8 block diagram](doc/images/block_diagram.png)

*Figure 9. DSD-8 block diagram.*

(see Figure 10)

![Control-unit state machine; red transitions assert retire](doc/images/control_fsm.png)

*Figure 10. Control-unit state machine; red transitions assert retire.*

**Control-signal table** (F FETCH, D DECODE, E EXECUTE, M MEM_IO, WB WRITEBACK; `*` repeats while `io_ready = 0`):

| Instr | Path | `rf_we` | `mem_we` | `flags_we` | `wb_sel` | `pc_load` | Retires | Cycles |
| --- | --- | --- | --- | --- | --- | --- | --- | :-: |
| NOP | F D | 0 | 0 | 0 | - | 0 | D | 2 |
| HLT | F D -> HALTED | 0 | 0 | 0 | - | 1 (own addr) | D | 2 |
| LDI | F D E WB | WB | 0 | 0 | IMM | 0 | WB | 4 |
| ALU, shifts | F D E WB | WB | 0 | E | ALU | 0 | WB | 4 |
| CMP | F D E | 0 | 0 | E | - | 0 | E | 3 |
| JMP / Bcc | F D E | 0 | 0 | 0 | - | 1 / if taken | E | 3 |
| LD | F D E M WB | WB | 0 | 0 | DMEM | 0 | WB | 5 |
| ST | F D E M | 0 | M | 0 | - | 0 | M | 4 |
| IN | F D E M* | M on ready | 0 | 0 | IO | 0 | M | 4 + wait |
| OUT | F D E M* | 0 | 0 | 0 | - | 0 | M | 4 + wait |

<details>
<summary><b>Key design decisions (D1-D9)</b></summary>

| # | Decision | Reason / alternative rejected |
| --- | --- | --- |
| D1 | Six-state multi-cycle FSM | single-cycle has one long IMEM-RF-ALU-DMEM path; pipelining risked retire-order bugs |
| D2 | Separate `ir` and `ir_pc`, loaded only on a sequential fetch | the decoder works from a stable register; `retire_pc = ir_pc` |
| D3 | `retire_flags = flags_we ? alu_flags : flags_out` | otherwise CMP reports the previous instruction's flags |
| D4 | Read port 2 multiplexed (rd for ST/OUT, rs2 otherwise) | cheaper than a third read port (R18) |
| D5 | IN/OUT resolved in `dsd8_cpu` with the decoder's `io_dir` | an extra input on `control_unit` would break its frozen ports (R12) |
| D6 | `io_ready` low when no request is active | required by R20 |
| D7 | Accelerator locked until key `0xA5` | ordinary programs keep the plain DSD-8 port behaviour |
| D8 | 256-bit "written since reset" vector | DMEM reads `0x00` after any reset without changing `data_memory`'s ports |
| D9 | HLT reloads the PC with its own address | spec 3.4.3 |

</details>

**How input is given to the processor**

- The **program and its constants** are loaded into the instruction ROM from an assembled hex image: `+IMEM=` in simulation, the `IMAGE` parameter in the bitstream.
- **Everything else** enters at run time through the `IN` instruction, always with the same request/ready handshake:

| Source | Port |
| --- | --- |
| switches | `0x00` |
| buttons | `0x01` |
| UART | `0x21` |

(see Figure 11)

![The ways input reaches DSD-8](doc/images/input_paths.png)

*Figure 11. The ways input reaches DSD-8.*

---

## 9. Execution of Instructions: Timing Diagrams

The waveforms below are plotted from a cycle-by-cycle dump of the RTL running this program; they are not hand-drawn. A grey bar marks each instruction's cycles, ending where `retire` (red) is high.

```text
000: 1205  LDI R1,5          007: 1820  LDI R4,0x20
001: 1405  LDI R2,5          008: 3700  ST  [R4],R3
002: 4650  ADD R3,R1,R2      009: 2B00  LD  R5,[R4]
003: B050  CMP R1,R2         00A: EB40  OUT 0x40,R5
004: D006  BEQ 0x006         00B: EC40  IN  R6,0x40
005: 0000  NOP (skipped)     00C: C00E  JMP 0x00E
006: D206  BNE 0x006         00D: 0000  NOP (skipped)
                             00E: F000  HLT
```

**How to read the diagrams.**

- Each column is one clock cycle, numbered from reset release.
- The grey bar above the waves names the instruction those cycles belong to.
- The coloured `state` boxes are the control unit's states: F fetch, D decode, E execute, M mem/io, W writeback, H halted.
- `retire` (red) is high in the one cycle where an instruction finishes; the trace line for that instruction is written on that clock edge.

All six diagrams and the animation at the top of this page are drawn by [`scripts/make_figures.py`](scripts/make_figures.py) from a VCD of the RTL (`sim/tb_timing.v` running [`sim/timing_demo.asm`](sim/timing_demo.asm)). Run `make figures` to redraw them.

**The whole program, clock by clock.** 13 instructions in 61 cycles: every instruction starts with F and ends where `retire` is high.

(see Figure 12)

![Whole timing_demo program](doc/images/wave_overview.png)

*Figure 12. The whole `timing_demo` program, one box per clock cycle.*

| Cycle(s) | Instruction | States | Cycles |
| --- | --- | --- | :-: |
| 1-4 | `LDI R1, 5` | F D E W | 4 |
| 5-8 | `LDI R2, 5` | F D E W | 4 |
| 9-12 | `ADD R3, R1, R2` | F D E W | 4 |
| 13-15 | `CMP R1, R2` | F D E | 3 |
| 16-18 | `BEQ 0x006` (taken) | F D E | 3 |
| 19-21 | `BNE 0x006` (not taken) | F D E | 3 |
| 22-25 | `LDI R4, 0x20` | F D E W | 4 |
| 26-29 | `ST [R4], R3` | F D E M | 4 |
| 30-34 | `LD R5, [R4]` | F D E M W | 5 |
| 35-44 | `OUT 0x40, R5` | F D E M x7 | 4 + 6 wait |
| 45-56 | `IN R6, 0x40` | F D E M x9 | 4 + 8 wait |
| 57-59 | `JMP 0x00E` | F D E | 3 |
| 60-61 | `HLT` | F D | 2 |

### GTKWave

The same simulation opens in GTKWave with a ready-made signal layout. Signals are grouped into control, datapath, I/O handshake and registers.

```bash
python3 scripts/make_figures.py                              # writes build/figures/timing.vcd
gtkwave build/figures/timing.vcd sim/dsd8_timing.gtkw        # processor view
python3 scripts/run_waveform.py                              # writes build/waveform/dsd8_wave.vcd
gtkwave build/waveform/dsd8_wave.vcd sim/dsd8_wave.gtkw      # accelerator view
```

(see Figure 13)

[![GTKWave, timing demo](doc/images/gtkwave_timing.png)](doc/images/gtkwave_timing.png)

*Figure 13. GTKWave showing the timing demo (`state`: 0 FETCH, 1 DECODE, 2 EXECUTE, 3 MEM_IO, 4 WRITEBACK, 5 HALTED). Screenshot of GTKWave on our machine (Icarus Verilog for Windows bundle).*

(see Figure 14)

[![GTKWave, accelerator demo](doc/images/gtkwave_nn.png)](doc/images/gtkwave_nn.png)

*Figure 14. GTKWave showing the accelerator computing 3 x 4.*

Reading Figure 14:

1. `OUT 0x5F` with `0xA5` sets `unlocked`.
2. `OUT 0x50` loads `a = 03`.
3. `OUT 0x51` with `04` pulses `mac_start`.
4. `pipe_valid` walks through the three stages while `busy` is high; `product` becomes `000C`, then `acc` becomes `00000C`.
5. The following `IN R3, 0x53` is held in MEM_IO with `io_ready` low until `busy` falls. This is the `io_ready` handshake protecting the read from the pipeline.
6. `OUT 0x02` puts `0C` on the LEDs.

### LDI, ADD and CMP

(see Figure 15)

![LDI, ADD and CMP](doc/images/wave_alu.png)

*Figure 15. LDI, ADD and CMP.*

- **FETCH:** loads the IR and increments the PC.
- **LDI:** writes `imm8` in WRITEBACK.
- **ADD:** the result `0A` is stable from DECODE; flags are written in EXECUTE and the register in WRITEBACK.
- **CMP:** takes 3 cycles. It writes only the flags and retires in EXECUTE. The trace takes the flags from the ALU (D3).

### Conditional branches

(see Figure 16)

![BEQ taken, BNE not taken](doc/images/wave_branch.png)

*Figure 16. BEQ taken, BNE not taken.*

- **BEQ:** Z = 1, so `pc_load` fires and the PC jumps from `005` to `006`.
- **BNE:** not taken, so `pc_en` stays low.

Branches never change the flags.

### Data memory: ST then LD

(see Figure 17)

![ST and LD](doc/images/wave_mem.png)

*Figure 17. ST and LD.*

- **ST:** port 2 is switched to rd for the store data; `mem_we` pulses in MEM_IO, where ST retires.
- **LD:** takes 5 cycles; the read data is selected in WRITEBACK.

### I/O with a slow peripheral

(see Figure 18)

![OUT and IN with io_ready stalls](doc/images/wave_io.png)

*Figure 18. OUT and IN with io_ready stalls.*

- **OUT:** holds `io_wr`, the port and the data while SLOW_ECHO keeps `io_ready` low. Nothing commits until ready.
- **IN:** writes R6 in the ready cycle itself.

Here OUT waited 6 extra cycles and IN waited 8.

### JMP and HLT

(see Figure 19)

![JMP and HLT](doc/images/wave_jmp.png)

*Figure 19. JMP and HLT.*

- **JMP:** loads `addr9` in EXECUTE.
- **HLT:** retires in DECODE and reloads its own address, so the PC holds `00E` with `halted` high.

---

## 10. Reported Bugs and How They Were Resolved

Every bug is logged in [`doc/bug_log.md`](doc/bug_log.md), with full write-ups of the review fixes in [`doc/review_fixes.md`](doc/review_fixes.md). Examples in the Git history:

- [`e5de60d`](../../commit/e5de60d) (PR [#6](../../pull/6)): `-Wall` lint fixes across the RTL.
- branch `fix/review-bugs`: design-review fixes R1-R11.

**Found during development**

| # | Bug | Found by | Resolution |
| --- | --- | --- | --- |
| 1 | `io_bus` returned `io_ready = 1` with no request (violates R20) | bus protocol checker | `io_ready` gated by `io_rd \| io_wr` (D6) |
| 2 | `-Wall` failed on an unused wire left from the ready rework | lint in the pre-push hook | removed |
| 3 | testbench cycle counters raced the end-of-simulation read (off by one) | inconsistent results | blocking assignments |
| 4 | the harness could not load a different program per test | conformance harness | `instr_memory` reads a `+IMEM=` plusarg |

**Found in the design review**

The review covered synthesis, the board-level top, a mid-run reset, port lists and random programs. None of these problems changed a conformance trace, which is why conformance alone had missed them. Every fix comes with a testbench that fails on the old RTL and passes on the new one.

| # | Problem | Fix |
| --- | --- | --- |
| R1 | `instr_memory` could not be synthesised (`$value$plusargs`) | `ifdef SYNTHESIS` loads `IMAGE` directly |
| R2 | 7-segment display showed raw bits, not hex digits | new `seg7_driver.v` |
| R3 | no UART, timer or SLOW_ECHO on the board | synthesisable `board_peripherals.v`, `dsd8_top_uart.v` |
| R4 | DMEM kept old data after a second reset | 256-bit valid vector (D8) |
| R5 | PC showed HLT + 1 while halted | HLT reloads its own address (D9) |
| R6 | extra `io_dir` input broke `control_unit`'s frozen ports | IN/OUT qualified in `dsd8_cpu` (D5); IN one cycle faster |
| R7 | IR captured a stray word on taken jumps | IR loads only on `pc_en & ~pc_load` |
| R8-R9 | `doc/` git-ignored; stale file references | fixed |
| R10-R11 | missing unit TBs; control-unit TB skipped IN/OUT, the stall and most branches | five new TBs; 128-case branch test |

---

## 11. Test Bench Design Strategy

Tests that share the designer's assumptions share the designer's mistakes, so verification uses four layers, each independent of the one above. Every testbench prints exactly `TESTBENCH: PASS` or `TESTBENCH: FAIL (N errors)`.

| Layer | What it checks | Independence |
| --- | --- | --- |
| 1. Static lint | latches, widths, unused signals | tool-based |
| 2. Unit testbenches (18) | each module alone, board tops, reset/halt rules | expected values computed differently from the RTL |
| 3. Trace comparison | every retired instruction's register write, memory write and flags | reference model written from the spec, not the RTL |
| 4. Synthesis and random programs | Yosys on both tops; 2,000 random programs | programs generated without knowledge of the design |

- **ALU:**
  - all 8 operations on every pair of the corners `00 01 7F 80 FF` (200 cases);
  - then 10,000 random pairs against an integer-arithmetic reference;
  - corner coverage is printed (R25).
- **Control unit:**
  - all 8 branch conditions x all 16 flag values (128 cases);
  - the MEM_IO stall, HLT, and the cycle count of every class.
- **Reset and halt:** a program runs twice with a reset in between. The second run must read `0x00` from memory the first run wrote.
- **Board level:** all 16 hex digits, UART loopback, timer, SLOW_ECHO stalls, and a full program on both board tops.
- **Accelerator:** 10,000 random signed MACs in both bus modes, all 16 shifts with saturation, every LUT entry, and lock/zero-skip behaviour.
- **Directed programs:**
  - each isolates one rule;
  - progress markers use LDI, which leaves the flags untouched;
  - every test is checked against the reference model before it is trusted against the RTL.

---

## 12. Performance on Our Design Testbenches

| Check | Command | Result |
| --- | --- | --- |
| Static lint | `make lint` | clean, both board tops |
| Synthesis | Yosys `synth` | 0 problems, no latches |
| Unit testbenches | `make test` | **18 / 18 PASS** |
| Conformance programs | `make conformance` | **24 / 24 identical** |
| Gate-level unit tests / conformance | `gate_level/run_gl_*` | **18 / 18**, **24 / 24** |
| Gate-level ALU | `gate_level/run_gl_equiv.sh` | all 2^20 cases equal the RTL |
| Gate-level control unit | `gate_level/run_gl_equiv.sh` | 2,000,000 lock-step cycles, 0 mismatches |

---

## 13. Performance on Other Testbenches

**Instructor-supplied harness and reference model.** The instructor supplied two files, which we never modified:

- `tb/tb_dsd8.v`, a black-box harness that instantiates our `dsd8_cpu` by its frozen ports;
- the reference instruction simulator (described in [Section 16](#16-software-toolchain-and-demos)).

Each program is run on both, and the traces are compared line by line.

| Program | Rule exercised | Instr. | Cycles | CPI | Trace |
| --- | --- | --: | --: | --: | :-: |
| `sample01_multiply` | spec B.1: 13 x 7 | 51 | 179 | 3.51 | match |
| `sample02_popcount` | spec B.2: population count | 44 | 158 | 3.59 | match |
| `x05_dmem_uninit` | unwritten DMEM reads 0 | 7 | 29 | 4.14 | match |
| `x09_sub_borrow` | borrow convention, V | 9 | 34 | 3.78 | match |
| `x14_branches_taken` | 8 conditions, taken/not taken | 32 | 108 | 3.38 | match |
| `x16_loop256` | exactly 256 iterations | 772 | 2,830 | 3.67 | match |
| `x19_slow_echo` | 8 transfers with random stalls | 13 | 98 | 7.54 | match |
| `x21_bubble3` | bubble sort in DMEM | 56 | 216 | 3.86 | match |

<details>
<summary>All 24 programs</summary>

| Program | Rule | Instr. | Cycles | CPI |
| --- | --- | --: | --: | --: |
| x01_ldi_all_regs | LDI into all 8 registers | 9 | 34 | 3.78 |
| x02_mov_nop | MOV chain; NOP changes nothing | 8 | 24 | 3.00 |
| x03_ldi_keeps_flags | LDI keeps flags | 7 | 25 | 3.57 |
| x04_same_reg_operands | rd = rs1 = rs2 | 5 | 18 | 3.60 |
| x05_dmem_uninit | unwritten DMEM reads 0x00 | 7 | 29 | 4.14 |
| x06_store_load | store/load at 0x00, 0xFF | 14 | 57 | 4.07 |
| x07_ld_keeps_flags | LD keeps flags | 10 | 39 | 3.90 |
| x08_add_carry | ADD carry/overflow boundaries | 8 | 30 | 3.75 |
| x09_sub_borrow | SUB borrow convention, V | 9 | 34 | 3.78 |
| x10_logic_clears_cv | AND/OR/XOR clear C and V | 8 | 30 | 3.75 |
| x11_shifts | shift carry; SHR logical | 6 | 22 | 3.67 |
| x12_cmp_no_write | CMP writes no register | 7 | 23 | 3.29 |
| x13_jmp | forward and backward JMP | 7 | 23 | 3.29 |
| x14_branches_taken | 8 conditions taken/not taken | 32 | 108 | 3.38 |
| x15_branch_keeps_flags | branches keep flags | 6 | 18 | 3.00 |
| x16_loop256 | loop of exactly 256 | 772 | 2,830 | 3.67 |
| x17_signed_compare | signed less-than from N xor V | 7 | 23 | 3.29 |
| x18_io_leds_switches | LEDs, switches, unmapped port | 9 | 34 | 3.78 |
| x19_slow_echo | SLOW_ECHO random stalls | 13 | 98 | 7.54 |
| x20_io_vs_dmem | I/O and DMEM independent | 7 | 27 | 3.86 |
| x21_bubble3 | bubble sort of 3 bytes | 56 | 216 | 3.86 |
| x22_asr | arithmetic shift from SHR | 6 | 22 | 3.67 |
| sample01_multiply | 13 x 7 by repeated addition | 51 | 179 | 3.51 |
| sample02_popcount | population count | 44 | 158 | 3.59 |

All 24 traces match the reference.

</details>

**Random programs.** The random programs covered:

- every instruction class, branches and counted loops;
- LD/ST anywhere in memory;
- IN/OUT to local, unmapped and slow ports;
- random accelerator traffic.

Across **2,000 programs** (seed 1, 257,330 retired instructions), our RTL matched the reference with **0 mismatches**. The generator only emits forward branches and counted loops, so every program terminates; the timer is left out because its value depends on the clock cycle, which an instruction-level reference model does not have. Run it with `make random` (or `python3 scripts/run_random.py --count N --seed S`).

**Official suite and partner team** (to be completed when published):

| Testbench | Source | Result |
| --- | --- | --- |
| Official conformance T01-T40 | Instructor | _pending_ |
| Partner-team testbench | Team: _to be added_ | _pending_ |

---

## 14. Performance Analysis: CPI, Bottlenecks and Improvements

(see Figure 20)

<p align="center"><img src="doc/images/cpi_class.png" alt="CPI by instruction class" width="650"></p>

*Figure 20. CPI by instruction class.*

| Class | Cycles |
| --- | :-: |
| NOP, HLT | 2 |
| CMP, JMP, Bcc | 3 |
| LDI, ALU ops, ST, IN, OUT | 4 (+ I/O wait) |
| LD | 5 |

A program's CPI is the mix-weighted mean of these. Measured from reset release to halt:

- **3.00 to 4.14** without slow I/O: control-heavy code sits at the low end, memory-heavy code at the high end;
- **7.54** with SLOW_ECHO, where each transfer waited up to 7 cycles.

(see Figure 21)

<p align="center"><img src="doc/images/cpi_programs.png" alt="Measured CPI per program" width="650"></p>

*Figure 21. Measured CPI per program.*

### Bottlenecks

1. **DECODE does no work.** The decoder is combinational and the IR is loaded at the end of FETCH, so control signals are already valid in DECODE. This idle cycle is **24-33% of all cycles** (one per instruction, measured on the 23 programs without slow I/O).
2. **Separate WRITEBACK.** ALU results are ready in EXECUTE but written a cycle later.
3. **I/O latency.** Every port access takes at least 4 cycles, and the accelerator is reached only through ports.
4. **ISA limits.** There is no add-immediate, move or multiply: in the 13 x 7 loop, 4 of 6 instructions are overhead.
5. **MAC pipeline drain.** A result read right after the last MAC waits for the 3-stage pipeline.

### Possible design improvements

These gains are estimated from measured cycle counts; they have not been re-simulated.

| Improvement | Estimated gain |
| --- | --- |
| Merge DECODE into FETCH | 24-33% fewer cycles (CPI 3.51 -> 2.51 on the multiply sample) |
| Write ALU/LDI results at the end of EXECUTE | a further ~15-25% on ALU-heavy code |
| Two-stage pipeline with branch flush | CPI approaching 1.5-2 for non-memory code |
| ADDI / SUBI instructions | multiply loop from 6 to 4 instructions |
| Accelerator: auto-increment weight port, interleaved reads | about half the MAC bus traffic; up to 4 cycles saved per result |

> [!NOTE]
> The RTL synthesises with a generic Yosys flow but has not been placed and routed for a specific FPGA, so no clock frequency, area or power is reported. Data memory uses flip-flops, because a combinational read cannot map to block RAM.

---

## 15. Key Takeaways, Challenges and Lessons Learned

**The development cycle.** We followed the same flow as real hardware:

1. a frozen specification;
2. modules with contracts;
3. unit design and verification;
4. staged integration;
5. system verification against a reference model;
6. performance measurement;
7. documentation and defence.

Writing the RTL took far less time than building the machinery to prove it correct. That machinery then made every later change cheap, including rebuilding the whole CPU at gate level.

| Challenge | How we overcame it |
| --- | --- |
| Three people developing one core | frozen ports as contracts, module ownership, pull requests, and a pre-push hook |
| Retire and flags one cycle off in the trace | exactly one retiring state per class, plus the flag bypass (D3) |
| Proving the I/O handshake | SLOW_ECHO with random stalls, plus a checker for `io_ready` without a request |
| Conformance passing while the board design was broken | a review asking "what does this test not touch?", which found 11 problems in an afternoon |

**Lessons learned**

- **Verification is the project.** The costliest defects were where components met (bus timing, trace timing), not inside any one module.
- **Independent references find more bugs than more tests.** A test that copies the design's logic agrees with its mistakes.
- **Read the conventions twice.** The SUB carry rule (C = 1 means no borrow) is easy to apply correctly in one place and wrongly in another.
- **Conformance is necessary, not sufficient.** Every trace matched, yet the design could not be synthesised and reset left stale memory.
- **A small ISA teaches by omission.** Missing add-immediate and multiply are where the measured cycles go, and why the accelerator exists.
- **Build tooling early.** Make targets, CI and hooks felt like overhead in week 11 and saved hours by week 15.

---

## 16. Software Toolchain and Demos

Everything in this section runs **on top of** the microprocessor described above. None of it is part of the hardware.

### Python toolchain

| Tool | Purpose |
| --- | --- |
| `tools/dsd8asm.py` | two-pass assembler: `.asm` to a 16-bit hex image |
| `tools/dsd8sim.py` | reference (golden) instruction simulator: writes the trace the RTL is compared against |
| `tools/dsd8sim_nn.py`, `dsd8sim_cnn.py` | reference simulators that also model the accelerator and the CNN data stream |
| `nn/`, `cnn/` | training, int8 quantisation, bit-exact references and program generators for the NN demos |
| `scripts/` | test, conformance, benchmark and demo runners used by `make` |

### Demo 1 - live input (`make input_demo`)

`sim/input_demo.asm` loops forever: it reads the switches and buttons, adds them, and shows the sum on the LEDs and the 7-segment display. Meanwhile the testbench changes the switches while the program runs:

```text
switches=0x05 buttons=0x00 -> LEDs=0x05 (00000101) 7-seg="05"
switches=0x12 buttons=0x01 -> LEDs=0x13 (00010011) 7-seg="13"
switches=0xa5 buttons=0x00 -> LEDs=0xa5 (10100101) 7-seg="A5"
```

(see Figure 22)

![A switch change travelling through the processor](doc/images/wave_input.png)

*Figure 22. A switch change travelling through the processor.*

The switches change from `00` to `05` while the program is looping. The next `IN R1, 0x00` reads them in its MEM_IO cycle (`io_rd` and `io_ready` high, `rf_we` writes R1), `ADD` combines them with the buttons, and `OUT 0x02` changes the LEDs to `05` in its MEM_IO cycle. No part of the processor is told that the switches changed: the program simply reads them again on every pass of the loop.

### Demo 2 - accelerator waveform (`make waveform`)

An 11-instruction program unlocks the accelerator, computes 3 x 4 and writes `0x0C` to the LEDs. The VCD in `build/waveform/` is grouped by `sys` / `cpu` / `io` / `nn` for GTKWave.

### Demo 3 - Iris MLP and MNIST CNN on the accelerator (`make bench`, `make cnnbench`)

| Workload | Network | Accuracy (int8) | Runs | Result |
| --- | --- | --- | --- | --- |
| Iris | 4-6-3 MLP | 22 / 23 (95.65%) | 230 | all traces match; **22.7x** faster than shift-and-add software (40.0x vs repeated addition) |
| MNIST digits 0-3 | 3x3 conv x4, max-pool, FC 36x4 | 62 / 64 (96.9%) | 256 | all traces match; **14.3x** faster than shift-and-add software (21.8x vs repeated addition) |

(see Figure 23)

![Accelerator speedup](doc/images/speedup.png)

*Figure 23. Accelerator speedup (mean timed cycles, log scale). The labels give the factor against b0; against the shift-and-add baseline b1 the best variants are **22.7x** (Iris a4) and **14.3x** (CNN a2).*

<details>
<summary>Iris MLP cycle counts per variant</summary>

| Variant | Implementation | Mean cycles | vs b0 | vs b1 |
| --- | --- | --: | --: | --: |
| b0 | software, repeated-addition multiply | 43,155 | 1.0x | 0.6x |
| b1 | software, shift-and-add multiply | 24,427 | 1.8x | 1.0x |
| a0 | accelerator, looped, software activation | 2,163 | 20.0x | 11.3x |
| a2 | accelerator, looped, LUT activation | 2,062 | 20.9x | 11.8x |
| a4 | accelerator, unrolled, LUT activation | **1,078** | **40.0x** | **22.7x** |

The CNN's a2 variant takes 55,116 cycles, against 788,109 for the shift-and-add baseline b1 (**14.3x**) and 1,199,872 for repeated addition b0 (21.8x). The CNN data streams through a simulation-only peripheral on ports `0x44`-`0x46`, and no RTL file was changed for it.

</details>

The accelerated programs have a slightly *higher* CPI (4.06 vs 3.70), because they are mostly OUT/IN instructions. They still win by a large margin because they retire far fewer instructions (302 vs 11,882 for the MLP).

<details>
<summary>Bugs found in the demo software</summary>

| Bug | Resolution |
| --- | --- |
| argmax used `CMP new,best; BCC`, so ties went to the higher class (6 of 23 wrong LEDs) | `CMP best,new; BCS`: the SUB carry convention again. The RTL trace matched the reference, which proved the fault was in the program, not the hardware |
| negative weights emitted as `LDI R,-38` | immediates masked with `& 0xFF` |
| software baselines exceeded the 512-word ROM | rewritten as nested loops (388 / 434 words) |
| CNN software multiply with w = 0 looped 256 times | BEQ guard |
| CNN stream pointer reset with `rst_n` | made a power-on state selected by `+CNNSAMP` |

These bugs are fixed in commit [`2e92c06`](../../commit/2e92c06) (PR [#5](../../pull/5)).

</details>

---

## Getting Started

```bash
sudo apt install python3 python3-numpy iverilog verilator gtkwave
git clone https://github.com/iraslav/DSD8-gates_of_dispair.git
cd DSD8-gates_of_dispair
```

**Microprocessor:**

```bash
make all                                   # lint + 18 unit testbenches + 24 conformance programs
make random                                # 2,000 random programs vs the reference model
make figures                               # redraw the timing diagrams, CPI charts and animation
python3 gate_level/run_gl_conformance.py   # gate-level netlist: conformance
python3 gate_level/run_gl_unit_tests.py    # gate-level netlist: unit tests
sh gate_level/run_gl_equiv.sh              # gate-level vs RTL equivalence
```

**Demos:**

```bash
make input_demo                            # live switches/buttons -> LEDs and 7-seg
make waveform                              # gtkwave build/waveform/dsd8_wave.vcd
make bench                                 # Iris MLP -> build/nn/bench.md
make cnnbench                              # MNIST CNN -> build/cnn/bench.md
```

<details>
<summary>Run your own program on the RTL and compare with the reference</summary>

```asm
        LDI  R1, 0x5B
        OUT  0x02, R1       ; LEDs = 0x5B
        HLT
```

```bash
mkdir -p build/demo
python3 tools/dsd8asm.py demo.asm -o build/demo/demo.hex
python3 tools/dsd8sim.py build/demo/demo.hex --trace build/demo/gold.trace
iverilog -g2005 -s tb_dsd8 -o build/demo/tb.vvp '-Ptb_dsd8.TRACE_FILE="build/demo/dut.trace"' \
    rtl/*.v sim/peripherals.v tb/tb_dsd8.v
vvp build/demo/tb.vvp "+IMEM=$(pwd)/build/demo/demo.hex"
diff -s build/demo/gold.trace build/demo/dut.trace
```

</details>

## Repository Layout

```text
rtl/                 microprocessor, I/O bus, accelerator, board tops and peripherals
gate_level/          gate-level netlist of the CPU and its equivalence scripts
tb/                  unit testbenches and the conformance harness (tb_dsd8.v)
tests/conformance/   24 whole-program tests
doc/                 bug log, review fixes, schematics and README images
sim/                 simulation peripherals and demo testbenches
tools/, scripts/     assembler, reference simulators, test and benchmark runners
nn/, cnn/            NN demo workloads
.github/workflows/   CI
```

## References

1. A. Samejo, *The DSD-8 Processor: Design and Verification Specification*, v1.0, Sukkur IBA University, 2026.
2. A. Samejo, *DSD-8 Processor Project Kickoff* and *Architecture and Toolchain Guide* (lecture slides), 2026.
3. Project website - <https://hamadbijarani.github.io/projects/sem-7/dsd8-processor.html>
4. Icarus Verilog - <https://steveicarus.github.io/iverilog/>
5. Verilator user guide - <https://verilator.org/guide/latest/>
6. Yosys Open SYnthesis Suite - <https://yosyshq.net/yosys/>
7. GTKWave - <https://gtkwave.sourceforge.net/>
8. EDA Playground - <https://www.edaplayground.com/>
9. Siemens EDA, ModelSim / Questa - <https://eda.sw.siemens.com/en-US/ic/questa/>
10. Visual Studio Code - <https://code.visualstudio.com/docs>
11. GitHub Actions - <https://docs.github.com/en/actions>
12. *IEEE Std 1364-2005, IEEE Standard for Verilog Hardware Description Language*, 2006.
13. D. M. Harris and S. L. Harris, *Digital Design and Computer Architecture*, 2nd ed., Morgan Kaufmann, 2012.
14. D. A. Patterson and J. L. Hennessy, *Computer Organization and Design*, 5th ed., Morgan Kaufmann, 2014.
15. B. Jacob et al., "Quantization and Training of Neural Networks for Efficient Integer-Arithmetic-Only Inference," CVPR 2018 - <https://arxiv.org/abs/1712.05877>
16. V. Sze et al., "Efficient Processing of Deep Neural Networks: A Tutorial and Survey," *Proc. IEEE*, 2017 - <https://arxiv.org/abs/1703.09039>
17. Iris dataset, UCI Machine Learning Repository - <https://archive.ics.uci.edu/dataset/53/iris>
18. MNIST database - <http://yann.lecun.com/exdb/mnist/>
19. README and schematic style reference - <https://github.com/AhmadHaniF1145/Custom-ESP32-MPPT-Solar-Charge-Controller>

<p align="center"><sub>Team <b>gates_of_dispair</b> · Areeb Ur Rehman Memon · Hamadullah Bijarani · Sarang Haider Khoso · Instructor: Dr. Asim Samejo</sub></p>
