# DSD-8 Student Guide

A walk-through of this repository for students: what the processor is, how it is
organized, how to program and verify it, how the NN accelerator works, and how
to inspect the complete system in GTKWave.

Read `README.md` first for the build commands. This guide explains *why* the
design looks the way it does and teaches you how to work inside it.
`PROJECT_DOCUMENTATION_AND_REPORT.md` is the self-contained submission document
combining the full technical handbook and formal academic report.

---

## 0. Concept guide - the full map, with repo links

Read this section first, then the numbered sections below. Every topic this
document covers is listed here with: the idea to take away, and the exact
file (and line anchors) in this repo where the concept lives. Nothing is
removed from the rest of the guide; this is the connective layer.

### A. Numbers and bytes (8-bit thinking)

| Concept                          | The idea to take away                                                                                                                                                    | Where it lives in this repo                                               |
| -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------- |
| Two's complement in an 8-bit ISA | `LDI` accepts only 0..255; negative weights are masked `& 0xFF` and reinterpreted by signed code at use time                                                             | `tools/dsd8asm.py:72` (`parse_imm`), masking pass in `nn/gen_programs.py` |
| Flags Z N C V                    | Four registered bits, order fixed everywhere (trace field 10, branch conditions, tests)                                                                                  | `rtl/flags_reg.v:9`, `tools/dsd8sim.py:242-246`                           |
| Carry vs borrow                  | ADD sets C when the byte sum overflows (`alu.v:24`); SUB sets C = "no borrow" (`alu.v:13` + the `4'h5/4'hB` branch) - this flips the fixup direction for wide arithmetic | `rtl/alu.v:13,22-31`                                                      |
| Shift flags                      | SHL pushes old bit 7 into C; SHR pushes old bit 0 (both logical, no sign bit)                                                                                            | `rtl/alu.v:39-44`                                                         |

### B. Datapath modules (Part 1)

| Concept                                       | File                               | What to notice                                                                                                |
| --------------------------------------------- | ---------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| 9-bit PC with a forced-load path              | `rtl/prog_counter.v:10-15`         | `pc_load` (branch resolve) beats `pc_en` - a taken branch is a load, not a stall                              |
| Harvard IMEM 512x16 with runtime image switch | `rtl/instr_memory.v:20`            | `-P` can only override root-module parameters, so images switch via the `+IMEM=` plusarg                      |
| Decode fields                                 | `rtl/instr_decoder.v:14-22`        | one module slices `op/rd/rs1/rs2/imm8/addr9/cond/port/io_dir` out of the 16-bit word                          |
| 8x8 register file                             | `rtl/register_file.v`              | R0..R7, single write port, check the write-enable convention                                                  |
| Byte DMEM                                     | `rtl/data_memory.v`                | 256 bytes; all addresses are register-indirect (`[Rn]`) - that is why pointer registers dominate program maps |
| ALU op table                                  | `rtl/alu.v:22-47`                  | 4'h4..4'hA are literally instruction opcodes 4..10; Z is "result is zero regardless of carry" (`alu.v:53`)    |
| Top-level assembly                            | `rtl/dsd8_cpu.v`, `rtl/dsd8_top.v` | glue only - no logic, so module interfaces are the whole story                                                |

### C. The FSM and timing (Part 1)

| Concept        | Where it lives                                           | What matters                                                                                                       |
| -------------- | -------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------ |
| Six states     | `rtl/control_unit.v:21-26`                               | FETCH/DECODE/EXECUTE/MEM_IO/WRITEBACK/HALTED, encoded 0..5                                                         |
| Retire rules   | `rtl/control_unit.v:128` (MEM_IO) and `:157` (WRITEBACK) | exactly one retire per instruction: IN takes the long path through WRITEBACK, ST/OUT/JMP/branch/CMP retire earlier |
| Branch matrix  | `rtl/control_unit.v:44-58`                               | 8 conds map onto Z/N/C/V; `branch_taken` is combinational                                                          |
| I/O handoff    | `rtl/control_unit.v:128-156`                             | MEM_IO loops until `io_ready` rises - that waiting state *is* the bus contract                                     |
| Write-back mux | `rtl/control_unit.v:157-161`                             | `wb_sel` per class; `2'b11` is the IO-read path                                                                    |

### D. The I/O system (Part 1 glue + Part 2)

| Concept                    | Where it lives            | What matters                                                                                               |
| -------------------------- | ------------------------- | ---------------------------------------------------------------------------------------------------------- |
| Request-gated ready        | `rtl/io_bus.v:29,82`      | `io_ready = 0` unless a request is active; never signal ready at idle                                      |
| Address-class decode       | `rtl/io_bus.v:30-36`      | local < 0x20, peripherals 0x20+, `nn_hit` 0x50-0x5F only when `NN_ENABLE`                                  |
| Local port map             | `rtl/io_bus.v:33-36`      | 0x00 switches, 0x01 buttons, 0x02 LEDs, 0x10/0x11 seven-seg                                                |
| Reference peripherals      | `sim/peripherals.v:43-58` | timer 0x30/0x31, SLOW_ECHO 0x40 - the RTL model and the simulator model must behave identically            |
| Software-side port model   | `tools/dsd8sim.py:59-91`  | `io_read`/`io_write` mirror the port map; unmapped ports read 0x00                                         |
| H1 contract (side effects) | `nn/tb_nn_system.v`       | a write lands only when `wr && ready`, exactly once - the NN lock gate and the LED register both obey this |

### E. Toolchain and verification (Part 1)

| Concept                       | Where it lives                                             | What matters                                                                                       |
| ----------------------------- | ---------------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| Assembler (the ISA authority) | `tools/dsd8asm.py:26-52`                                   | `OPCODES`/`BRANCHES` tables: opcode, class letter per mnemonic                                     |
| LD/ST encodings               | `tools/dsd8asm.py:174,185`                                 | `LD Rd,[Rs1]`; `ST [Rs1],Rs2` - note the store's *data* register rides in the `rd` field           |
| Absolute branches             | `tools/dsd8asm.py:226-232`                                     | all jumps/branches take a 9-bit absolute target, not an offset                                     |
| Trace format                  | `tools/dsd8sim.py:236-246` (`format_trace_line` at `:244`) | 10 fields - this exact format is what golden-vs-RTL diffing compares                               |
| Unit test harness             | `scripts/run_unit_tests.py`                                | auto-globs `tb/*.v` except `tb_dsd8.v`; add `tb_<module>.v` and it runs                            |
| Conformance harness           | `scripts/run_conformance.py:34,75,89`                      | assembles `tests/conformance/*.asm`, runs golden + RTL, diffs traces; injects images with `+IMEM=` |
| Lint gate                     | `scripts/lint.sh`                                          | verilator `--lint-only`; waivers are file-scoped, never global                                     |
| Black-box invariant           | `tb/tb_dsd8.v`                                             | DO NOT EDIT - behavioral changes belong in `rtl/` or the golden sim, never in the harness          |
| White-box corpus              | `tb/tb_alu.v` ... `tb/tb_nn_accel.v`                       | module-focused contract tests plus CPU/bus integration; do not copy DUT logic into expectations   |

