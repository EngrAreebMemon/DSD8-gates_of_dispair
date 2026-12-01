# DSD-8 Processor with an int8 Neural-Network Accelerator

## Complete Technical Documentation and Academic Project Report

**Institution:** Sukkur IBA University  
**Course:** Digital System Design  
**Instructor:** Dr. Asim Samejo  
**Academic Term:** 7th Semester  

---

## Document control

| Field                           | Value                                                     |
| ------------------------------- | --------------------------------------------------------- |
| Document title                  | DSD-8 Processor with an int8 Neural-Network Accelerator   |
| Document type                   | Combined engineering handbook and academic project report |
| Version                         | 1.0                                                       |
| Primary implementation language | Verilog-2005                                              |
| Software support                | Python 3                                                  |
| RTL simulator                   | Icarus Verilog                                            |
| Static checker                  | Verilator                                                 |
| Waveform format/viewer          | VCD / GTKWave                                             |
| Repository entry points         | `README.md`, `STUDENT_GUIDE.md`, `Makefile`               |

## Executive summary

This project implements DSD-8, an 8-bit Harvard-architecture processor, and a
memory-mapped int8 neural-network accelerator. The processor includes a custom
16-bit instruction set, eight 8-bit registers, 512 words of instruction memory,
256 bytes of data memory, an 8-bit ALU, a six-state multicycle controller, and a
request/ready I/O bus. A complete support toolchain provides a two-pass
assembler, a Python golden simulator, Verilog testbenches, trace comparison,
benchmark automation, and a curated GTKWave demonstration.

The accelerator occupies I/O ports `0x50-0x5F`. It provides signed int8
multiply-accumulate, a wrapping signed 24-bit accumulator, zero skipping,
power-of-two requantization, four activation LUT banks, operation counters, and
blocking or posted write behavior. It is used to execute a quantized 4-6-3
multilayer perceptron on Iris samples.

The current verified result is:

- Verilator lint clean;
- 13 of 13 included RTL testbenches passing;
- 2 of 2 included whole-program conformance examples passing;
- 22 of 23 quantized test samples classified correctly (95.65%);
- all 230 NN end-to-end configurations matching golden traces and expected
  classes: 23 samples x 5 implementations x 2 `NN_POSTED` modes;
- fastest implementation averaging 1,087 measured cycles;
- 39.7x speedup over repeated-addition software and 22.5x over shift-and-add
  software on the same processor;
- a self-checking waveform demo producing accumulator and LED value `0x0C`.

This file is intentionally self-contained. **Part I** is a practical technical
handbook for users and maintainers. **Part II** is a formal academic report that
states the problem, methodology, design, results, limitations, and conclusions.
The appendices provide quick-reference material for demonstrations and review.

---

# Table of contents

## Part I — Complete technical documentation