### F. ISA idioms you will reuse in every program

| Idiom                             | Where a working copy lives                                                               |
| --------------------------------- | ---------------------------------------------------------------------------------------- |
| Negate a byte                     | `nn/gen_programs.py:322-325` (`sw_mul_shift_add`: XOR 0xFF then ADD 1)        |
| 16-bit add with carry fixup       | `nn/gen_programs.py:296-299` (`sw_mul_repeated_add`: ADD low, BCC skip, ADD high) |
| 16-bit subtract with borrow fixup | `nn/gen_programs.py:304-307` (`sw_mul_repeated_add`: SUB low, BCS skip, SUB high) |
| Class selection (argmax)          | `nn/gen_programs.py:118` (`argmax_unsigned`; logits stored offset-binary)    |
| Requant arithmetic shift          | `nn/gen_programs.py:386-398` (`sw_requant`: SHR low/high, C into low MSB, sign refill) |
| Pointer-walk loop                 | `nn/gen_programs.py:362-379` (`sw_advance`), `:143` (`accel_layer`)          |
| Label uniquifier for inlined code | `nn/gen_programs.py:56` (`uid()`)                                            |

### G. The NN accelerator (Part 2)

| Concept                                  | Where it lives                                                        | What matters                                                                                             |
| ---------------------------------------- | --------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| Train -> quantize -> bit-exact reference | `nn/train.py:183,231` + `nn/quantize.py:36` + `nn/nn_ref.py:12,17,40` | fp32 best-of-runs; int8 per-tensor with shift grid search; `s24` wrap / `sat8` checker defines "correct" |
| LUT activation banks                     | `nn/gen_lut.py:42` -> `rtl/nn_lut_rom.v`                              | 4 banks (ReLU / sigmoid / offset-binary / tanh); ROM is generated, never hand-edited                     |
| Pipelined MAC                            | `rtl/nn_mac_pipe.v`                                                   | 3-stage signed pipeline feeding a 24-bit wrap accumulator                                                |
| Zero-skip + counters                     | `rtl/nn_accel.v`                                                      | `SKIPCNT` (0x5C) / executed `MACCNT` (0x5D), both saturate at 255                                        |
| Lock gate (0xA5 to 0x5F)                 | `rtl/nn_accel.v`                                                      | locked: writes dropped, reads 0x00, ready immediate; another key write relocks unless its value is 0xA5  |
| NN port decode                           | `rtl/io_bus.v:30`                                                     | `nn_hit` 0x50-0x5F, `NN_POSTED` selects write pipelining                                                 |
| Timing markers                           | `nn/tb_nn_system.v:120-124`                                           | `OUT 0x02,1` / `OUT 0x02,2` bracket the measured region for the speedup table                            |
| Golden NN simulator                      | `tools/dsd8sim_nn.py:26-95`                                           | `NNCpu` subclass; identical semantics to `nn_accel.v` so traces diff cleanly                             |
| Hazard ceiling                           | `tb/tb_nn_accel.v`, `nn/tb_nn_system.v`                               | register reads may stall at most 4 cycles while the pipeline is busy                                     |

### H. Program/algebra layout for the benchmarks

| Concept                                                    | Where it lives                                                                                                    |
| ---------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------- |
| DMEM slice map (weights / bias / hidden / logits / inputs + S_* scratch) | `nn/gen_programs.py:17-27` (docstring), `:49` (scratch cells) |
| Bias folding: bias enters as input value 127 | `nn/quantize.py:41` + `nn/gen_programs.py:17-27` |
| IMEM budget: 512 instructions hard limit | enforced per variant by `n_instrs` + the `main` guard (`nn/gen_programs.py:504,515`) |
| Program variants per sample | `nn/gen_programs.py:197` (`prog_accel_loop` a2), `:212` (`prog_unrolled` a4), `:479` (`prog_sw` b0/b1 via `sw_mul_repeated_add` :289 / `sw_mul_shift_add` :314) |

### I. Waveform and presentation flow

| Concept | Where it lives | What matters |
|---|---|---|
| Compact demo program | `sim/waveform_demo.asm` | unlocks the NN block, computes `3 * 4`, reads `0x0C`, writes LEDs, halts |
| Waveform testbench | `sim/tb_waveform.v` | self-checks LEDs, accumulator, and counters; dumps only useful signals |
| Tidy VCD hierarchy | `wave_probe` in `sim/tb_waveform.v` | groups signals under `probe.sys`, `probe.cpu`, `probe.io`, and `probe.nn` |
| Waveform runner | `scripts/run_waveform.py` | assembles, pads IMEM, compiles, simulates, verifies VCD structure |
| Build target | `make waveform` | writes `build/waveform/dsd8_wave.vcd`; GTKWave is only needed to view it |

### Suggested reading order through the concepts

1. A + B: build the byte-and-module mental model, then run `make test`.
2. C + D: control flow and the bus contract, then run `make conformance`.
3. E: toolchain - assemble and diff a program you wrote yourself.
4. F + G: copy one idiom from `F`, then extend one idea in `G` without
   breaking `make all`.
5. H: change one constant in `nn/gen_programs.py`, regenerate, inspect the
   trace diff end-to-end.
6. I: run `make waveform`, then correlate CPU retire, I/O handshakes, and the
   three MAC pipeline-valid bits in GTKWave.

## 1. What you are building

Two layers on one repo:

| Part                                  | What it is                                                                                                                                                                                  | Key files                          |
| ------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------- |
| **Part 1 - baseline DSD-8**           | An 8-bit Harvard-architecture CPU written from scratch in synthesizable Verilog: instruction and data memories, register file, ALU, flags, six-state control FSM, an I/O bus with peripherals | `rtl/*.v`, `tb/*` unit testbenches |
| **Part 2 - NN accelerator (novelty)** | An int8 neural-network accelerator attached to the existing I/O bus: pipelined multiply-accumulate, zero-skip, LUT activation, full software baselines for speed comparison                 | `rtl/nn_*.v`, `nn/*.py`            |

Learning goals, in the order the repo teaches them:

1. **RTL fundamentals** - datapath vs control separation, PC/register-file design,
   a clean FSM with retire semantics.
2. **ISA thinking** - instruction encodings, addressing, flags, and the small
   idioms a constrained ISA forces on programmers.
3. **Toolchain literacy** - assembler, golden simulator, trace-based diffing.
4. **Verification discipline** - white-box per-module testbenches, black-box
   conformance, lint, and a regression gate that must never go red.
5. **System integration** - a bus contract that multiple clients (CPU + NN)
   share without breaking H1 ("side effects only when `wr && ready`").
6. **ML in hardware** - training, int8 quantization, pipelined MAC, and honest
   speedup measurement against a fair software baseline.
7. **Waveform literacy** - connect assembly instructions to FSM state, retire,
   I/O request/ready, and accelerator pipeline timing without dumping the full
   design hierarchy.

---

## 2. Repository layout

```
DSD8-gates_of_dispair/
├── rtl/                 synthesizable design
│   ├── prog_counter.v         9-bit PC
│   ├── instr_memory.v         512x16 instruction ROM (+IMEM plusarg loader)
│   ├── instr_decoder.v        decoded fields (op/rd/rs1/rs2/imm8/addr9/cond/port/io_dir)
│   ├── control_unit.v         FETCH..WRITEBACK/HALTED FSM
│   ├── register_file.v        8 x 8-bit regs
│   ├── alu.v                  ADD/SUB/AND/OR/XOR/SHL/SHR/CMP + Z/N/C/V
│   ├── flags_reg.v            Z N C V
│   ├── data_memory.v          256 x 8 DMEM
│   ├── io_bus.v               I/O router + NN bridge (NN_ENABLE/NN_POSTED params)
│   ├── dsd8_cpu.v             glue: state machine driver of the above
│   ├── dsd8_top.v             CPU + IMEM + IO top
│   └── nn_*.v                 Part 2: nn_accel, nn_mac_pipe, nn_act, nn_lut_rom (generated)
├── tb/                  white-box unit testbenches (tb_*.v) + tb_dsd8.v (black-box, DO NOT EDIT)
├── sim/
│   ├── peripherals.v          reference peripheral set for system benches
│   ├── waveform_demo.asm      compact CPU + NN demonstration program
│   └── tb_waveform.v          curated GTKWave/VCD bench
├── tests/conformance/   black-box .asm programs run against the golden simulator
├── tests/nn/            generated per-sample NN programs (a0/a2/a4/b0/b1)
├── tools/               dsd8asm.py (assembler), dsd8sim.py + dsd8sim_nn.py (golden sims)
├── scripts/             lint, unit, conformance, NN bench, and waveform runners
├── nn/                  Part 2 python: train, quantize, nn_ref, gen_lut, gen_programs
├── build/               generated binaries, traces, metrics, benchmark, VCD
└── CHANGELOG.md         design/debug history from Part 2 onward
```

---

## 3. Architecture tour

### 3.1 Datapath snapshot

```
         IMEM 512x16                    DMEM 256x8
          addr9 ─┐                        addr──┐      rdata ─┬──► rf/alu
                 ▼                              │         │
        ┌──────────────────┐   │◄── LD/ST ───┤             ├─ ST ────►│
        │  instr_decoder   │   └─────────────┘             │          │
        │      (static)    │                               │          │
        └──────┬───────────┘          ┌──────────┐         │          │
       op rd rs1 rs2 imm8 cond        │ alu      │◄── a,b ─┤          │
               │                      │ + Z/N/C/V│         │          │
               ▼                      └────┬─────┘         │          │
          ┌──────────────┐ flags_we        │  result       │          │
          │ control_unit │◄─── flags ──────┘               │          │
          │  FSM states: │                                 │          │
          │ FETCH/DECODE/EXECUTE/MEM_IO/WRITEBACK/HALTED   │          │
          └──────┬───────┘                                 │          │
                 │  io_rd/io_wr/io_port ──► io_bus ────────┴──────────┘
                 ▼                                         │
              periph: switches/buttons/LED/7-seg + NN accelerator
```

Key points worth internalizing:

- **Harvard split**: instructions live in IMEM (16-bit words, 9-bit PC), data in
  DMEM (bytes). Programs that need to *store weights* use DMEM; code is fixed.
- **Everything is byte-wide except IMEM and the PC**: the register file is 8 x 8,
  the ALU is 8-bit, so "wide arithmetic" (16/24-bit) is built by hand in
  software or by the NN accelerator.
- **State machine, not microsequencing**: each instruction is FETCH (1 cycle),
  DECODE, EXECUTE, then WRITEBACK or MEM_IO. For `IN`/`OUT` the FSM *waits*
  in MEM_IO until `io_ready` is high - that is the whole bus contract.

### 3.2 The control FSM and retire semantics

States (from `control_unit.v`):

| State     | What happens                                                                           | Retires?                |
| --------- | -------------------------------------------------------------------------------------- | ----------------------- |
| FETCH     | PC presented to IMEM; `pc_en` pulses                                                   | no                      |
| DECODE    | NOP and HLT short-circuit                                                              | **yes**                 |
| EXECUTE   | ALU/LDI path; memory/IO ops hand off to MEM_IO; JMP/branch resolve                     | JMP/branch/CMP: **yes** |
| MEM_IO    | `ST` commits (`mem_we`), `OUT` waits for `io_ready`, `IN` waits then goes to WRITEBACK | `ST`/`OUT`: **yes**     |
| WRITEBACK | register-file write for ALU/LDI/IN/IN-IO path                                          | **yes**                 |
| HALTED_S  | sticky after HLT                                                                       | -                       |

"Retire" has exactly one meaning in this repo: the execution of one instruction
finished, and the black-box testbench records one trace line. Never sample
retire twice on one instruction, never drop a retire: the conformance test will
catch either mistake.

### 3.3 Instruction encoding (16 bits)

| Field    | Bits    | Used by                                   |
| -------- | ------- | ----------------------------------------- |
| `op`     | [15:12] | all                                       |
| `rd`     | [11:9]  | ALU/SHL/SHR/LDI/LD/IN                     |
| `rs1`    | [8:6]   | ALU/SHL/SHR/CMP/LD(addr)/ST(addr)         |
| `rs2`    | [5:3]   | ALU/ST(data)                              |
| `imm8`   | [7:0]   | LDI / port for IN/OUT                     |
| `addr9`  | [8:0]   | JMP / branches (absolute address, 0..511) |
| `cond`   | [11:9]  | branches                                  |
| `io_dir` | [8]     | 0 = IN, 1 = OUT                           |