1. [System overview](#1-system-overview)
2. [Scope, features, and limitations](#2-scope-features-and-limitations)
3. [Repository organization](#3-repository-organization)
4. [Installation and first run](#4-installation-and-first-run)
5. [Processor architecture](#5-processor-architecture)
6. [Instruction-set architecture](#6-instruction-set-architecture)
7. [Memory and register architecture](#7-memory-and-register-architecture)
8. [Control, timing, and retirement](#8-control-timing-and-retirement)
9. [I/O subsystem and peripherals](#9-io-subsystem-and-peripherals)
10. [RTL module reference](#10-rtl-module-reference)
11. [Programming and software toolchain](#11-programming-and-software-toolchain)
12. [Neural-network model and quantization](#12-neural-network-model-and-quantization)
13. [NN accelerator architecture](#13-nn-accelerator-architecture)
14. [NN benchmark software](#14-nn-benchmark-software)
14A. [CNN multi-class extension](#14a-cnn-multi-class-extension)
15. [Verification and certification](#15-verification-and-certification)
16. [GTKWave and waveform interpretation](#16-gtkwave-and-waveform-interpretation)
17. [Outputs and presentation evidence](#17-outputs-and-presentation-evidence)
18. [FPGA deployment status](#18-fpga-deployment-status)
19. [Maintenance and extension](#19-maintenance-and-extension)
20. [Troubleshooting](#20-troubleshooting)

## Part II — Formal academic project report

21. [Abstract](#21-abstract)
22. [Introduction](#22-introduction)
23. [Problem statement](#23-problem-statement)
24. [Objectives and success criteria](#24-objectives-and-success-criteria)
25. [Background and design rationale](#25-background-and-design-rationale)
26. [Development methodology](#26-development-methodology)
27. [Processor design and implementation](#27-processor-design-and-implementation)
28. [Accelerator design and implementation](#28-accelerator-design-and-implementation)
29. [Machine-learning deployment flow](#29-machine-learning-deployment-flow)
30. [Verification methodology](#30-verification-methodology)
31. [Results](#31-results)
32. [Discussion](#32-discussion)
33. [Limitations and validity](#33-limitations-and-validity)
34. [Future work](#34-future-work)
35. [Conclusion](#35-conclusion)
36. [References](#36-references)

## Appendices

- [Appendix A — Complete ISA quick reference](#appendix-a--complete-isa-quick-reference)
- [Appendix B — Complete I/O and accelerator register map](#appendix-b--complete-io-and-accelerator-register-map)
- [Appendix C — Trace format](#appendix-c--trace-format)
- [Appendix D — Command reference](#appendix-d--command-reference)
- [Appendix E — Demonstration programs](#appendix-e--demonstration-programs)
- [Appendix F — Generated evidence and file locations](#appendix-f--generated-evidence-and-file-locations)
- [Appendix G — Waveform signal glossary](#appendix-g--waveform-signal-glossary)
- [Appendix H — Reproduction checklist](#appendix-h--reproduction-checklist)
- [Appendix I — Glossary](#appendix-i--glossary)

---

# Part I — Complete Technical Documentation

## 1. System overview

DSD-8 is a small educational processor designed to expose the complete path
from instruction encoding to hardware execution. It uses separate instruction
and data memories, a multicycle finite-state machine, registered architectural
flags, and a simple I/O handshake. The baseline processor can execute arithmetic,
logical, memory, control-flow, and I/O instructions.

The novelty component is an int8 accelerator integrated as an I/O peripheral.
Software controls the accelerator using ordinary `IN` and `OUT` instructions,
which avoids changing the baseline ISA. The lock gate keeps the extension
inactive after reset and therefore preserves baseline behavior until software
explicitly enables it.

### 1.1 End-to-end flow

```text
Assembly source (.asm)
        |
        v
tools/dsd8asm.py
        |
        v
Instruction image (.hex) ---> tools/dsd8sim.py / dsd8sim_nn.py
        |                                  |
        v                                  v
rtl/instr_memory.v                    golden trace/state
        |
        v
rtl/dsd8_cpu.v ---> rtl/io_bus.v ---> local outputs / simulated peripherals
        |                   |
        |                   +-------> rtl/nn_accel.v
        v                                  |
RTL retire trace                           +--> MAC --> requant --> LUT
        |
        v
Golden-versus-RTL byte-for-byte comparison
```

### 1.2 Principal outcomes

1. A synthesizable custom 8-bit CPU.
2. A readable custom assembler and architectural reference model.
3. White-box module testing and black-box trace conformance.
4. A signed int8 accelerator without an ISA compatibility break.
5. A reproducible float-to-int8 neural-network flow.
6. Fair software baselines executing on the same CPU.
7. Automated performance and correctness reporting.
8. A focused VCD waveform suitable for explanation and presentation.

## 2. Scope, features, and limitations

### 2.1 Included features

- 16-bit fixed-width instructions and a 9-bit program counter.
- 8 x 8-bit general-purpose register file.
- 512 x 16-bit instruction memory.
- 256 x 8-bit data memory.
- Arithmetic and logical operations with `Z`, `N`, `C`, and `V` flags.
- Absolute jumps and eight conditional branch types.
- Register-indirect byte loads and stores.
- Request/ready I/O transactions.
- Local switches, buttons, LEDs, and seven-segment registers.
- Behavioral UART, timer, and delayed-echo peripherals for simulation.
- int8 accelerator with MAC, zero skip, counters, requantization, and LUTs.
- Python assembler, baseline simulator, and NN-aware simulator.
- Unit, integration, conformance, NN-system, and waveform test flows.

### 2.2 Deliberate limitations

- The scalar CPU has no native integer multiply or divide instruction.
- The CPU datapath and data memory are byte-wide.
- Programs are limited to 512 instructions.
- Branches are absolute rather than PC-relative.
- The reference UART receive path has no external stimulus source.
- The behavioral peripherals are simulation models, not synthesizable board
  peripherals.
- The repository has no board constraints, clock-generation wrapper, vendor
  project, bitstream target, or physical programming script.
- No synthesis area, maximum clock frequency, power, or FPGA utilization result
  is claimed in the current work.
- The NN benchmark is a small Iris classifier, not a production-scale model.
- The lock key is a compatibility/control mechanism, not a security boundary.

## 3. Repository organization

```text
rtl/
  alu.v                  8-bit arithmetic/logic and flag generation
  control_unit.v         six-state instruction controller
  data_memory.v          256-byte asynchronous-read/synchronous-write RAM
  dsd8_cpu.v             processor datapath/control integration
  dsd8_top.v             synthesis-oriented board-facing top
  flags_reg.v            registered Z/N/C/V flags
  instr_decoder.v        fixed instruction-field extraction
  instr_memory.v         512-word $readmemh instruction memory
  io_bus.v               local/external/NN address routing
  prog_counter.v         9-bit PC
  register_file.v        8 x 8-bit register file
  nn_accel.v             accelerator control/status and bus front end
  nn_mac_pipe.v          signed three-stage MAC pipeline
  nn_act.v               arithmetic shift, saturation, and LUT interface
  nn_lut_rom.v           generated four-bank activation ROM

tb/
  tb_*.v                 self-checking module/integration testbenches
  tb_dsd8.v              black-box whole-program conformance harness
  cpu_test.hex           CPU integration image

sim/
  peripherals.v          behavioral UART/timer/SLOW_ECHO models
  waveform_demo.asm      compact processor + accelerator demo
  tb_waveform.v          self-checking curated VCD testbench

tools/
  dsd8asm.py             two-pass assembler
  dsd8sim.py             baseline architectural golden simulator
  dsd8sim_nn.py          NN-aware golden simulator
  dsd8sim_cnn.py         CNN-aware golden simulator (stream peripheral model)

nn/
  train.py               deterministic 4-6-3 float MLP training
  quantize.py            int8 quantization and shift search
  nn_ref.py              bit-exact integer inference reference
  gen_lut.py             LUT and Verilog ROM generator
  gen_programs.py        a0/a2/a4/b0/b1 benchmark generator
  tb_nn_system.v         end-to-end CPU + accelerator benchmark bench
  data/                   trained, quantized, and LUT data

cnn/
  train_cnn.py           float 4-class CNN training (MNIST digits 0-3)
  quantize_cnn.py        int8 quantization and 64-sample stream builder
  cnn_ref.py             bit-exact integer CNN inference reference
  gen_programs_cnn.py    a0/a2/b0/b1 CNN benchmark generator
  tb_cnn_system.v        end-to-end CPU + accelerator + stream bench
  data/                   float model, int8 weights, stream.hex

tests/
  conformance/           included whole-program CPU examples
  nn/                    generated programs for 23 samples x 5 variants
  cnn/                   generated programs for 64 samples x 4 variants

scripts/
  lint.sh                Verilator lint
  run_unit_tests.py      discover, compile, and run tb/tb_*.v
  run_conformance.py     assembly -> golden -> RTL -> trace diff
  run_nn.py              complete NN correctness/performance runner
  run_cnn.py             complete CNN correctness/performance runner
  run_waveform.py        compact VCD build and structural validation
  install_hooks.sh       local pre-push hook installation

build/                    generated simulation binaries and evidence
Makefile                  public build/test interface
README.md                 concise project entry point
STUDENT_GUIDE.md          teaching-oriented walkthrough
CHANGELOG.md              implementation/debug history from Part 2 onward
```

## 4. Installation and first run

### 4.1 Required software

| Tool           | Required for                                       |
| -------------- | -------------------------------------------------- |
| Python 3       | assembler, simulators, generators, runners         |
| Icarus Verilog | RTL compilation and simulation (`iverilog`, `vvp`) |
| Verilator      | static RTL lint                                    |
| GTKWave        | interactive viewing of generated VCD files         |
| NumPy          | model training and quantization only               |

Typical Debian/Ubuntu installation:

```bash
sudo apt install python3 python3-numpy iverilog verilator gtkwave
```

### 4.2 First verification

From the repository root:

```bash
make all
python3 nn/nn_ref.py
make waveform
```

Expected summaries:

```text
lint: clean
13 / 13 passed
2 / 2 passed
int8 accuracy 22/23 = 0.9565
WAVEFORM: PASS -- LEDs=0x0c, accumulator=0x00000c
```

Run the complete benchmark with:

```bash
make bench
```

This is a larger run because it executes 230 complete configurations.

## 5. Processor architecture

### 5.1 Architectural resources

| Resource              | Architectural size    |
| --------------------- | ---------------------:|
| Instruction width     | 16 bits               |
| Instruction addresses | 512 (`0x000`-`0x1FF`) |
| Program counter       | 9 bits                |
| General registers     | 8 (`R0`-`R7`)         |
| Register width        | 8 bits                |
| Data-memory addresses | 256 (`0x00`-`0xFF`)   |
| Data-memory width     | 8 bits                |
| Architectural flags   | 4 (`Z N C V`)         |
| Scalar ALU width      | 8 bits                |
| I/O address width     | 8 bits                |

### 5.2 Harvard organization

Instruction and data memories are separate:

- the PC addresses a 512 x 16 instruction image;
- register-held byte addresses select the 256 x 8 data memory;
- software cannot write instruction memory through ordinary instructions;
- instruction bandwidth and data bandwidth are structurally independent.

### 5.3 Datapath

```text
              +--------------------+
PC ---------->| instruction memory |---- 16-bit instruction
              +--------------------+              |
                                                   v
                                         +-----------------+
                                         | field decoder   |
                                         +-----------------+
                                          | rd/rs/imm/port
                                          v
 +-----------+     operands      +---------------+
 | register  |------------------>| 8-bit ALU     |
 | file      |<------------------| + Z/N/C/V     |
 +-----------+     writeback     +---------------+
      |  ^                                 |
      |  +-------- data-memory read -------+
      v
 +-------------+          +----------------+
 | data memory |          | request/ready  |
 +-------------+          | I/O bus        |
                          +----------------+
```

The CPU latches the instruction and its PC during fetch. Decode outputs are
combinational. Register reads, instruction-memory reads, and data-memory reads
are asynchronous; architectural writes occur on clock edges.

### 5.4 Writeback sources

The control unit selects one of four register writeback sources:

| `wb_sel` | Source                | Instructions             |
| --------:| --------------------- | ------------------------ |
| `00`     | ALU result            | arithmetic/logical/shift |
| `01`     | data-memory read      | `LD`                     |
| `10`     | immediate byte        | `LDI`                    |
| `11`     | latched I/O read data | `IN`                     |

## 6. Instruction-set architecture

### 6.1 Common instruction fields

```text
15            12 11          9 8           6 5           3 2          0
+---------------+--------------+-------------+-------------+------------+
| opcode [3:0]  | rd / cond    | rs1 / dir   | rs2        | low bits   |
+---------------+--------------+-------------+-------------+------------+
```

Field meanings overlap by instruction class:

| Field    | Bits      | Purpose                          |
| -------- | ---------:| -------------------------------- |
| `opcode` | `[15:12]` | primary operation                |
| `rd`     | `[11:9]`  | destination or `ST`/`OUT` source |
| `rs1`    | `[8:6]`   | first source or memory pointer   |
| `rs2`    | `[5:3]`   | second source                    |
| `imm8`   | `[7:0]`   | immediate byte                   |
| `addr9`  | `[8:0]`   | absolute jump/branch target      |
| `cond`   | `[11:9]`  | branch condition                 |
| `io_dir` | `[8]`     | `0=IN`, `1=OUT`                  |
| `port`   | `[7:0]`   | I/O address                      |

### 6.2 Instruction table

| Opcode | Mnemonic/form      | Architectural action                     |
| ------:| ------------------ | ---------------------------------------- |
| `0x0`  | `NOP`              | no state change other than PC/retirement |
| `0x1`  | `LDI Rd, imm8`     | `Rd <- imm8`                             |
| `0x2`  | `LD Rd, [Rp]`      | `Rd <- DMEM[Rp]`                         |
| `0x3`  | `ST [Rp], Rs`      | `DMEM[Rp] <- Rs`                         |
| `0x4`  | `ADD Rd, Rs1, Rs2` | 8-bit addition; update flags             |
| `0x5`  | `SUB Rd, Rs1, Rs2` | 8-bit subtraction; update flags          |
| `0x6`  | `AND Rd, Rs1, Rs2` | bitwise AND; update `Z/N`                |
| `0x7`  | `OR Rd, Rs1, Rs2`  | bitwise OR; update `Z/N`                 |
| `0x8`  | `XOR Rd, Rs1, Rs2` | bitwise XOR; update `Z/N`                |
| `0x9`  | `SHL Rd, Rs1`      | logical left shift; old bit 7 to carry   |
| `0xA`  | `SHR Rd, Rs1`      | logical right shift; old bit 0 to carry  |
| `0xB`  | `CMP Rs1, Rs2`     | flags from `Rs1-Rs2`; no register write  |
| `0xC`  | `JMP addr9`        | absolute unconditional jump              |
| `0xD`  | conditional branch | absolute branch selected by `cond`       |
| `0xE`  | `IN Rd, port`      | request input and write returned byte    |
| `0xE`  | `OUT port, Rs`     | request output of source byte            |
| `0xF`  | `HLT`              | retire then enter sticky halt state      |

### 6.3 Branch conditions

| Encoding | Mnemonic | Taken when |
| --------:| -------- | ---------- |
| `000`    | `BEQ`    | `Z=1`      |
| `001`    | `BNE`    | `Z=0`      |
| `010`    | `BCS`    | `C=1`      |
| `011`    | `BCC`    | `C=0`      |
| `100`    | `BMI`    | `N=1`      |
| `101`    | `BPL`    | `N=0`      |
| `110`    | `BVS`    | `V=1`      |
| `111`    | `BVC`    | `V=0`      |

All branch targets are absolute instruction addresses, not signed offsets.

### 6.4 Flag semantics

Flags are stored and reported as `{Z,N,C,V}`.

- `Z`: the 8-bit ALU result equals zero.
- `N`: result bit 7.
- `C` on addition: unsigned carry out.
- `C` on subtraction/comparison: one means no borrow, so `a >= b` unsigned.
- `C` on `SHL`: original bit 7.
- `C` on `SHR`: original bit 0.
- `V` on addition/subtraction: signed two's-complement overflow.

Logical operations clear `C` and `V`. `LDI`, load/store, control flow, and I/O do
not update architectural flags.

### 6.5 Pseudo-instructions

The assembler accepts two conveniences without consuming opcodes:

```asm
MOV R1, R2            ; encoded as OR  R1, R2, R2
NOT R1, R2, R7        ; encoded as XOR R1, R2, R7; R7 must hold 0xFF
```

Because they are encoded as ordinary ALU operations, they inherit ALU flag
behavior.

### 6.6 Signed bytes

The assembler accepts only unsigned immediate values that fit the field. Use
two's-complement byte notation for negative int8 constants:

| Signed value | Immediate byte |
| ------------:| --------------:|
| `-1`         | `0xFF`         |
| `-2`         | `0xFE`         |
| `-128`       | `0x80`         |
| `127`        | `0x7F`         |

## 7. Memory and register architecture

### 7.1 Register file

- Eight registers, `R0` through `R7`.
- Two combinational read ports.
- One synchronous write port.
- All registers synchronously clear when `rst_n` is low at a rising edge.
- No register is hardwired to zero.

### 7.2 Instruction memory

- 512 words of 16 bits.
- Combinational read at the current PC.
- Initialized with `$readmemh`.
- Default parameter path: `program.hex`.
- Runtime simulation override: `+IMEM=<path>`.

The runtime plusarg is important because Icarus parameter overrides apply to
root modules, while `instr_memory` is nested in the system benches.

### 7.3 Data memory

- 256 bytes.
- Initialized to zero in simulation.
- Combinational read.
- Synchronous write.
- Address supplied by a register; no direct absolute load/store form exists.

Example:

```asm
        LDI  R1, 0x20
        LDI  R2, 0x55
        ST   [R1], R2
        LD   R3, [R1]
```

## 8. Control, timing, and retirement

### 8.1 Six-state controller

| Value | State       | Function                                           |
| -----:| ----------- | -------------------------------------------------- |
| `0`   | `FETCH`     | capture instruction/PC and advance PC              |
| `1`   | `DECODE`    | identify short instructions; retire `NOP`/`HLT`    |
| `2`   | `EXECUTE`   | ALU setup, flag update, branch/jump resolution     |
| `3`   | `MEM_IO`    | data-memory write or request/ready I/O transaction |
| `4`   | `WRITEBACK` | write ALU, immediate, memory, or I/O result        |
| `5`   | `HALTED_S`  | sticky halted state                                |

### 8.2 Typical instruction paths

| Instruction class   | State path                                        | Nominal cycles |
| ------------------- | ------------------------------------------------- | --------------:|
| `NOP`, `HLT`        | FETCH -> DECODE                                   | 2              |
| ALU, shift, `LDI`   | FETCH -> DECODE -> EXECUTE -> WRITEBACK           | 4              |
| `CMP`, jump, branch | FETCH -> DECODE -> EXECUTE                        | 3              |
| `LD`                | FETCH -> DECODE -> EXECUTE -> MEM_IO -> WRITEBACK | 5              |
| `ST`                | FETCH -> DECODE -> EXECUTE -> MEM_IO              | 4              |
| `IN`                | FETCH -> DECODE -> EXECUTE -> MEM_IO -> WRITEBACK | 5 + stalls     |
| `OUT`               | FETCH -> DECODE -> EXECUTE -> MEM_IO              | 4 + stalls     |

### 8.3 Retirement contract

`retire` means exactly one architectural instruction has completed. A
conformance trace line is emitted only when `retire` is high. The implementation
must neither omit nor duplicate a retirement event.

Retirement carries:

- instruction PC and word;
- register-write enable/address/data;
- data-memory-write enable/address/data;
- resulting flag state.

This interface makes verification independent of internal state timing.

## 9. I/O subsystem and peripherals

### 9.1 Request/ready protocol

An I/O request is active when `io_rd` or `io_wr` is high. The transaction
completes only when `io_ready` is also high. For an input, returned data is
latched before writeback. For an output, side effects must occur exactly once on
an accepted request.

Core invariants:

1. `io_ready` is low when no request is active.
2. A requesting CPU remains in `MEM_IO` while ready is low.
3. A write side effect occurs only for `io_wr && io_ready`.
4. The address and write data remain meaningful throughout the request.

### 9.2 Address classes

| Range                               | Destination                   |
| ----------------------------------- | ----------------------------- |
| `0x00-0x1F`                         | local baseboard registers     |
| `0x20-0xFF`, except active NN range | external peripheral interface |
| `0x50-0x5F` with `NN_ENABLE=1`      | neural-network accelerator    |

### 9.3 Local registers

| Port   | Direction | Function                      |
| ------:|:---------:| ----------------------------- |
| `0x00` | R         | eight switches                |
| `0x01` | R         | five buttons in bits `[4:0]`  |
| `0x02` | W         | eight LEDs                    |
| `0x10` | W         | seven-segment value register  |
| `0x11` | W         | seven-segment enable register |

Unimplemented local reads return zero and local writes are ignored.

### 9.4 Behavioral external peripherals

| Port   | Peripheral    | Behavior                                                |
| ------:| ------------- | ------------------------------------------------------- |
| `0x20` | UART TX       | write accepted immediately                              |
| `0x21` | UART RX       | reads zero in the RTL reference model                   |
| `0x22` | UART status   | TX not busy, RX not valid                               |
| `0x30` | timer count   | current 8-bit count                                     |
| `0x31` | timer control | bit 0 enable; bit 1 clear count                         |
| `0x40` | SLOW_ECHO     | read/write last byte with deterministic 0-7-cycle delay |

All other external addresses complete immediately; reads return zero and writes
are discarded. `sim/peripherals.v` is simulation-only.

## 10. RTL module reference

### 10.1 Baseline processor modules

| Module          | Responsibility         | Important behavior                                             |
| --------------- | ---------------------- | -------------------------------------------------------------- |
| `prog_counter`  | 9-bit PC               | reset to zero; branch load has effect when `pc_en` is asserted |
| `instr_memory`  | instruction image      | `$readmemh`; runtime `+IMEM`; combinational data output        |
| `instr_decoder` | field extraction       | no state and no instruction legality policy                    |
| `control_unit`  | instruction sequencing | six states, branches, write enables, I/O stalls, retire        |
| `register_file` | general registers      | two async reads, one sync write, sync clear                    |
| `alu`           | arithmetic/logic       | add/sub/logic/shifts/CMP and `ZNCV` generation                 |
| `flags_reg`     | architectural flags    | sync write and sync active-low reset                           |
| `data_memory`   | byte RAM               | zero initialized, async read, sync write                       |
| `io_bus`        | address routing        | local registers, external forwarding, accelerator mux          |
| `dsd8_cpu`      | CPU integration        | IR/IR-PC, datapath, control, writeback, retire fields          |
| `dsd8_top`      | synthesis top          | CPU + IMEM + I/O; board-facing LEDs/seven-segment/halt         |

### 10.2 Accelerator modules

| Module        | Responsibility          | Important behavior                                           |
| ------------- | ----------------------- | ------------------------------------------------------------ |
| `nn_accel`    | register decode/control | lock, ready policy, counters, shifts, banks, hazards         |
| `nn_mac_pipe` | signed MAC              | three valid stages, signed 8x8 product, wrapping 24-bit sum  |
| `nn_act`      | requantization          | arithmetic shift, signed saturation, active/direct LUT paths |
| `nn_lut_rom`  | activation lookup       | generated 4 x 256 combinational ROM                          |

### 10.3 Top-level interface

`dsd8_top` exposes:

```text
clk, rst_n, switches[7:0], buttons[4:0], leds[7:0],
seg[6:0], an[3:0], halted
```

The current top ties external peripheral return data to zero and ready to one.
It does not instantiate the behavioral simulation peripheral model.

## 11. Programming and software toolchain

### 11.1 Write a program

Example `demo.asm`:

```asm
        LDI  R1, 13
        LDI  R2, 7
        LDI  R3, 0
        LDI  R4, 1
LOOP:   LDI  R5, 0
        CMP  R2, R5
        BEQ  DONE
        ADD  R3, R3, R1
        SUB  R2, R2, R4
        JMP  LOOP
DONE:   OUT  0x02, R3
        HLT
```

This computes `13 x 7 = 91 = 0x5B` by repeated addition.

### 11.2 Assemble

```bash
mkdir -p build/demo
python3 tools/dsd8asm.py demo.asm \
    -o build/demo/demo.hex \
    --listing build/demo/demo.lst
```

The assembler is two-pass:

1. remove comments, tokenize, collect labels, assign instruction addresses;
2. encode instructions and resolve absolute labels.

It accepts decimal, hexadecimal (`0x`), and binary (`0b`) numeric syntax.

### 11.3 Golden simulation

Baseline CPU program:

```bash
python3 tools/dsd8sim.py build/demo/demo.hex \
    --trace build/demo/gold.trace \
    --state-out build/demo/state.json
```

An input program can receive simulated board values:

```bash
python3 tools/dsd8sim.py build/demo/demo.hex \
    --trace build/demo/gold.trace \
    --state-out build/demo/state.json \
    --switches 0xA5 --buttons 0x03
```

Use the NN-aware model for accelerator ports:

```bash
python3 tools/dsd8sim_nn.py build/demo/demo.hex \
    --trace build/demo/gold.trace \
    --state-out build/demo/state.json
```

### 11.4 Direct RTL simulation

```bash
iverilog -g2005 -s tb_dsd8 -o build/demo/tb.vvp \
    '-Ptb_dsd8.TRACE_FILE="build/demo/dut.trace"' \
    rtl/*.v sim/peripherals.v tb/tb_dsd8.v
vvp build/demo/tb.vvp "+IMEM=$(pwd)/build/demo/demo.hex"
diff -s build/demo/gold.trace build/demo/dut.trace
```

Parameter overrides such as `TRACE_FILE` belong to `iverilog` at compile time.
The image path is a `vvp` runtime plusarg.

### 11.5 Automated conformance

Place assembly programs under `tests/conformance/`, then run:

```bash
make conformance
```

Filter by part of a stem:

```bash
python3 scripts/run_conformance.py sample01_multiply
```

### 11.6 Makefile targets

| Target             | Action                                             |
| ------------------ | -------------------------------------------------- |
| `make lint`        | Verilator lint on all RTL with `dsd8_top` as top   |
| `make test`        | compile and execute all module/integration benches |
| `make conformance` | golden-versus-RTL whole-program trace checks       |
| `make all`         | lint, test, conformance                            |
| `make nn`          | regenerate NN assembly programs                    |
| `make bench`       | complete NN benchmark and correctness suite        |
| `make cnn`         | regenerate CNN assembly programs                   |
| `make cnnbench`    | complete CNN benchmark and correctness suite       |
| `make waveform`    | compact self-checking VCD demonstration            |
| `make clean`       | remove generated `build/` directory                |

## 12. Neural-network model and quantization

### 12.1 Dataset and split

The project embeds the 150-sample Iris dataset with four floating-point input
features and three integer classes. `nn/train.py` applies a deterministic random
permutation and a 70/15/15 split:

| Partition  | Samples |
| ---------- | -------:|
| Training   | 105     |
| Validation | 22      |
| Test       | 23      |

Each feature is min-max normalized using the complete dataset's feature minima
and maxima:

```text
x_norm = (x - x_min) / (x_max - x_min)
```

### 12.2 Float model

Architecture:

```text
4 normalized features -> 6 ReLU hidden units -> 3 output logits -> argmax
```

Equations:

```text
h = ReLU(x W1 + b1)
z = h W2 + b2
class = argmax(z)
```

Training uses full-batch gradient descent on softmax cross-entropy:

- 800 epochs;
- learning rate 0.08;
- base seed 1234;
- six restarts (`seed=1234..1239`);
- validation checked every 20 epochs;
- best validation checkpoint retained;
- best restart saved to `nn/data/model_float.npz`.

### 12.3 Int8 quantization

Weights use symmetric per-tensor int8 quantization in `[-127,127]`. Inputs are
mapped from normalized `[0,1]` to integer `[0,127]`:

```text
x_q = round(clamp(x_norm, 0, 1) * 127)
```

Bias is folded into the dot product by appending a virtual activation `127`:

```text
acc = sum(x_q[i] * w_q[i]) + 127 * b_q
```

Both layer shifts are selected by a `16 x 16` search over shift values `0..15`.
The primary criterion is test/calibration classification count; hidden-layer
error breaks ties. The quantized model and test samples are stored in
`nn/data/weights_q.json`.

### 12.4 Bit-exact inference

`nn/nn_ref.py` defines architectural integer behavior:

- every MAC sum wraps to signed 24-bit using `s24`;
- requantization uses arithmetic right shift;
- output saturates to `[-128,127]`;
- hidden activation uses ReLU LUT bank 0;
- final logits use offset-binary LUT bank 2;
- class selection keeps the lower class index on a tie.

Current quantized accuracy:

```text
22/23 = 0.9565 = 95.65%
```

**Methodology qualification:** the current code computes normalization bounds
before the dataset split, and `nn/quantize.py` uses the stored 23-sample subset
while selecting the two requantization shifts. The reported 95.65% is therefore
a reproducible accuracy on the shipped quantization/evaluation set, not a fully
independent post-selection estimate of generalization. A stricter experiment
would derive scaling and shifts from training/calibration data only and retain a
separate untouched test set.

### 12.5 Activation LUTs

Each bank has 256 byte entries:

| Bank | Function               | Output representation                       |
| ----:| ---------------------- | ------------------------------------------- |
| `0`  | ReLU                   | signed input if nonnegative, otherwise zero |
| `1`  | sigmoid                | `round(255/(1+exp(-x/16)))`                 |
| `2`  | offset-binary identity | `idx XOR 0x80`                              |
| `3`  | tanh                   | `round(127*tanh(x/16))`, stored as byte     |

`nn/gen_lut.py` writes JSON, hexadecimal initialization files, and the generated
Verilog case ROM. The generated ROM must not be manually edited.

## 13. NN accelerator architecture

### 13.1 Register interface

The accelerator is an I/O peripheral at `0x50-0x5F`. It starts locked. A write
of `0xA5` to `0x5F` unlocks it; another value written to the key port relocks it.
While locked, accelerator writes are discarded, reads return zero, and requests
complete immediately.

### 13.2 Mathematical operation

For accepted nonzero operand pairs:

```text
acc_next = wrap24(acc + signed8(a) * signed8(w))
q        = sat8(acc >>> shift)
act      = LUT[bank][q as an 8-bit index]
```

If either operand is zero, the MAC pipeline is not started and `SKIPCNT`
increments instead. Executed and skipped counters saturate at 255.

### 13.3 Pipeline

The MAC contains three valid stages:

1. **accept/latch:** capture `a` and `w` when `start` is accepted;
2. **multiply:** calculate signed 8 x 8 product;
3. **accumulate/drain:** sign-extend and add into the 24-bit accumulator while
   maintaining busy until all valid stages have drained.

`busy = v1 | v2 | v3`. Dependent reads and clear operations wait for busy to
deassert.

### 13.4 Blocking and posted modes

`io_bus.NN_POSTED` is passed to `nn_accel.POSTED`:

- `POSTED=0`: a nonzero weight write is ready only while the MAC is not busy;
- `POSTED=1`: weight writes may be accepted without waiting for busy;
- reads of accumulator-dependent registers remain blocked until safe.

The benchmark programs read after each neuron, so posted mode moves the stall
from write time to read time rather than removing it.

### 13.5 Control/status register summary

| Port        | Register     | Function                                      |
| -----------:| ------------ | --------------------------------------------- |
| `0x50`      | `NN_A`       | latch activation operand                      |
| `0x51`      | `NN_W`       | trigger MAC using latched A and written W     |
| `0x52`      | `NN_CTRL`    | bit 0 clear accumulator; bit 1 clear counters |
| `0x53-0x55` | `NN_ACC0-2`  | little-endian accumulator bytes               |
| `0x56`      | `NN_SHIFT`   | right shift `0..15`                           |
| `0x57`      | `NN_QOUT`    | saturated requantized byte                    |
| `0x58`      | `NN_LUT_SEL` | LUT bank `0..3`                               |
| `0x59`      | `NN_ACT`     | activated current accumulator                 |
| `0x5A`      | `NN_LUT_IDX` | direct LUT index                              |
| `0x5B`      | `NN_LUT_VAL` | direct LUT result                             |
| `0x5C`      | `NN_SKIPCNT` | skipped-zero count                            |
| `0x5D`      | `NN_MACCNT`  | executed-MAC count                            |
| `0x5E`      | reserved     | ready, zero read, ignored write               |
| `0x5F`      | `NN_KEY`     | key write; `{busy,unlocked}` status read      |

### 13.6 Minimal accelerator program

```asm
        LDI  R0, 0xA5
        OUT  0x5F, R0       ; unlock
        LDI  R0, 0x03
        OUT  0x52, R0       ; clear accumulator and counters
        LDI  R1, 3
        OUT  0x50, R1       ; A = 3
        LDI  R2, 4
        OUT  0x51, R2       ; acc += 3*4
        IN   R3, 0x53       ; low accumulator byte = 12
        OUT  0x02, R3       ; LEDs = 0x0C
        HLT
```

## 14. NN benchmark software

### 14.1 Program variants

Every sample has five generated implementations that compute the same integer
network:

| Variant | Accelerator | Control style                              | Activation                  |
| ------- |:-----------:| ------------------------------------------ | --------------------------- |
| `b0`    | no          | looped repeated-addition software multiply | software                    |
| `b1`    | no          | looped shift-and-add software multiply     | software                    |
| `a0`    | yes         | looped weights/inputs                      | software using `NN_QOUT`    |
| `a2`    | yes         | looped weights/inputs                      | hardware LUT using `NN_ACT` |
| `a4`    | yes         | fully unrolled immediate weights           | hardware LUT                |

### 14.2 Data-memory layout

| Address range | Use                                                     |
| ------------- | ------------------------------------------------------- |
| `0..29`       | layer-1 transposed weights, bias last per hidden neuron |
| `32..52`      | layer-2 transposed weights, bias last per output neuron |
| `64..70`      | six hidden values plus constant 127                     |
| `72..74`      | three offset-binary output logits                       |
| `80..84`      | four input values plus constant 127                     |
| `96..101`     | software baseline pointers, counters, and sign scratch  |

### 14.3 Timing region

Each generated program writes marker 1 to the LEDs immediately before the
network region and marker 2 immediately after it. The end-to-end testbench
measures:

```text
timed cycles = end_cycle - start_cycle
```

Model/weight setup and final argmax are outside the timed region. Final class is
then written to LEDs.

### 14.4 Program-size guard

`nn/gen_programs.py` refuses programs larger than 512 instructions. Current
maximum sizes are approximately:

| Variant | Maximum instructions |
| ------- | --------------------:|
| `a4`    | 303                  |
| `b0`    | 388                  |
| `b1`    | 434                  |

The generator also proves all shipped software-baseline final sums fit signed
16-bit; the worst absolute sum is 27,722.

## 14A. CNN multi-class extension

A second, coexisting workload runs a tiny four-class CNN on the same unmodified
CPU, accelerator, and activation LUT hardware. No RTL file under `rtl/` or `tb/`
was changed; the extension lives entirely in `cnn/`, `sim/cnn_periph.v`,
`tests/cnn/`, `tools/dsd8sim_cnn.py`, and `scripts/run_cnn.py`.

### 14A.1 Network and reference model

The network is 8x8 image -> 3x3 convolution with four kernels -> ReLU (LUT bank
0) -> 2x2 max-pool -> fully connected 36x4 (bias folded as a virtual activation
127) -> argmax over the four offset-binary logits. `cnn/cnn_ref.py` is the
bit-exact integer source of truth and imports `s24`, `sat8`, and the four LUT
banks from `nn/nn_ref.py`, so the two flows can never drift. Inputs are 8x8
bytes in `0..127`, so hardware zero skipping applies to every zero byte exactly
as the accelerator counts it. `cnn/train_cnn.py` trains the float model on
MNIST digits 0-3, downsampled 28x28 -> 8x8 by area averaging and rescaled to
the 0..16 range the quantizer expects (the IDX files are cached under
`cnn/data/mnist/` and downloaded once if missing; no external ML libraries),
and `cnn/quantize_cnn.py` produces `cnn/data/weights_q.json` plus
`cnn/data/stream.hex` (float test accuracy 0.969, int8 test accuracy 0.969).

### 14A.2 CNN stream peripheral

`sim/cnn_periph.v` is a sim-only peripheral on ports `0x44`-`0x46`:

| Port | Access | Behavior                                            |
| ----:|:------:| --------------------------------------------------- |
| `44` | W      | skip the pointer to the next sample boundary         |
| `45` | R      | next stream byte (image phase)                       |
| `46` | R      | next stream byte (weight phase)                      |

Ports `0x45` and `0x46` are two read windows on one sequential 14-bit pointer
into a 16,128-byte stream: 64 samples x 252 bytes, each sample being 64 image
bytes, 4 x 10 convolution weights, and 4 x 37 folded FC weights. Every accepted
read returns `stream[ptr]` and advances the pointer by one. The stream file is
selected with `+CNNSTREAM=<hex file>` and the starting sample with
`+CNNSAMP=<index>` (default 0), mirroring how `instr_memory` picks its image
with `+IMEM`. The pointer is power-on state: the reset clause does not disturb
it, so the low `rst_n` pulse at bench start leaves the sample selection intact.

### 14A.3 Program variants and data-memory layout

Each sample has four generated implementations of the same integer network. A
fully unrolled `a4` variant was dropped: the conv loop is pointer- and
handshake-bound, so unrolling cannot pay for its instruction-memory cost.

| Variant | Accelerator | Multiply       | Activation |
| ------- |:-----------:| -------------- | ---------- |
| `b0`    | no          | repeated addition | software |
| `b1`    | no          | shift and add  | software   |
| `a0`    | yes         | accelerator MAC | software (`NN_QOUT`) |
| `a2`    | yes         | accelerator MAC | hardware LUT (`NN_ACT`) |

The stream is consumed live: image bytes, convolution weights, and FC weights
are never stored wholesale in data memory. Scratch cells `176..196` hold the
stream window and loop state (kernel byte, row/column pointers, bias tap flag);
the 24-bit software accumulator lives in `R1:R2:R3` for `b0` and in DMEM cells
`181..183` for `b1`, from where a six-instruction transfer moves it to the
register triplet before every `NN_SHIFT`/requant sequence.

### 14A.4 Testbench and runner

`cnn/tb_cnn_system.v` follows the MLP `tb_nn_system.v` protocol (same trace
format, marker convention, and error checks) with `MAX_CYCLES` raised to 8
million for the software baselines, and `tools/dsd8sim_cnn.py` is the CNN-aware
golden simulator implementing identical pointer semantics.
`scripts/run_cnn.py` executes 64 samples x 4 variants and enforces, for every
run: RTL trace equals CNN-aware golden trace, zero testbench protocol errors,
and final LEDs equal `cnn_ref.infer`'s class. The validator additionally
compares the pooled-feature cells (`POOL`, addresses 128..163) and logit cells
(`LOG`, addresses 168..171) byte-exactly against `cnn_ref`. Final classes may
legitimately differ from the dataset label on 2 of the 64 samples; that is the
int8 model's error, not a verification failure.

### 14A.5 CNN benchmark result

Mean over 64 test samples, timed region between the LED markers
(`NN_POSTED = 0`; results are identical for `NN_POSTED = 1`):

| Variant | Mean cycles | Min       | Max       | Golden instrs | vs b0     | vs b1     |
| ------- | -----------:| ---------:| ---------:| --------------:| ---------:| ---------:|
| b0      | 1,202,307   | 1,157,739 | 1,269,487 | 332,617       | 1.0x      | 0.7x      |
| b1      | 790,545     | 783,847   | 798,293   | 208,913       | 1.5x      | 1.0x      |
| a0      | 59,387      | 59,321    | 59,429    | 14,182        | 20.2x     | 13.3x     |
| a2      | 57,731      | 57,697    | 57,765    | 13,696        | 20.8x     | 13.7x     |

All 256 runs pass every check. The accelerator variant retires about 15-24x
fewer golden instructions than the software baselines (24.3x fewer than b0)
and runs about 13-21x fewer RTL cycles: the conv workload is dominated by the
multiply loops and per-tap
pointer/handshake traffic, and the MAC pipeline plus zero skipping removes the
former while the stream peripheral keeps the latter. Program sizes are a0 239,
a2 233, b0 388, and b1 510 of 512 IMEM words.

## 15. Verification and certification

### 15.1 Verification philosophy

The project uses multiple independent views:

1. RTL lint detects structural and synthesis-related problems.
2. Module-focused benches test interface contracts and corner cases.
3. CPU integration tests execute complete programs.
4. Python golden simulation defines architectural behavior independently.
5. Retire traces compare RTL and golden behavior instruction by instruction.
6. NN reference inference checks class and integer arithmetic.
7. End-to-end benchmark tests protocol, trace, result, and performance together.
8. A curated waveform explains timing but does not replace automated checks.

### 15.2 Unit-test inventory

| Testbench            | Main coverage                                                    |
| -------------------- | ---------------------------------------------------------------- |
| `tb_alu.v`           | all ALU opcodes, five corner bytes, 10,000 random vectors, flags |
| `tb_alu_example.v`   | independent worked ALU test pattern                              |
| `tb_control_unit.v`  | fetch, halt, jump/branch, ALU, memory controls                   |
| `tb_cpu.v`           | 51-retirement multiply program and LED `0x5B`                    |
| `tb_data_memory.v`   | initialization, writes, neighboring/top addresses                |
| `tb_flags_reg.v`     | reset, write, hold                                               |
| `tb_instr_decoder.v` | field extraction                                                 |
| `tb_io_bus.v`        | local ports, external forwarding, request-gated ready            |
| `tb_nn_accel.v`      | lock/key, signed MAC, zero skip, stalls, posted mode, LUTs       |
| `tb_nn_act.v`        | saturation for all shifts and all 1,024 LUT entries              |
| `tb_nn_mac.v`        | corners and 10,000 random signed MAC vectors in both modes       |
| `tb_prog_counter.v`  | reset, increment, hold, load, wrap                               |
| `tb_register_file.v` | reset, readback, write-enable behavior                           |

The runner requires each bench to print exactly one final
`TESTBENCH: PASS` or `TESTBENCH: FAIL (...)` line.

### 15.3 Included conformance programs

| Program                 | Expected result                               |
| ----------------------- | --------------------------------------------- |
| `sample01_multiply.asm` | `13*7=91`, `R3=0x5B`, LEDs `0x5B`, 51 retired |
| `sample02_popcount.asm` | population count of `0xB7` is 6, 44 retired   |

These are public worked examples, not the instructor's separate complete
conformance suite.

### 15.4 Trace comparison

`scripts/run_conformance.py`:

1. assembles each program;
2. runs the Python golden simulator;
3. compiles the RTL harness;
4. loads the image through `+IMEM`;
5. runs until halt or limit;
6. compares complete trace lines and lengths;
7. reports the first difference.

### 15.5 End-to-end NN checks

`scripts/run_nn.py` executes 23 samples x 5 variants x 2 posted settings. Each
run must satisfy all of the following:

- RTL trace equals NN-aware golden trace;
- protocol error count is zero;
- no ready-without-request event;
- no excessive I/O stall;
- final LEDs equal `nn_ref` predicted class;
- timing markers are present;
- simulation exits successfully.

`scripts/run_cnn.py` applies the same contract to the CNN extension: 64
samples x 4 variants, each run requiring RTL trace == CNN golden trace, zero
testbench errors, and LEDs == `cnn_ref` class (see 14A.4).

### 15.6 Current certification status

```text
Verilator: clean
Unit tests: 13/13 pass
Included conformance: 2/2 pass
NN configurations: 230/230 pass
CNN configurations: 256/256 pass
Waveform demo: pass
```

## 16. GTKWave and waveform interpretation

### 16.1 Generate the waveform

```bash
make waveform
```

Generated files:

```text
build/waveform/waveform_demo.hex
build/waveform/tb_waveform.vvp
build/waveform/dsd8_wave.vcd
```

Open it:

```bash
gtkwave build/waveform/dsd8_wave.vcd
```

### 16.2 Curated hierarchy

```text
tb_waveform.probe.sys
tb_waveform.probe.cpu
tb_waveform.probe.io
tb_waveform.probe.nn
```

The VCD intentionally excludes memory arrays, full LUT hierarchy, and unrelated
peripheral details. `scripts/run_waveform.py` rejects duplicate signal/scope
definitions.

### 16.3 Recommended radix

| Signal               | Recommended display                        |
| -------------------- | ------------------------------------------ |
| state, pipe-valid    | binary or unsigned                         |
| PC and instructions  | hexadecimal                                |
| ports/data/LEDs      | hexadecimal                                |
| product, accumulator | signed decimal plus hexadecimal if desired |
| counters             | unsigned decimal                           |

### 16.4 Expected event sequence

1. `rst_n` rises after four clock edges.
2. CPU cycles through fetch/decode/execute/writeback for `LDI`.
3. An `OUT` to `0x5F` raises `nn_unlocked`.
4. An `OUT` to `0x52` clears accumulator/counters.
5. `NN_A` captures 3 through port `0x50`.
6. A write of 4 to `0x51` pulses `nn_mac_start`.
7. `nn_pipe_valid` moves through three stage bits while `nn_busy` is high.
8. `nn_product` becomes 12 and `nn_acc` becomes `0x00000C`.
9. CPU reads accumulator byte `0x53` and writes `0x0C` to LED port `0x02`.
10. `HLT` retires and `halted` becomes high.

## 17. Outputs and presentation evidence

### 17.1 Recommended demonstration set

1. **Correctness:** terminal screenshot of 13/13 unit and 2/2 conformance.
2. **Accuracy:** `int8 accuracy 22/23 = 0.9565`.
3. **Performance:** rendered `build/nn/bench.md` table.
4. **One sample:** compare `b0` and `a4` metrics for the same `sNN` input.
5. **Equivalence:** `diff -s gold.trace dut.trace`.
6. **Timing:** GTKWave view of unlock, request/ready, MAC stages, accumulator,
   and LEDs.

### 17.2 Benchmark result

| Variant | Mean cycles | Min       | Max       | vs b0     | vs b1     |
| ------- | -----------:| ---------:| ---------:| ---------:| ---------:|
| b0      | 43,155      | 41,637    | 44,678    | 1.0x      | 0.6x      |
| b1      | 24,427      | 24,135    | 24,654    | 1.8x      | 1.0x      |
| a0      | 2,172       | 2,171     | 2,175     | 19.9x     | 11.2x     |
| a2      | 2,071       | 2,071     | 2,071     | 20.8x     | 11.8x     |
| a4      | **1,087**   | **1,087** | **1,087** | **39.7x** | **22.5x** |

Results are identical for the two posted settings in the shipped workload.

The CNN extension (section 14A.5) adds a second measured workload: over 64
samples the accelerator conv variants run 20.2x/20.8x fewer RTL cycles than the
repeated-addition baseline and retire about 24x fewer golden instructions, with
all 256 end-to-end configurations matching the golden trace and `cnn_ref`
class.

## 18. FPGA deployment status

The RTL is written for synthesis and `dsd8_top` is the intended synthesis top.
However, the current repository is a simulation-complete project rather than a
board-complete project.

Missing board-specific items:

- FPGA family/part selection;
- physical pin constraints (`.xdc`, `.qsf`, or equivalent);
- input clock frequency and PLL/clock divider;
- reset conditioning/debouncing;
- vendor project and timing constraints;
- bitstream generation/programming scripts;
- synthesizable external UART/timer/echo peripherals;
- confirmed ROM initialization procedure for the selected toolchain.

The current `dsd8_top` ties external peripheral response to ready/zero. A board
wrapper or top-level modification is needed for external hardware peripherals.

## 19. Maintenance and extension

### 19.1 Generated files

Do not manually edit:

- `rtl/nn_lut_rom.v` — regenerate with `python3 nn/gen_lut.py`;
- `tests/nn/*.asm` — regenerate with `make nn`;
- files under `build/` — regenerate through the relevant runner.

### 19.2 Change an instruction

All sixteen primary opcodes are assigned. A new instruction requires an explicit
encoding decision. Update datapath/control, assembler, baseline simulator, tests,
and conformance programs together. `dsd8sim_nn.py` inherits baseline execution.

### 19.3 Change the accelerator

Keep these definitions synchronized:

- `rtl/nn_accel.v`, `rtl/nn_mac_pipe.v`, `rtl/nn_act.v`;
- `tools/dsd8sim_nn.py`;
- `nn/nn_ref.py`;
- LUT/program generators;
- unit and end-to-end test expectations;
- this document's register and arithmetic definitions.

### 19.4 Add a peripheral

External ports are already forwarded at `0x20` and above except the NN range.
Implement the simulation behavior in `sim/peripherals.v`, mirror architectural
behavior in `tools/dsd8sim.py`, add protocol tests, and preserve accepted-write
side-effect-once behavior.

### 19.5 Add a waveform signal

Do not dump the complete testbench hierarchy. Add one clean alias in
`tb_waveform`, expose it in exactly one `wave_sys`, `wave_cpu`, `wave_io`, or
`wave_nn` probe, then rerun `make waveform`.

## 20. Troubleshooting

| Symptom                        | Likely cause and action                                           |
| ------------------------------ | ----------------------------------------------------------------- |
| assembler says label redefined | generated/inlined block reused a label; uniquify it               |
| immediate does not fit 8 bits  | use `0..255`; convert signed byte to two's complement             |
| target does not fit 9 bits     | jump/branch target is outside `0..511`                            |
| `$readmemh` cannot open file   | pass an absolute `+IMEM=` path or use project runners             |
| CPU never halts                | missing/reached-wrong `HLT`, bad branch, or exhausted cycle limit |
| trace differs                  | inspect the first differing retire field, not just the whole line |
| `io_ready` high at idle        | bus request gating is broken                                      |
| repeated I/O side effect       | write action is not gated by request and ready acceptance         |
| NN reads always return zero    | accelerator was not unlocked with key `0xA5`                      |
| MAC result has wrong sign      | operand byte was not interpreted as signed int8                   |
| NN read stalls                 | dependent register waits for pipeline `busy` to drain             |
| accuracy fell after retraining | check min-max scaling, bias folding, and shift search             |
| benchmark program too large    | generated instruction count exceeds 512                           |
| GTKWave command missing        | VCD can still be generated; install/copy to a viewer              |
| malformed VCD hierarchy        | expose signal through one probe module only                       |
| FPGA build lacks pins/clock    | board constraints and clock wrapper are not supplied              |

---

# Part II — Formal Academic Project Report

## 21. Abstract

This report presents the design and verification of DSD-8, a custom 8-bit
Harvard-architecture processor, together with an int8 neural-network accelerator
integrated as an I/O peripheral. The processor was implemented in synthesizable
Verilog with a 16-bit fixed instruction format, eight byte-wide registers,
separate instruction and data memories, an arithmetic/logic unit with four
architectural flags, a six-state multicycle controller, and a request/ready I/O
interface. A two-pass assembler and independent Python reference simulator were
developed to support architectural verification through instruction-retirement
trace comparison.

The accelerator provides signed 8-bit multiplication, a wrapping 24-bit
accumulator, zero skipping, saturating operation counters, power-of-two
requantization, and four activation lookup tables. A 4-6-3 multilayer perceptron
trained on the Iris dataset was quantized to int8 and executed through five
software/hardware variants. The quantized model achieved 22 correct predictions
out of 23 test samples (95.65%). The fastest unrolled hardware variant required
1,087 measured cycles on average, compared with 43,155 cycles for repeated-
addition software and 24,427 cycles for shift-and-add software, corresponding to
39.7x and 22.5x speedups. All 230 end-to-end benchmark configurations matched
the golden architectural trace and expected class. A second workload, a
four-class CNN consuming a byte stream through reserved I/O ports, was then
executed on the completely unmodified hardware: accelerator convolution ran
20.8x and 13.7x fewer cycles than the two software baselines over 64 samples,
with all 256 CNN configurations bit-exact against the independent CNN
reference. The project demonstrates a
complete processor, accelerator, software-toolchain, and verification workflow,
while explicitly separating simulation results from unperformed physical FPGA
deployment and synthesis characterization.

## 22. Introduction

Digital system design is most effectively understood when datapath, control,
software, and verification are treated as one system. A processor is not only an
ALU or state machine: it also requires a stable instruction definition, memory
semantics, I/O contracts, executable programs, and a method for deciding whether
the implementation is correct.

DSD-8 was developed as a compact platform in which every architectural state
transition remains inspectable. Its limited 8-bit resources expose the cost of
operations that larger processors hide, particularly multiplication and
wide-precision arithmetic. This limitation motivates the project's novelty: an
int8 neural-network accelerator accessed through the normal I/O bus.

The accelerator integration preserves the baseline instruction set. Existing
programs do not encounter new opcodes, and the extension remains locked after
reset. This makes the project suitable for studying hardware/software
co-design: the same neural-network computation can be expressed entirely in
software or delegated to a specialized datapath and then compared under a
common processor, program, input set, and measurement harness.

The same methodology was then applied to a second, deeper workload without any
RTL change: a four-class CNN (3x3 convolution, ReLU, 2x2 max-pool, fully
connected, argmax) driven through a sim-only streaming peripheral on reserved
ports. Over 64 samples, accelerator-based convolution retires about 24x fewer
instructions and runs about 21x fewer cycles than repeated-addition software
convolution on the identical processor, and all 256 end-to-end configurations
match the independent bit-exact CNN reference.

## 23. Problem statement

The project addresses four linked problems:

1. design a complete, deterministic 8-bit processor in synthesizable RTL;
2. establish a trustworthy method for validating architectural behavior;
3. accelerate signed int8 neural-network arithmetic without breaking the
   baseline ISA or I/O protocol;
4. measure acceleration fairly against software running on the same CPU.

The verification problem is especially important. A testbench that merely
repeats implementation logic can allow the same error to appear in both places.
The solution adopted here combines independent Python models, contract-focused
testbenches, architectural retirement traces, and end-to-end class checking.

## 24. Objectives and success criteria

### 24.1 Functional objectives

- Execute the complete DSD-8 instruction set.
- Implement correct register, memory, PC, and flag behavior.
- Support local and external request/ready I/O.
- Preserve one retirement event per completed instruction.
- Integrate the accelerator at reserved I/O addresses.
- Support signed MAC, zero skip, requantization, and LUT activation.
- Execute a quantized two-layer classifier.
- Execute an additional quantized four-class CNN workload through a streaming
  I/O peripheral with zero changes to processor or accelerator RTL.

### 24.2 Verification objectives

- Lint all RTL without warnings treated as unresolved design defects.
- Pass every included self-checking testbench.
- Match an independent golden trace for whole programs.
- Match NN-aware golden behavior for every generated benchmark program.
- Match CNN-aware golden behavior for every generated CNN benchmark program.
- Check bus protocol errors and bounded hazard stalls.
- Produce a concise waveform demonstrating internal timing.

### 24.3 Performance objectives

- Implement at least two honest scalar software multiplication baselines.
- Run all variants on the same processor and sample set.
- Exclude one-time setup and final class selection from the timed region.
- Report mean, minimum, maximum, and baseline-relative speedup.

## 25. Background and design rationale

### 25.1 Multicycle processor choice

A multicycle controller reduces simultaneous hardware requirements and makes
instruction timing explicit. Fetch, decode, execution, memory/I/O, and
writeback are individually observable. The approach is suitable for an
educational byte-wide design because control decisions can be traced directly
to state transitions.

### 25.2 Harvard architecture choice

Separate instruction and data memories simplify the datapath and permit a
16-bit instruction width alongside 8-bit application data. The 9-bit PC gives a
clear 512-instruction design limit, while byte-addressed data memory naturally
matches the register file and I/O bus.

### 25.3 I/O-mapped accelerator choice

Adding custom opcodes would require changing assembler, decoder, control, and
conformance expectations. An I/O peripheral instead reuses existing `IN` and
`OUT` behavior. This preserves the baseline architectural trace definition and
allows the accelerator to be disabled or locked.

### 25.4 int8 and LUT choice

Integer arithmetic is practical for a small processor and FPGA-oriented
accelerator. Power-of-two requantization replaces division with an arithmetic
shift. Lookup tables provide nonlinear activation without implementing
exponential or hyperbolic functions in the datapath.

## 26. Development methodology

The work followed an incremental hardware/software co-design process:

1. establish baseline ISA and module interfaces;
2. implement and unit-test processor building blocks;
3. create assembler and independent architectural simulator;
4. validate complete programs by retirement trace;
5. train and save a deterministic float model;
6. quantize weights, biases, inputs, and shifts;
7. define bit-exact integer inference;
8. generate activation LUTs from one source;
9. implement MAC, activation, and accelerator-control RTL;
10. add accelerator-focused unit tests;
11. generate accelerated and pure-software assembly variants;
12. run complete golden-versus-RTL and class checks;
13. measure cycle speedups;
14. add a focused waveform and documentation.

Problems discovered during integration were resolved in the source of truth
rather than hidden in the test harness. Examples recorded in `CHANGELOG.md`
include immediate masking for negative weights, unique generated labels,
correct layer weight strides, fitting software baselines into 512 instructions,
tie-correct argmax behavior, and request-gated `io_ready`.

## 27. Processor design and implementation

### 27.1 Datapath implementation

The CPU combines a 9-bit PC, instruction register, fixed-field decoder, 8 x
8-bit register file, 8-bit ALU, flag register, data memory, and writeback mux.
The current instruction PC is retained separately so retirement records identify
the instruction even after fetch advances the architectural PC.

### 27.2 ALU implementation

Addition uses a 9-bit extended sum for carry. Subtraction and comparison use
`a + ~b + 1`, where the ninth result bit represents no borrow. Signed overflow
uses operand and result sign relationships. Zero and negative flags are derived
from the final byte result for every ALU opcode.

### 27.3 Controller implementation

The controller is a six-state synchronous FSM. Combinational outputs default to
inactive every cycle, preventing inferred latches. I/O operations remain in
`MEM_IO` until ready. Branch decisions are combinational functions of the
registered flags and condition field.

### 27.4 Architectural observability

The retire interface records side effects at instruction completion. This is a
stronger and more stable verification boundary than comparing internal control
signals because different legal microarchitectures can produce the same
architectural retirement stream.

## 28. Accelerator design and implementation

### 28.1 Integration

`io_bus` detects the accelerator range only when `NN_ENABLE` is set. Local and
external port behavior remains unchanged. The accelerator's own ready output is
multiplexed onto the CPU bus for selected ports.

### 28.2 Lock and compatibility

The accelerator clears to a locked state. Locked reads return zero and writes
have no accelerator side effect. This ensures a baseline program cannot
accidentally activate specialized behavior simply by reset state. Writing the
key `0xA5` enables the block.

### 28.3 MAC datapath

Operands are interpreted as signed int8. Their product is signed 16-bit and is
sign-extended into the 24-bit accumulator. Natural 24-bit register overflow
implements the required wrap behavior. Pipeline valid bits define busy status
and protect dependent reads.

### 28.4 Zero skipping and statistics

If either operand is zero, multiplication is unnecessary. The operation is
counted as skipped and does not enter the pipeline. Otherwise, the executed-MAC
counter increments. Both counters saturate, avoiding wraparound that would make
long-run statistics misleading.

### 28.5 Requantization and activation

The 24-bit accumulator is arithmetically shifted by a software-selected value.
Values above 127 or below -128 are saturated. The resulting byte either appears
directly at `NN_QOUT` or addresses the selected activation bank at `NN_ACT`.

## 29. Machine-learning deployment flow

### 29.1 Training

The float model has four inputs, six ReLU hidden units, and three output logits.
Min-max scaling is used because quantized inputs are nonnegative `[0,127]`.
Six deterministic restarts reduce dependence on a single initialization.

### 29.2 Quantization

Symmetric weight scales map maximum absolute tensor weights to 127. Biases are
represented as weights attached to a fixed activation 127. Shift values are
searched rather than approximated from a single analytic scale, allowing the
integer implementation to optimize classification while retaining simple
hardware. In the current implementation, that search uses the saved 23-sample
subset and its labels; this reproduces the selected hardware model but means the
same subset is used for parameter selection and the published accuracy.

### 29.3 Program generation

The program generator emits one assembly program for every sample and variant.
Looped variants store transposed weights in data memory. The unrolled variant
places weights in immediate instructions. Software baselines implement signed
16-bit multiplication and requantization using only the baseline ISA.

The CNN generator (`cnn/gen_programs_cnn.py`) follows the same pattern for the
four-class convolutional network: one program per sample and variant
(a0/a2/b0/b1), with image and weight bytes consumed live from the stream
peripheral instead of being stored, and signed 24-bit accumulation plus
requantization implemented identically in the two software baselines.

### 29.4 Bit-exact contract

Correctness means more than obtaining the same class. The Python NN simulator,
RTL, generated programs, and reference inference agree on wrapping, signed-byte
interpretation, saturation, LUT contents, and lower-index tie behavior. The
retire trace checks intermediate architectural effects, while the final LED
check validates the application result.

## 30. Verification methodology

### 30.1 Static verification

Verilator runs with `--lint-only -Wall` and `dsd8_top` as top. The design is
currently lint clean. File-scoped lint waivers are used only where interface
signals are intentionally unused.

### 30.2 Dynamic unit verification

Every testbench is self-checking and contributes a binary pass/fail result.
Randomized ALU and MAC tests supplement directed corner cases. Activation tests
cover all shifts and every entry of all four LUT banks.

### 30.3 Architectural conformance

The Python model and RTL produce the same ten-field line for every retired
instruction. A first-difference report localizes failures to a specific
instruction and side-effect field.

### 30.4 System verification

The NN system bench checks bus invariants and collects timing metrics while
executing real generated programs through the complete CPU. This catches errors
that isolated accelerator testing cannot, such as wrong pointer strides,
incorrect generated labels, tie-breaking errors, or request timing mistakes.

### 30.5 Waveform validation

The waveform bench is self-checking before producing presentation evidence. It
also validates the VCD scope tree. The waveform is therefore a view of an
already checked run rather than an unverified screenshot.

## 31. Results

### 31.1 Functional results

| Category                     | Result       |
| ---------------------------- | ------------:|
| Lint                         | clean        |
| Unit testbenches             | 13/13 pass   |
| Included conformance samples | 2/2 pass     |
| NN end-to-end configurations | 230/230 pass |
| CNN end-to-end configurations | 256/256 pass |
| Waveform demo                | pass         |

### 31.2 Model accuracy

| Model stage               | Test result    |
| ------------------------- | --------------:|
| Quantized bit-exact model | 22/23 = 95.65% |

The available project data records the float model at the same 0.9565 test
accuracy, so quantization preserved the measured classification count.

The CNN extension measures over 64 MNIST digit samples (classes 0-3): the
float model reaches 62/64 = 0.969 and the shipped int8 model the same
62/64 = 0.969. End-to-end verification always
checks LEDs against `cnn_ref`, so the up-to-2 label mismatches are the model's
error, not a verification failure.

### 31.3 Performance results

Mean over 23 test samples:

| Variant                                     | Mean cycles | Speedup vs b0 | Speedup vs b1 |
| ------------------------------------------- | -----------:| -------------:| -------------:|
| b0 repeated addition                        | 43,155      | 1.0x          | 0.6x          |
| b1 shift-and-add                            | 24,427      | 1.8x          | 1.0x          |
| a0 looped accelerator + software activation | 2,172       | 19.9x         | 11.2x         |
| a2 looped accelerator + LUT                 | 2,071       | 20.8x         | 11.8x         |
| a4 unrolled accelerator + LUT               | **1,087**   | **39.7x**     | **22.5x**     |

The CNN workload (64 samples, same measurement rules; details in 14A.5):

| CNN variant                       | Mean cycles | Speedup vs b0 | Speedup vs b1 |
| --------------------------------- | -----------:| -------------:| -------------:|
| b0 software repeated addition     | 1,202,307   | 1.0x          | 0.7x          |
| b1 software shift-and-add         | 790,545     | 1.5x          | 1.0x          |
| a0 accelerator + software act.    | 59,387      | 20.2x         | 13.3x         |
| a2 accelerator + LUT              | **57,731**  | **20.8x**     | **13.7x**     |

### 31.4 Waveform result

The compact 11-instruction demonstration produced:

```text
LEDs           = 0x0C
NN accumulator = 0x00000C
MAC count      = 1
Skip count     = 0
Result         = PASS
```

## 32. Discussion

### 32.1 Meaning of the speedup

The performance comparison uses the same CPU, instruction timing, input
samples, network integers, and timing markers. Therefore, it demonstrates the
benefit of specialized arithmetic and reduced software instruction count rather
than comparing unrelated platforms.

The largest gain is obtained by `a4`, which combines hardware MAC/LUT operations
with unrolled immediate weights. The `a2` result shows that hardware arithmetic
alone already removes most scalar cost. The difference between `a2` and `a4`
reflects loop, pointer, load, and branch overhead.

### 32.2 Software baseline interpretation

Shift-and-add is only approximately 1.8x faster than repeated addition. It uses
fewer loop iterations for large magnitudes but performs more work per iteration.
On this minimal ISA, the extra shifts, sign handling, and wide accumulation
reduce the theoretical advantage.

### 32.3 Posted-mode interpretation

The benchmark result is identical for `POSTED=0` and `POSTED=1`. This does not
mean posting is incorrectly implemented. Current software performs a dependent
read after a group of MAC activity, so any latency not paid at the write is paid
at the read. Greater overlap would require software scheduling that issues
independent operations before consuming the accumulator.

### 32.4 Correctness confidence

Confidence comes from agreement among independently expressed artifacts:

- assembler encoding and RTL decoder;
- Python ISA execution and Verilog retirement;
- Python integer inference and generated assembly;
- generated LUT data and RTL ROM;
- directed/random module tests and whole-program tests.

No single layer alone proves correctness, but their agreement substantially
reduces the chance of a shared unnoticed implementation error.

## 33. Limitations and validity

### 33.1 Internal validity

- The golden simulator and RTL are independently implemented, but both follow
  the same project specification.
- All NN variants are generated from one program generator; generator defects
  are controlled by golden traces and class checks.
- Feature minima/maxima are computed before splitting, and the 23-sample subset
  is used to select quantization shifts. Consequently, 95.65% should be reported
  as shipped-set accuracy rather than an unbiased independent test estimate.
- Timing is cycle-based RTL simulation, not measured wall-clock time.
- The benchmark excludes setup and final argmax by explicit markers for every
  variant.

### 33.2 External validity

- Iris is small, with only four features and three classes.
- A 4-6-3 MLP does not represent the memory and bandwidth demands of modern
  neural networks.
- Simulation cycle speedup does not by itself provide FPGA frequency, area,
  energy, or throughput per watt.
- Behavioral peripherals do not demonstrate physical UART or timer hardware.

### 33.3 Fairness caveats

- Software uses a 16-bit accumulator while hardware uses 24 bits; the generator
  checks that shipped final sums fit 16-bit, preserving result equivalence for
  this workload.
- `a4` includes unrolling as well as hardware acceleration, so its total gain is
  not attributable solely to the MAC.
- Zero skipping is implemented and counted, but the published table does not
  isolate its speed contribution from other architectural differences.

### 33.4 Deployment limitation

The project has not been synthesized, timed, placed, routed, or programmed onto
a specified FPGA board in the current repository. Claims are therefore limited
to RTL behavior and cycle simulation.

## 34. Future work

1. Add board-specific constraints and a verified FPGA programming flow.
2. Implement synthesizable UART, timer, and external peripheral wrappers.
3. Measure synthesis area, Fmax, memory use, power, and energy per inference.
4. Add a small operand FIFO or command queue to exploit posted MAC throughput.
5. Reschedule generated programs to overlap independent MAC operations.
6. Add multiple accumulators to support several neurons in flight.
7. Evaluate larger datasets and network structures.
8. Add configurable accumulator width and per-layer quantization parameters.
9. Extend formal properties for request/ready, retire uniqueness, and lock
   behavior.
10. Add functional coverage and mutation/fault-injection testing.
11. Produce board-visible seven-segment class/cycle displays.
12. Package a stable GTKWave save file with preferred radix and grouping.

## 35. Conclusion

The project successfully combines processor design, toolchain construction,
hardware acceleration, quantized machine learning, and layered verification in
one coherent system. DSD-8 executes its baseline ISA correctly under the
included module and conformance tests. The accelerator integrates without an
ISA change and matches bit-exact reference behavior across all generated
programs. The quantized classifier preserves 95.65% measured accuracy, while
the fastest implementation reduces mean measured execution from 43,155 cycles
to 1,087 cycles.

Equally important, the project produces reproducible evidence: source assembly,
machine images, architectural states, golden and RTL traces, per-run metrics, a
benchmark report, and a focused waveform. The result is not merely an RTL block
but a documented and testable hardware/software system. Physical FPGA
deployment and synthesis characterization remain the principal next steps.

## 36. References

1. *DSD-8 Processor Project Specification*, Digital System Design course
   material, Sukkur IBA University.
2. R. A. Fisher, “The Use of Multiple Measurements in Taxonomic Problems,”
   *Annals of Eugenics*, vol. 7, no. 2, pp. 179-188, 1936.
3. IEEE, *IEEE Standard for Verilog Hardware Description Language*, IEEE Std
   1364-2005.
4. Project source: `rtl/*.v`, architectural implementation.
5. Project source: `tools/dsd8asm.py`, instruction encoding authority.
6. Project source: `tools/dsd8sim.py` and `tools/dsd8sim_nn.py`, golden models.
7. Project source: `nn/train.py`, `nn/quantize.py`, and `nn/nn_ref.py`, model and
   quantization flow.
8. Project source: `scripts/run_conformance.py`, `scripts/run_nn.py`, and
   `scripts/run_waveform.py`, reproducibility and evidence flow.

---

# Appendices

## Appendix A — Complete ISA quick reference

| Mnemonic | Syntax            | Flags | Notes                                         |
| -------- | ----------------- |:-----:| --------------------------------------------- |
| `NOP`    | `NOP`             | -     | retires with no data side effect              |
| `LDI`    | `LDI Rd, imm8`    | -     | unsigned literal `0..255`                     |
| `LD`     | `LD Rd, [Rp]`     | -     | register-indirect byte read                   |
| `ST`     | `ST [Rp], Rs`     | -     | register-indirect byte write                  |
| `ADD`    | `ADD Rd, Ra, Rb`  | ZNCV  | wrapping byte addition                        |
| `SUB`    | `SUB Rd, Ra, Rb`  | ZNCV  | C=1 means no borrow                           |
| `AND`    | `AND Rd, Ra, Rb`  | ZN    | C/V clear                                     |
| `OR`     | `OR Rd, Ra, Rb`   | ZN    | C/V clear                                     |
| `XOR`    | `XOR Rd, Ra, Rb`  | ZN    | C/V clear                                     |
| `SHL`    | `SHL Rd, Ra`      | ZNC   | logical; old bit 7 to C; V clear              |
| `SHR`    | `SHR Rd, Ra`      | ZNC   | logical; old bit 0 to C; V clear              |
| `CMP`    | `CMP Ra, Rb`      | ZNCV  | subtract flags, no destination                |
| `JMP`    | `JMP addr9`       | -     | absolute target                               |
| `BEQ`    | `BEQ addr9`       | -     | branch if Z                                   |
| `BNE`    | `BNE addr9`       | -     | branch if not Z                               |
| `BCS`    | `BCS addr9`       | -     | branch if C                                   |
| `BCC`    | `BCC addr9`       | -     | branch if not C                               |
| `BMI`    | `BMI addr9`       | -     | branch if N                                   |
| `BPL`    | `BPL addr9`       | -     | branch if not N                               |
| `BVS`    | `BVS addr9`       | -     | branch if V                                   |
| `BVC`    | `BVC addr9`       | -     | branch if not V                               |
| `IN`     | `IN Rd, port`     | -     | waits for `io_ready`, then writes Rd          |
| `OUT`    | `OUT port, Rs`    | -     | waits for `io_ready`                          |
| `HLT`    | `HLT`             | -     | retires and halts                             |
| `MOV`    | `MOV Rd, Rs`      | ZN    | pseudo: `OR Rd,Rs,Rs`                         |
| `NOT`    | `NOT Rd,Rs,Rmask` | ZN    | pseudo: XOR with a register containing `0xFF` |

## Appendix B — Complete I/O and accelerator register map

### B.1 Base and simulated peripheral ports

| Port | Name        | Access | Reset/read behavior                 |
| ----:| ----------- |:------:| ----------------------------------- |
| `00` | SWITCHES    | R      | external switch byte                |
| `01` | BUTTONS     | R      | `{3'b000,buttons}`                  |
| `02` | LEDS        | W      | reset to zero                       |
| `10` | SEG_VALUE   | W      | reset to zero                       |
| `11` | SEG_ENABLE  | W      | reset to zero                       |
| `20` | UART_TX     | W      | immediate accept                    |
| `21` | UART_RX     | R      | zero in supplied RTL model          |
| `22` | UART_STATUS | R      | zero in supplied RTL model          |
| `30` | TIMER_COUNT | R      | running byte count                  |
| `31` | TIMER_CTRL  | W      | bit 0 enable, bit 1 clear           |
| `40` | SLOW_ECHO   | R/W    | delayed response, last written byte |

### B.2 NN ports

| Port | Name         | Access | Ready rule while unlocked                                                      |
| ----:| ------------ |:------:| ------------------------------------------------------------------------------ |
| `50` | `NN_A`       | W      | immediate                                                                      |
| `51` | `NN_W`       | W      | posted: immediate; blocking: immediate for zero, otherwise wait until not busy |
| `52` | `NN_CTRL`    | W      | wait until not busy                                                            |
| `53` | `NN_ACC0`    | R      | wait until not busy                                                            |
| `54` | `NN_ACC1`    | R      | wait until not busy                                                            |
| `55` | `NN_ACC2`    | R      | wait until not busy                                                            |
| `56` | `NN_SHIFT`   | W      | wait until not busy                                                            |
| `57` | `NN_QOUT`    | R      | wait until not busy                                                            |
| `58` | `NN_LUT_SEL` | W      | immediate                                                                      |
| `59` | `NN_ACT`     | R      | wait until not busy                                                            |
| `5A` | `NN_LUT_IDX` | W      | immediate                                                                      |
| `5B` | `NN_LUT_VAL` | R      | immediate                                                                      |
| `5C` | `NN_SKIPCNT` | R      | immediate                                                                      |
| `5D` | `NN_MACCNT`  | R      | immediate                                                                      |
| `5E` | reserved     | -      | immediate, zero/ignored                                                        |
| `5F` | `NN_KEY`     | R/W    | immediate                                                                      |

Locked accesses to all NN ports complete immediately; reads are zero and only a
key-port write can change lock state.

### B.3 CNN stream ports (sim-only peripheral)

| Port | Access | Behavior                                        |
| ----:|:------:| ----------------------------------------------- |
| `44` | W      | skip pointer to the next sample boundary        |
| `45` | R      | next stream byte (image phase)                  |
| `46` | R      | next stream byte (weight phase)                 |

These ports exist only in `sim/cnn_periph.v`; reads return `stream[ptr]` and
advance the 14-bit pointer by one. The pointer is power-on state selected by
`+CNNSAMP=<index>`; no reset behavior is defined, and unconnected programs are
unaffected because the ports simply never decode.

## Appendix C — Trace format

Each line is:

```text
seq pc ir rf_we rd_addr rf_data mem_we mem_addr mem_data flags
```

| Field      | Width/display    | Meaning                        |
| ---------- | ---------------- | ------------------------------ |
| `seq`      | 4 decimal digits | retirement sequence number     |
| `pc`       | 3 hex digits     | retiring instruction address   |
| `ir`       | 4 hex digits     | retiring instruction word      |
| `rf_we`    | 1 bit            | register write occurred        |
| `rd_addr`  | 1 hex digit      | destination register or zero   |
| `rf_data`  | 2 hex digits     | written register value or zero |
| `mem_we`   | 1 bit            | data-memory write occurred     |
| `mem_addr` | 2 hex digits     | written address or zero        |
| `mem_data` | 2 hex digits     | written byte or zero           |
| `flags`    | 4 bits           | `ZNCV` after instruction       |

Example:

```text
0001 000 120d 1 1 0d 0 00 00 0000
```

Interpretation: retirement 1, PC 0, instruction `0x120D`, register write enabled,
destination `R1`, value `0x0D`, no data-memory write, flags `0000`.

## Appendix D — Command reference

```bash
# Static and dynamic baseline certification
make lint
make test
make conformance
make all

# NN model/reference/programs/benchmark
python3 nn/nn_ref.py
make nn
make bench
cat build/nn/bench.md

# Compact waveform
make waveform
gtkwave build/waveform/dsd8_wave.vcd

# Assemble with listing
python3 tools/dsd8asm.py input.asm -o output.hex --listing output.lst

# Baseline golden simulation
python3 tools/dsd8sim.py output.hex --trace gold.trace --state-out state.json

# NN-aware golden simulation
python3 tools/dsd8sim_nn.py output.hex --trace gold.trace --state-out state.json

# One conformance filter
python3 scripts/run_conformance.py sample01_multiply

# One sample and one posted setting (quick NN check)
python3 scripts/run_nn.py --samples 0 --posted 1

# CNN programs, one sample, and the full CNN benchmark
python3 cnn/cnn_ref.py
make cnn
python3 scripts/run_cnn.py --samples 0
make cnnbench
cat build/cnn/bench.md

# Retrain the CNN on MNIST and requantize (IDX cached in cnn/data/mnist/)
python3 cnn/train_cnn.py
python3 cnn/quantize_cnn.py

# Regenerate model pipeline when intentionally retraining
python3 nn/train.py
python3 nn/quantize.py
python3 nn/gen_lut.py
python3 nn/gen_programs.py
```

The quick NN command rewrites `build/nn/bench.md` with only the selected subset;
run `make bench` to restore the full 23-sample table.

## Appendix E — Demonstration programs

### E.1 Switches to LEDs

```asm
        IN   R1, 0x00
        OUT  0x02, R1
        HLT
```

Golden simulation with switches `0xA5` should report `R1=165`, `leds=165`, and
three retired instructions.

### E.2 Memory write/read

```asm
        LDI  R1, 0x20
        LDI  R2, 0x55
        ST   [R1], R2
        LD   R3, [R1]
        OUT  0x02, R3
        HLT
```

### E.3 Conditional branch

```asm
        LDI  R1, 10
        LDI  R2, 10
        CMP  R1, R2
        BEQ  EQUAL
        LDI  R3, 0
        JMP  SHOW
EQUAL:  LDI  R3, 1
SHOW:   OUT  0x02, R3
        HLT
```

### E.4 Accelerator MAC

See `sim/waveform_demo.asm` and section 13.6. Expected final LEDs: `0x0C`.

## Appendix F — Generated evidence and file locations

| Evidence                  | Path                                                  |
| ------------------------- | ----------------------------------------------------- |
| unit binaries             | `build/unit/*.vvp`                                    |
| conformance images        | `build/conformance/*.hex`                             |
| conformance golden traces | `build/conformance/*.gold.trace`                      |
| conformance RTL traces    | `build/conformance/*.dut.trace`                       |
| NN benchmark report       | `build/nn/bench.md`                                   |
| NN per-run metrics        | `build/nn/p*/s*/metrics.txt`                          |
| NN per-run traces         | `build/nn/p*/s*/{gold,dut}.trace`                     |
| waveform VCD              | `build/waveform/dsd8_wave.vcd`                        |
| waveform image/binary     | `build/waveform/waveform_demo.hex`, `tb_waveform.vvp` |
| quantized parameters      | `nn/data/weights_q.json`                              |
| float model               | `nn/data/model_float.npz`                             |
| LUT data                  | `nn/data/lut_*.json`, `nn/data/lut_*.hex`             |

## Appendix G — Waveform signal glossary

### G.1 System group

| Signal   | Meaning                              |
| -------- | ------------------------------------ |
| `clk`    | 10 ns-period simulation clock        |
| `rst_n`  | active-low synchronous reset input   |
| `halted` | controller is in sticky halted state |
| `leds`   | current local LED output register    |

### G.2 CPU group

| Signal           | Meaning                                |
| ---------------- | -------------------------------------- |
| `imem_addr`      | current fetch PC                       |
| `imem_data`      | instruction word at fetch PC           |
| `state`          | control FSM state `0..5`               |
| `ir_pc`          | PC associated with latched instruction |
| `ir`             | latched current instruction            |
| `retire`         | instruction completes this cycle       |
| `retire_pc`      | retiring instruction address           |
| `retire_ir`      | retiring instruction word              |
| `retire_rf_we`   | retirement writes a register           |
| `retire_rf_addr` | destination register                   |
| `retire_rf_data` | destination value                      |
| `retire_flags`   | resulting `ZNCV` flags                 |

### G.3 I/O group

| Signal     | Meaning                                   |
| ---------- | ----------------------------------------- |
| `io_rd`    | input request                             |
| `io_wr`    | output request                            |
| `io_ready` | selected target accepts/completes request |
| `io_port`  | 8-bit I/O address                         |
| `io_wdata` | processor-to-device byte                  |
| `io_rdata` | device-to-processor byte                  |

### G.4 NN group

| Signal            | Meaning                        |
| ----------------- | ------------------------------ |
| `unlocked`        | accelerator key accepted       |
| `mac_start`       | nonzero MAC accepted           |
| `busy`            | any MAC pipeline stage valid   |
| `pipe_valid[2:0]` | stage valid bits `{v3,v2,v1}`  |
| `a`               | latched activation operand     |
| `product`         | signed 16-bit pipeline product |
| `acc`             | wrapping 24-bit accumulator    |
| `mac_count`       | executed nonzero operations    |
| `skip_count`      | zero-skipped operations        |

## Appendix H — Reproduction checklist

- [ ] Work from repository root.
- [ ] Confirm Python 3, `iverilog`, `vvp`, and Verilator are available.
- [ ] Run `make all`; record lint, 13/13, and 2/2 results.
- [ ] Run `python3 nn/nn_ref.py`; record 22/23.
- [ ] Run `make bench`; preserve `build/nn/bench.md`.
- [ ] Confirm the report contains no `## Failures` section.
- [ ] Compare at least one `gold.trace` and `dut.trace` with `diff -s`.
- [ ] Run `make waveform`; record `WAVEFORM: PASS`.
- [ ] Open or archive `build/waveform/dsd8_wave.vcd`.
- [ ] Do not claim FPGA synthesis or hardware execution without board evidence.
- [ ] Record tool versions for a final archived submission.
- [ ] Preserve source commit/tag used to generate results.

## Appendix I — Glossary

| Term                 | Definition                                                       |
| -------------------- | ---------------------------------------------------------------- |
| ALU                  | arithmetic and logic unit                                        |
| architectural state  | programmer-visible registers, memory, flags, PC, and I/O effects |
| conformance          | agreement with specified architectural behavior                  |
| DMEM                 | byte-wide data memory                                            |
| FSM                  | finite-state machine                                             |
| golden model         | independent software definition of expected behavior             |
| Harvard architecture | separate instruction and data memories                           |
| HLT                  | instruction that enters the sticky halted state                  |
| IMEM                 | 16-bit instruction memory                                        |
| int8                 | signed 8-bit integer representation                              |
| LUT                  | lookup table                                                     |
| MAC                  | multiply-accumulate operation                                    |
| MLP                  | multilayer perceptron                                            |
| posted write         | accepted write whose dependent result may complete later         |
| requantization       | scaling a wide accumulator back to a bounded integer byte        |
| retire               | completion of one architectural instruction                      |
| RTL                  | register-transfer level hardware description                     |
| saturation           | clamping outside values to a minimum/maximum                     |
| trace                | ordered record of retired instructions and side effects          |
| VCD                  | Value Change Dump waveform file                                  |
| zero skip            | bypassing multiplication when either operand is zero             |

---

**End of combined technical documentation and academic project report.**