Mnemonic table (`tools/dsd8asm.py` is the authority):

| op       | Mnemonic                        | Form                           | Semantics                                                      |
| -------- | ------------------------------- | ------------------------------ | -------------------------------------------------------------- |
| 0x0      | NOP                             | `NOP`                          | no-op, retires                                                 |
| 0x1      | LDI                             | `LDI Rd, imm`                  | Rd = imm8 (0..255, treat as two's complement)                  |
| 0x2      | LD                              | `LD Rd, [Rp]`                  | Rd = DMEM[Rp]                                                  |
| 0x3      | ST                              | `ST [Rp], Rs`                  | DMEM[Rp] = Rs                                                  |
| 0x4..0x8 | ADD/SUB/AND/OR/XOR              | `OP Rd, Rs1, Rs2`              | ALU, sets flags                                                |
| 0x9      | SHL                             | `SHL Rd, Rs1`                  | logical left; C = old bit 7                                    |
| 0xA      | SHR                             | `SHR Rd, Rs1`                  | logical right; C = old bit 0                                   |
| 0xB      | CMP                             | `CMP Rs1, Rs2`                 | a - b; sets flags only (compare as unsigned: carry = "a >= b") |
| 0xC      | JMP                             | `JMP addr`                     | absolute 9-bit jump                                            |
| 0xD      | BEQ/BNE/BCS/BCC/BMI/BPL/BVS/BVC | `Bxx addr`                     | branch if cond; absolute 9-bit target                          |
| 0xE      | IN / OUT                        | `IN Rd, port` / `OUT port, Rs` | I/O access (see port map)                                      |
| 0xF      | HLT                             | `HLT`                          | sticky halt                                                    |

Flags order everywhere in this repo is **Z N C V** (`flags_reg.v`, trace field 10,
branch conditions: 000 BEQ, 001 BNE, 010 BCS, 011 BCC, 100 BMI, 101 BPL, 110 BVS, 111 BVC).

The assembler also accepts `MOV Rd,Rs` and `NOT Rd,Rs,Rmask` as
pseudo-instructions encoded as `OR` and `XOR`; they are not extra opcodes.

#### 3.3.1 Idioms you will need constantly

These all come straight from the integer-unit code in `nn/gen_programs.py`:

- **Negate**: `LDI R7,0xFF; XOR Rz,Rz,R7; LDI R7,1; ADD Rz,Rz,R7` (XOR/flip + plus one).
- **16-bit add with carry**: `ADD R2,R2,R5; BCC skip; LDI R?,1; ADD R3,R3,R?` - ADD already
  sets C from the byte sum, so the fixup just adds 1 to the high byte.
- **16-bit subtract with borrow**: `SUB R2,R2,R5; BCS nobr; SUB R3,R3,one` - C=0 means
  borrow happened (see `alu.v`: carry = "no borrow"), so drop 1 from the high byte.
- **Unsigned argmax over stored bytes**: `CMP best,new; BCS keep` uses the
  subtraction carry (`best >= new`) and deliberately keeps the lower class on
  ties. Offset-binary logits make unsigned order match signed-logit order.
- **Signed branch on a byte**: `BMI`/`BPL` test bit 7; two's complement hides
  everything else.
- **16-bit arithmetic right shift for requantization**: shift high, pull the
  shifted-out bit into the low byte's MSB via `BCC fixup; OR Rlow,Rlow,0x80`.

### 3.4 I/O map

`io_bus.v` routes every IN/OUT to one of three classes. `request = rd | wr`;
`io_ready` is 1 only while a request is being serviced (it was deliberately
forced to 0 otherwise - see CHANGELOG 19:42 entry).

| Ports | Class | Ports used |
|---|---|---|
| 0x00-0x1F | local (baseboard) | 0x00 switches (R), 0x01 buttons (R), 0x02 LEDs (W), 0x10 seg_value (W), 0x11 seg_enable (W) |
| 0x20-0x4F | external peripherals | 0x20/0x21/0x22 UART, 0x30/0x31 timer, 0x40 SLOW_ECHO |
| 0x50-0x5F | NN accelerator | see section 6 |
| 0x60-0xFF | external/unmapped | forwarded externally; the supplied model returns 0, drops writes, and responds immediately |

The external peripheral class starts at `0x20`; `io_bus.v` carves out
`0x50-0x5F` for the accelerator when `NN_ENABLE=1`. Everything else at `0x20`
or above is forwarded to the external interface. The behavioral model in
`sim/peripherals.v` implements only UART, timer, and SLOW_ECHO; its default case
defines the non-stalling zero/discard behavior for other addresses.

---

## 4. Toolchain

### 4.0 Tools

Normal simulation needs Python 3 and Icarus Verilog (`iverilog`, `vvp`). Static
lint needs Verilator. GTKWave is optional and only opens the VCD generated by
the waveform target. NumPy is needed only for `nn/train.py` and
`nn/quantize.py`; all generated model data needed by the tests is committed.

```bash
sudo apt install python3 python3-numpy iverilog verilator gtkwave
```

### 4.1 Assemble a program

```bash
mkdir -p build/demo
python3 tools/dsd8asm.py prog.asm -o build/demo/prog.hex \
    --listing build/demo/prog.lst
```

- Labels use `name:` and define an absolute `addr9` instruction address.
  **Repeated labels raise an error** - if you inline the
  same code block more than once (per-fa feature, per-neuron, per-weight) you
  must uniquify (see `nn/gen_programs.py`'s `uid()` helper).
- Immediate operands are always plain integers 0..255 after parse. Negative
  values are *masked by the generator* (`& 0xFF`) and then re-interpreted as
  two's complement by the code that uses them.
- hex output is a bare list of 16-bit words in IMEM order. The optional listing
  shows each address, encoded word, decoded instruction, and label address.

### 4.2 Golden simulate

```bash
# Choose the baseline simulator for ordinary CPU programs:
python3 tools/dsd8sim.py build/demo/prog.hex \
    --trace build/demo/gold.trace --state-out build/demo/gold.json

# Or choose the NN-aware simulator for programs using ports 0x50-0x5F:
python3 tools/dsd8sim_nn.py build/demo/prog.hex \
    --trace build/demo/gold.trace --state-out build/demo/gold.json
```

`dsd8sim.py` is the plain model; `dsd8sim_nn.py` is a subclass that adds exactly
the NN register semantics (zero-skip counts, s24 wrap, sat8 requant, LUT banks).
The golden produces:

- **10-field trace** - `seq pc ir rf_we rd_addr rf_data mem_we mem_addr mem_data flags`.
- **final state JSON** - the baseline model includes registers, flags, board
  outputs, UART log, and nonzero DMEM; the NN-aware model adds accumulator and
  MAC/skip counters.

The baseline simulator also accepts `--switches 0xNN` and `--buttons 0xNN`, so
an `IN` program can be tested without writing a new testbench.

### 4.3 Run against RTL

```bash
iverilog -g2005 -s tb_dsd8 -o build/demo/tb.vvp \
    '-Ptb_dsd8.TRACE_FILE="build/demo/dut.trace"' \
    rtl/*.v sim/peripherals.v tb/tb_dsd8.v
vvp build/demo/tb.vvp "+IMEM=$(pwd)/build/demo/prog.hex"
diff -s build/demo/gold.trace build/demo/dut.trace
```

Two things make this work - worth knowing before you hit the same walls:

- **iverilog `-P` limitation**: `-P` can only override *root-module* parameters
  and must be passed while compiling, not to `vvp`. IMEM contents therefore use
  the runtime `+IMEM=path` plusarg, while the trace filename is a root testbench
  parameter.
- **Trace identically formatted on both sides** - diff must be byte-for-byte,
  otherwise the conformance run fails.

### 4.4 Lint, unit tests, conformance

```bash
make all          # lint + test + conformance, in that order
```

- `lint`: verilator `--lint-only`; catches latches, width bugs, unused ports.
- `test`/`run_unit_tests.py`: every `tb/*.v` except `tb_dsd8.v` (which tests
  whole-program behavior); add a module? add a testbench named `tb_<mod>.v`.
- `conformance`/`run_conformance.py`: assemble `tests/conformance/*.asm`, run
  through dsd8sim (golden) and RTL (`tb_dsd8` + `+IMEM=`), diff the traces.
  The two included samples are public worked examples, not the instructor's
  separate complete conformance corpus.

Keep these three green for every commit. The CHANGELOG and the test gate will
not forgive red.

### 4.5 Generate a curated GTKWave waveform

```bash
make waveform
gtkwave build/waveform/dsd8_wave.vcd
```

The build target performs more than `$dumpvars`:

1. assembles `sim/waveform_demo.asm`,
2. pads the image to 512 words to keep `$readmemh` output clean,
3. compiles `sim/tb_waveform.v` with the full CPU, bus, and NN RTL,
4. simulates and checks `LEDs=0x0C`, accumulator `0x00000C`, MAC count 1,
5. validates the VCD hierarchy for duplicate scopes/signals.

The VCD deliberately omits register-file arrays, instruction/data memories,
LUT contents, and unrelated peripheral internals. Signals are grouped under:

```text
tb_waveform.probe.sys
tb_waveform.probe.cpu
tb_waveform.probe.io
tb_waveform.probe.nn
```

Useful CPU-state values in the waveform are `0=FETCH`, `1=DECODE`, `2=EXECUTE`,
`3=MEM_IO`, `4=WRITEBACK`, and `5=HALTED_S`. For the NN pipeline,
`pipe_valid[0]`, `[1]`, and `[2]` correspond to its three valid stages.

GTKWave is not required to *generate* the file. If it is not installed, copy
`build/waveform/dsd8_wave.vcd` to a machine with GTKWave or another VCD viewer.

### 4.6 Know where generated evidence goes

| Evidence | Output |
|---|---|
| CPU conformance | `build/conformance/*.gold.trace`, `*.dut.trace`, `*.hex`, `*.vvp` |
| Module tests | `build/unit/*.vvp` |
| NN summary | `build/nn/bench.md` |
| NN run | `build/nn/p<posted>/sNN_<variant>/{metrics.txt,gold.trace,dut.trace}` |
| Waveform | `build/waveform/dsd8_wave.vcd` |

---

## 5. Verification methodology (short course)

**Layer 1 - white-box module-focused tests.** Testbenches under `tb/` cover the
CPU building blocks and accelerator contract areas. They test the *interface
contract*, not copied internals. `tb_alu.v`, for example, drives random and
corner vectors and checks add carry, subtract borrow, shift results, and flags.
If a contract changes, update the implementation, reference behavior, and test
together rather than silently weakening the assertion.

**Layer 2 - unit tests of the glue.** The CPU is treated as an integration
point; `tb_io_bus.v` etc. prove the modules agree with each other.

**Layer 3 - conformance (black-box).** Assemble, run on golden simulator and
RTL, diff traces. Pinpoint errors fast: a mismatch at trace line N means the
*N*th retired instruction diverged; compare `retire_*` fields, not hex.
Three things worth knowing here:

- as long as you don't edit `tb_dsd8.v`, all conformance behavior comes from
  `rtl/`, and the sim never silently accepts a wrong result.
- the golden and RTL must produce *the same trace* even though the golden is
  written in Python and RTL in Verilog - that is the point.
- an instruction/cycle-limit warning is a real incomplete run. The included
  script compares complete trace lengths, so matching prefixes with different
  lengths still fail and must be investigated.

**Layer 4 - NN system-level.** `nn/tb_nn_system.v` runs the accelerator's
whole-program context and additionally asserts two bus invariants:
(i) `io_ready && !request` never happens, (ii) requests stall at most 4 cycles.

**Observability layer - curated waveform.** `sim/tb_waveform.v` is not a
replacement for assertions or trace comparison. It is a compact debug and
presentation view that lets you explain *why* the verified result occurred:
instruction fetch and FSM state, retire, request/ready transfer, MAC pipeline
valid bits, product, accumulator, counters, and final LEDs.

---

## 6. The NN accelerator (Part 2)

### 6.1 The math pipeline

The accelerator computes one input vector times one weight matrix, in two
layers, entirely in int8:

1. **MAC**: `acc += a * w` with both operands signed 8-bit and a 24-bit
   accumulator with wrap-around (`s24`). This matches the golden Python model
   bit-for-bit.
2. **Zero skip**: if `a == 0` or `w == 0`, the pipeline is *not* entered at all;
   `SKIPCNT` (port 0x5C) counts these. Executed MACs count on port 0x5D
   (saturating at 255). This is your speedup weapon: many bytes in a real
   workload are zero, so a real multiply never runs for them.
3. **Requant**: signed saturate to [-128,127] of `acc >> shift`.
4. **LUT activation**: two instances of `nn_lut_rom.v` provide four banks -
   0 ReLU, 1 sigmoid(x*16) scaled to 0..255, 2 offset-binary `(idx ^ 0x80)`,
   3 tanh * 127 - all generated by `nn/gen_lut.py`.
5. **Port folding of bias**: the bias is just another input with value 127, times
   a separate weight. This removes one adder.

The whole accelerator hangs off the **same `io_ready` handshake** the CPU
already uses for LEDs/timers. `NN_POSTED = 1` permits several writes before you
wait (speed) but forces hazard-free register reads to check `busy`.

### 6.2 Port map (0x50-0x5F)

| Port    | Name       | Dir | Behavior                                                                            |
| ------- | ---------- | --- | ----------------------------------------------------------------------------------- |
| 0x50    | NN_A       | W   | latches the *a* operand; effect only when `wr && ready`                             |
| 0x51    | NN_W       | W   | latches *w* and **starts a MAC** from NN_A*x NN_W (zero-skip counts)                |
| 0x52    | NN_CTRL    | W   | bit0: clear acc; bit1: clear SKIPCNT/MACCNT                                         |
| 0x53-55 | NN_ACC0-2  | R   | the 24-bit accumulator, low/mid/high bytes                                          |
| 0x56    | NN_SHIFT   | W   | requant right-shift amount 0..15                                                    |
| 0x57    | NN_QOUT    | R   | `sat8(acc >> shift)`                                                                |
| 0x58    | NN_LUT_SEL | W   | LUT bank 0..3                                                                       |
| 0x59    | NN_ACT     | R   | LUT[bank][sat8(acc >> shift)]                                                       |
| 0x5A    | NN_LUT_IDX | W   | a direct LUT address 0..255                                                         |
| 0x5B    | NN_LUT_VAL | R   | LUT[bank][NN_LUT_IDX]                                                               |
| 0x5C    | NN_SKIPCNT | R   | zero-skipped MACs (saturates at 255)                                                |
| 0x5D    | NN_MACCNT  | R   | executed MACs (saturates at 255)                                                    |
| 0x5E    | -          | -   | reserved/unmapped                                                                   |
| 0x5F    | NN_KEY     | W/R | W 0xA5 = **unlock**; any other W value re-locks. R returns `{6'b0, busy, unlocked}` |

**Lock gate semantics** (the part that trips everyone): after reset the
accelerator is *locked*. Locked means: writes go nowhere, reads return 0x00, and
`io_ready` is immediate. Unlock with `LDI R0,0xA5; OUT 0x5F,R0`. This is checked by
`tb_nn_accel.v` so the "fake unlock" (anything other than 0xA5) is also tested.

**Block diagram (ports only):**

```
 CPU ── io_port 0x50 .. 0x5F ──► decode in nn_accel.v
                                   └─► ┌──────────────────┐
                                       │  nn_mac_pipe.v   │  3-stage signed MAC
                                       └────────┬─────────┘
                                                │  (zero-skip throttled)
                                       ┌────────▼─────────┐
                                       │  24-bit accumulator (wrap) │
                                       └────────┬─────────┘
                                       ┌────────▼─────────┐
                                       │   nn_act.v       │  shift + sat8 + 2x nn_lut_rom
                                       └────────┬─────────┘
             read ports: acc bytes / sat8 requant / activated / counters
```

### 6.3 Where the software side lives

| Step                           | File                 | Command                      |
| ------------------------------ | -------------------- | ---------------------------- |
| Train fp32 model               | `nn/train.py`        | `python3 nn/train.py`        |
| Quantize to int8 + pick shifts | `nn/quantize.py`     | `python3 nn/quantize.py`     |
| Bit-exact reference            | `nn/nn_ref.py`       | `python3 nn/nn_ref.py`       |
| Activation LUTs                | `nn/gen_lut.py`      | `python3 nn/gen_lut.py`      |
| Generate the programs          | `nn/gen_programs.py` | `python3 nn/gen_programs.py` |

Two details new students get wrong:

- **Inputs are min-max scaled to [0,1] then quantized** - do NOT standardize
  (z-score). The int8 grid cannot represent negative inputs the same way, and
  accuracy collapses. `quantize.py` documents the grid-search balance for
  `shift1`/`shift2`.
- **Bias folding is required for exactness** - the bias lives in the LUT path
  as an extra activation input `127×b_q`, not as a sloppy rounding step.

---

## 7. How to work in this repo (recipes)

### 7.0 Write and run your own processor program

Start with the smallest externally visible program possible:

```asm
        IN   R1, 0x00       ; switches
        OUT  0x02, R1       ; LEDs
        HLT
```

Then assemble and inspect final state:

```bash
mkdir -p build/demo
python3 tools/dsd8asm.py demo.asm -o build/demo/demo.hex \
    --listing build/demo/demo.lst
python3 tools/dsd8sim.py build/demo/demo.hex \
    --trace build/demo/gold.trace \
    --state-out build/demo/state.json \
    --switches 0xA5
cat build/demo/state.json
```

Expected essentials are `halted: true`, three retired instructions, `R1=165`,
and `leds=165` (`0xA5`). Once the golden run is right, run the image on RTL as
shown in section 4.3. Use `dsd8sim_nn.py` for programs that access `0x50-0x5F`.

### 7.1 Add a new instruction

1. First decide how the instruction is encoded. All sixteen primary opcodes are
   already assigned, so a genuinely new operation requires repurposing an
   encoding or defining a sub-encoding rather than casually picking a free one.
2. Update the relevant datapath block and `control_unit.v`. The current
   `instr_decoder.v` only slices fields; change it only if the new format needs
   different fields.
3. Update `tools/dsd8asm.py` and `tools/dsd8sim.py` together.
   `tools/dsd8sim_nn.py` inherits baseline instruction execution.
4. Add directed and corner tests, then extend the conformance assembly corpus.
5. Run `make all`; an ISA change is incomplete until golden and RTL traces agree.

### 7.2 Add a peripheral

1. Choose a port that does not collide with local ports or `0x50-0x5F`.
2. External ports at `0x20` and above are already forwarded. Add behavior to
   `sim/peripherals.v`; change `io_bus.v` only for a new local/special decode.
3. Mirror architectural read/write behavior in `tools/dsd8sim.py` when programs
   using the port must participate in golden trace testing.
4. Test request/ready timing and the H1 side-effect-once rule, then run
   conformance and any relevant system bench.

### 7.3 Modify the NN

1. Do not hand-edit `rtl/nn_lut_rom.v`; run `nn/gen_lut.py` instead.
2. Any accelerator tweak (e.g., different accumulator width) must be mirrored
   in **all four places at once**: `nn_accel/nn_mac_pipe/nn_act`, `dsd8sim_nn.py`,
   `nn/nn_ref.py`, and the unit test expectations.
3. Keep conformance green before you touch anything else - the processor does
   not care that you added an accelerator, this is the point.

### 7.4 Write a benchmark program

All the building blocks you should copy live in `nn/gen_programs.py`:

- `unlock`, `load_inputs_regs` / `store_block` / `data_init`: the unlock gate
  and the DMEM fill loops (pointers live in the `S_*` scratch cells, `:49`).
- `accel_layer` (a-variants) / `sw_layer` (b-variants): the classic
  "pointer walk, MAC, store, requant, LUT" pattern, once per neuron.
- `sw_mul_repeated_add` (b0) / `sw_mul_shift_add` (b1): the two software
  multiply bodies - 16-bit accumulator, carry/borrow fixups included.
- `sw_requant`: software requantisation + ReLU / offset-binary activation.
- `argmax_unsigned`: XOR-and-compare idiom; logits are stored offset-binary,
  so a single unsigned compare picks the class.
- `marker`: `OUT 0x02,1` / `OUT 0x02,2` - `tb_nn_system.v` measures cycles
  between the two markers; that is what goes in the speedup table.

Remember the IMEM limit: **512 instructions** (9-bit PC). The generator
enforces it per variant (`n_instrs` + the guard in `main`) and prints the
worst case; current maximum: a4 = 303, b1 = 434, b0 = 388 instructions.

### 7.5 Extend the waveform safely

Do not replace the curated probe with `$dumpvars(0, tb_waveform)`: that dumps
memories, ROM hierarchy, peripheral internals, and thousands of irrelevant
signals. Instead:

1. add a clean alias in `tb_waveform`,
2. expose it in exactly one of `wave_sys`, `wave_cpu`, `wave_io`, or `wave_nn`,
3. rerun `make waveform`,
4. let `check_vcd_hierarchy()` reject duplicate scope/signal definitions.

Keep the demo short. For long NN benchmark traces, use the textual retire trace
and metrics first, then create a focused waveform only around the behavior under
investigation.

### 7.6 Keep the changelog current

`CHANGELOG.md` records every file change with a full timestamp
(`YYYY-MM-DD HH:MM`) and a reason. If you change something and the log does not
record it, assume it never happened. This is not bureaucracy: it is how you
will reconstruct a design-debug history days later.

### 7.7 Target a physical FPGA

`rtl/dsd8_top.v` is the synthesizable top-level interface, but this checkout is
simulation-ready rather than board-ready. It does not contain an `.xdc`, `.qsf`,
PLL/clock wrapper, vendor project, or bitstream/programming script. The models in
`sim/peripherals.v` are behavioral simulation components and are not part of
`dsd8_top`; the current top ties external peripheral response to ready/zero.

For hardware, add the selected board's clock/reset and pin constraints, arrange
tool-supported initialization of the instruction ROM image, and add a board
wrapper or change the top if external hardware peripherals are required. Then
synthesize `dsd8_top`. Do not claim an FPGA demonstration from a simulation-only
run.

---

## 8. Troubleshooting quick reference

| Symptom                              | Likely cause                                                              |
| ------------------------------------ | ------------------------------------------------------------------------- |
| "label redefined" in assembler       | Inlined code block reused labels; uniquify them (`uid()` pattern)         |
| "value ... does not fit in 9 bits"   | A jump/branch label or numeric target is outside instruction addresses 0..511 |
| parse_imm rejects a weight           | Negative values need `& 0xFF` masking before printing                     |
| `io_ready` high with no request      | Bus idle path bug - the contract is request-gated; check `io_bus.v`       |
| stalls > 4 cycles in tb_nn_system    | Hazard not decoded correctly in NN; check port + busy semantics           |
| int8 accuracy drop vs float          | Input scaling (must be min-max, not standardize) or shift grid missing    |
| golden sim won't match RTL on IN/OUT | Remember H1: side effects only when `wr && ready`; lock gate drops writes |
| diff at trace line N                 | Compare fields one by one - don't assume the whole line is wrong          |
| `gtkwave: command not found`         | VCD generation still works; install GTKWave or move the VCD to a viewer  |
| no `dsd8_wave.vcd`                   | Run `make waveform`; inspect assembler/iverilog/vvp error above it        |
| malformed/duplicate VCD scopes       | Add signals through one `wave_*` probe module, never loose repeated dumps |
| waveform LEDs are not `0x0C`         | Check unlock, clear, `NN_A=3`, `NN_W=4`, readback, then the bus handshake |
| `$readmemh` cannot open image        | Use an absolute `+IMEM=` path; the runners already construct one          |
| FPGA build has missing pins/clock    | No board constraints or vendor project are shipped; add them per board    |

---

## 9. Status and results

Everything below is verified; the numbers come from `build/nn/bench.md`
(regenerate any time with `make bench`).

- **Part 1 (baseline DSD-8): done.** Lint clean (verilator `-Wall`),
  13/13 unit testbenches, conformance 2/2 (golden vs RTL traces
  identical).
- **Part 2 (NN accelerator): done, certified end-to-end.** For all 23
  test samples x all 5 variants x both `NN_POSTED` settings: RTL trace ==
  golden trace, 0 testbench errors (no ready-without-request, no stall
  > 4 cycles), final LED value == the class `nn/nn_ref.py` predicts.
- **Software baselines: done.** b0 (repeated-addition) and b1
  (shift-and-add) both use 16-bit accumulators guarded by `check_int16`
  (worst-case accumulator fits int16), fit IMEM (worst case 434
  instructions), and never touch the accelerator.
- **Waveform demonstration: done.** `make waveform` self-checks the 11-word
  CPU/accelerator program and emits a curated VCD with accumulator and LEDs at
  `0x0C`, one executed MAC, and zero skipped MACs.
- **Physical FPGA deployment: not included.** The RTL top exists, but this
  repository has no board constraints, vendor project, or programming flow.

Measured timed-region cycles (mean over 23 Iris test samples; identical
for POSTED=0 and POSTED=1):

| Variant | What it is | Mean cycles | vs b0 | vs b1 |
|---|---|---:|---:|---:|
| b0 | software, repeated-addition multiply | 43155 | 1.0x | 0.6x |
| b1 | software, shift-and-add multiply | 24427 | 1.8x | 1.0x |
| a0 | accelerator, looped, software activation | 2172 | 19.9x | 11.2x |
| a2 | accelerator, looped, LUT activation | 2071 | 20.8x | 11.8x |
| a4 | accelerator, unrolled, LUT activation | 1087 | 39.7x | 22.5x |

Two honest observations worth repeating in a report:

- b1 is only ~1.8x faster than b0: shift-and-add trades loop trips for
  more instructions per trip, so the win on this 8-bit ISA is modest.
- `NN_POSTED=1` measures identically to `NN_POSTED=0` here: every MAC
  write is followed by an accumulator/activation read, so the pipeline
  latency is paid at the read instead of the write. Posting moves the
  stall; it does not remove it. Hiding it would need software
  restructuring (issue several MACs before reading results).

Suggested first-week checklist for a new student:

1. `make all` - get a green baseline.
2. `make bench` - regenerate `build/nn/bench.md`; watch one variant run.
3. `make waveform` - open the compact CPU/bus/MAC timing view.
4. Assemble and run `tests/conformance/sample01_multiply.asm`; read its trace.
5. Write a 5-instruction program of your own, assemble, golden-sim, and diff.
6. Read `rtl/control_unit.v` end to end, then `rtl/alu.v`.
7. Skim `CHANGELOG.md` - design decisions are annotated with reasons.

---

## 10. The CNN extension (cnn/): 4-class image classification on the same DSD-8

The MLP flow of sections 6-7 is untouched and still passes `make all`. The CNN
adds a second, coexisting workload under `cnn/` that reuses the same CPU, the
same accelerator, and the same LUT ROM to run a tiny convolutional network over
8x8 images. Nothing in `rtl/`, `nn/`, `tb/`, or `tests/nn/` changed; the new
files are `cnn/*`, `sim/cnn_periph.v`, `tools/dsd8sim_cnn.py`,
`cnn/tb_cnn_system.v`, `scripts/run_cnn.py`, and the generated `tests/cnn/`.

### What the network is

8x8 uint8 image -> 4 conv 3x3 filters (stride 1) -> ReLU -> 2x2 max-pool ->
36 features -> fully-connected 36x4 -> unsigned argmax -> LEDs 0..3. All
arithmetic is int8 with power-of-two requantization, exactly like the MLP:

- `cnn/train_cnn.py` trains the float model (`cnn/data/model_float.npz`) on
  MNIST digits 0-3 downsampled to 8x8 by area averaging -- no sklearn anywhere;
  the IDX files are cached in `cnn/data/mnist/` and downloaded once if missing.
- `cnn/quantize_cnn.py` emits `cnn/data/weights_q.json` (conv scale D1 = 8.058,
  logit scale d2 = 32.743, biases folded as a virtual activation of 127) and
  `cnn/data/stream.hex` (64 samples x 252 bytes). Measured accuracy: float
  0.969, int8 0.969 -- so 2 of the 64 test samples predict a class different
  from the truth, which is fine: the contract is RTL == golden == `cnn_ref`.
- `cnn/cnn_ref.py` is the bit-exact integer reference (s24 wrap-around
  arithmetic, sat8, ReLU bank 0, offset-binary bank 2). Every program must
  reproduce it byte for byte.

### The stream peripheral (sim only, ports 0x44-0x46)

The MLP loads its whole weight set once; the CNN streams per-sample data
instead, because each sample carries its own 8x8 image and 188 weight bytes:

- `0x44` (write): skip the pointer to the next sample boundary (+252 bytes).
- `0x45`, `0x46` (read): the next stream byte -- two windows on ONE sequential
  pointer, so the 104 init bytes (64 image + 40 conv weights) and the 148 FC
  bytes (4 classes x (36 weights + bias)) come from one shared stream.

`sim/cnn_periph.v` implements it with the same `periph_*` handshake as the
reference peripherals (ready only on request), so the bench swap is one word:
`dsd8_ref_peripherals` -> `cnn_periph`. `+CNNSTREAM=<file>` and `+CNNSAMP=<idx>`
pick the stream file and starting sample, mirroring `+IMEM`. The golden
simulator `tools/dsd8sim_cnn.py` (`CNNCpu`) models the exact same semantics:
each accepted IN returns `stream[ptr]` and advances the pointer by one.

### The four variants (64 programs each, one per test sample)

| Variant | Conv | ReLU | IMEM used (of 512) |
|---|---|---|---:|
| b0 | software, repeated-addition multiply | software | 388 |
| b1 | software, shift-and-add multiply | software | 510 |
| a0 | accelerator MAC pipeline | software | 239 |
| a2 | accelerator MAC pipeline | LUT bank 0 | 233 |

FC is always software (36 streamed weights + bias per class), logits go through
LUT bank 2, and `argmax4` picks the class over unsigned offset-binary bytes.
An unrolled a4 variant was tried and dropped: the conv loop is pointer- and
handshake-bound, not MAC-bound, so unrolling buys nothing measurable.

### How it is certified

Same discipline as the MLP: `cnn/gen_programs_cnn.py` emits the 256 programs
plus the stream; `tools/dsd8sim_cnn.py` executes them bit-exactly;
`cnn/tb_cnn_system.v` + `scripts/run_cnn.py` require the RTL retire trace to be
identical to the golden trace, zero testbench protocol errors, and LEDs ==
`cnn_ref.infer`. Current status: all 64 samples x 4 variants pass on LEDs and
are byte-exact on the intermediate DMEM too (POOL at 128..163, LOG at 168..171,
compared against `cnn_ref.conv_relu/pool/fc`). Golden-sim mean instructions per
image: a2 13.7k, a0 14.2k, b1 208.9k, b0 332.6k -- about 24x fewer retired
instructions and ~21x fewer RTL cycles for the accelerator conv than the
repeated-addition baseline b0 (13.3-13.7x fewer cycles than b1)
(cycle table: `build/cnn/bench.md`).

### Hands-on

```
make cnn                 # regenerate tests/cnn/*.asm + stream.hex
make cnnbench            # full RTL-vs-golden bench -> build/cnn/bench.md
python3 scripts/run_cnn.py --samples 0    # quick single-sample check
python3 cnn/train_cnn.py && python3 cnn/quantize_cnn.py
                         # retrain on MNIST + requantize (IDX files download
                         # once into cnn/data/mnist/ if missing)
```

Debugging recipe: run the golden sim, dump DMEM 128..163 (POOL) and 168..171
(LOG), and diff against `cnn_ref.pool(cnn_ref.conv_relu(model, x))` and
`cnn_ref.fc(...)` before suspecting the LEDs.
