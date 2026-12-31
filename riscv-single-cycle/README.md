# Single-cycle RV32I RISC-V CPU

A 32-bit RISC-V processor written from scratch in SystemVerilog. It passes the official `rv32ui` tests and runs on a Nexys A7-100T FPGA, where it prints through my own UART transmitter.

![Hello printed in PuTTY](docs/hello_putty.png)
![Nexys A7-100T running the CPU](docs/board.jpg)

| Result | Value |
|---|---|
| Official RISC-V tests (`rv32ui`) | 41 passed, 0 failed, 2 skipped |
| Clock on the board | 50 MHz (1.773 ns setup slack) |
| Fmax | 56 MHz |
| Size | 3,137 LUTs (4.95%), 54 flip-flops, 0 block RAMs |

## Overview

The goal of this project was to create a RISC-V single cycle CPU from scratch, designing and verifying every block, and running assembled programs. Vivado was used to measure Fmax and WNS. The CPU communicates through a memory mapped UART protocol, also designed and tested from scratch ([UART project](../uart)).

## Specification

- **ISA:** RV32I base integer instructions. `FENCE` and `SYSTEM` instructions (`ECALL`, `EBREAK`) execute as no-ops.
- **Memory:** 16 KB instruction memory and 16 KB data memory, separate (Harvard)
- **I/O:** UART transmit, 115200 baud, 8N1
- **Reset:** synchronous, PC starts at `0x0000_0000`

### Address map

| Address | Device | Store | Load |
|---|---|---|---|
| `0x0000_0000` to `0x0000_3FFF` | Data memory | writes memory | reads memory |
| `0x1000_0000` | UART | sends the low byte | returns 1 if busy, 0 if free |

## Architecture

```mermaid
flowchart LR
    PC[PC] --> IMEM[imem]
    IMEM --> CTRL[control]
    IMEM --> IMM[imm_gen]
    IMEM --> RF[regfile]
    RF --> ALU[alu]
    IMM --> ALU
    ALU --> BR[branch_unit]
    BR --> PC
    ALU --> DEC{address bit 28}
    DEC -->|0| DMEM[dmem]
    DEC -->|1| UART[uart_tx]
    DMEM --> LU[load_unit]
    UART -->|busy| LU
    LU --> WB[writeback mux]
    ALU --> WB
    WB --> RF
    UART --> TX([tx pin])
```

| File | Role |
|---|---|
| `top.sv` | Board level: 100 MHz to 50 MHz clock, reset synchronizer |
| `soc.sv` | Connects the CPU to the UART |
| `cpu.sv` | Datapath, PC logic and address decoder |
| `control.sv` | Main decoder and ALU decoder |
| `alu.sv` | Arithmetic, logic, shifts and flags |
| `imm_gen.sv` | Builds immediates for the I, S, B, U and J formats |
| `branch_unit.sv` | Decides whether a branch is taken from the ALU flags |
| `regfile.sv` | 32 registers, two combinational reads, one clocked write |
| `load_unit.sv`, `store_unit.sv` | Byte and halfword selection, sign extension and byte enables |
| `imem.sv`, `dmem.sv` | Instruction and data memory |

## Design decisions

### LUTRAM instead of BRAM

I used LUTRAM because a single-cycle CPU needs combinational reads, and BRAM reads are clocked. With a clocked instruction memory, `instr` lags `pc` by one instruction, so jumps compute the wrong target and the instruction after a jump still runs.

This cost area and speed: data memory takes 2,048 of the design's 3,137 LUTs (65%), and reading it takes 6.8 ns of the 19.4 ns critical path (35%), much of it wiring between LUTs spread across the chip. The pipelined version can use BRAM, because it has a stage that can wait for the clocked read.

### Other choices

- **ALU opcode is `{funct7[5], funct3}`.** For R-type instructions, the ALU decoder is then just wires.
- **`jal` and `jalr` have separate control signals.** This keeps the next-PC selection simple.
- **The carry flag is a borrow flag.** It is 1 when `a < b` unsigned, the opposite of the ARM convention, and `bltu`/`bgeu` read it directly.
- **Unknown opcodes can't change state.** Register write, memory write, branch and jump all default to 0.
- **The UART is polled.** A frame takes about 4,340 cycles, so software checks the busy flag before each byte.
- **Reset is synchronized.** The button and the clock's `locked` signal pass through two flip-flops before reaching the CPU.

## Verification

Tests are self-checking. Most use cocotb with Icarus Verilog, and the register file uses a SystemVerilog testbench with assertions in Vivado XSim.

| Block | What is checked |
|---|---|
| `regfile` | SystemVerilog testbench plus a bound SVA checker |
| `alu` | 1,000 random cases, plus every operation with edge values |
| `imm_gen` | All formats against encoders written from the spec, with random unused bits |
| `control` | 9 opcodes × 8 `funct3` × 2 `instr[30]` values, plus 800 random unknown opcodes |
| `branch_unit` | Exhaustive: 8 `funct3` × 16 flag combinations |
| `load_unit` | 13 legal `funct3`/offset combinations × 100 words |
| `store_unit` | 7 directed cases covering every legal size and offset |
| CPU | Small assembly programs, then the official `rv32ui` tests |
| CPU + UART | A Python receiver decodes the `tx` wire and checks that it spells "Hello" |

**Breaking it on purpose.** After tests passed, I planted known bugs to check that the tests could fail. For example, removing the busy-flag check from the Hello program sends only "H", because the UART ignores the other four letters while it is still sending the first.

## Results

Vivado 2025.2, `xc7a100tcsg324-1`, running the Hello program.

### Fmax

Measured with `soc` as the top module:

| Target period | WNS | Slowest path | Fmax | Timing met |
|---|---|---|---|---|
| 20 ns | +0.158 ns | 19.842 ns | 50.4 MHz | yes |
| **18 ns** | **+0.177 ns** | **17.823 ns** | **56.1 MHz** | **yes** |
| 16 ns | −1.540 ns | 17.540 ns | 57.0 MHz | no |

### Critical path

The slowest path is a load (`lw`), which uses every stage of the datapath. From the 20 ns run:

| Stage | Delay |
|---|---|
| PC and instruction memory | 1.9 ns |
| Register file read | 2.5 ns |
| Operand mux and ALU | 5.0 ns |
| **Data memory read** | **6.8 ns** |
| Load unit and writeback | 3.3 ns |
| **Total** | **19.4 ns** (stages are rounded) |

77% of this path is routing and 23% is logic.

### Utilization

From the 20 ns run:

| Resource | Used | Breakdown |
|---|---|---|
| LUTs as logic | 1,045 | CPU and UART |
| LUTs as memory | 2,092 | 2,048 data memory, 44 register file |
| Flip-flops | 54 | 32 PC, 22 UART |
| Block RAM | 0 | |

## Bugs worth remembering

**The bug 41 passing tests missed.** I added a `dmem_we` signal so that UART stores wouldn't also write to data memory, but left `dmem` connected to the old `memwrite`. Every character printed would have silently overwritten data at address 0. All 41 official tests still passed, because none of them stores to the UART's address. Verilator's lint caught it by warning that `dmem_we` was never used. The lesson: passing tests only cover what they exercise, and lint warnings are worth reading.

**A test that checked nothing.** The first memory test passed on a CPU with a planted bug, because its tables of expected values were empty. The shared test helper now refuses to run with nothing to check.

**Loads returned X while stores worked.** The data memory read indexed the address twice (`mem[addr[row]]`), so a single address bit was choosing the row.

**Simulation accepted what synthesis rejected.** `input logic` under `` `default_nettype none `` passed in Icarus and Verilator but failed Vivado synthesis. The fix was `input wire logic`.

## Limitations

- No misaligned loads or stores, CSRs, exceptions, interrupts or self-modifying code. The `ma_data` and `fence_i` tests are skipped for this reason.
- The UART only transmits.
- The address decoder checks a single bit, so any address with bit 28 set reaches the UART.
- No directed test checks that a UART store leaves data memory unchanged. This was checked by lint and code review only.
- Fmax was measured with a 16-instruction program. Vivado builds instruction memory from the program's contents, so a larger program would use more LUTs and could be slower.

## How to run

Requires Icarus Verilog, cocotb, Verilator and `riscv64-unknown-elf-gcc`. Run everything from `tb/`.

```bash
# One block
make BLOCK=alu

# An assembly program on the CPU
./run.sh mem

# Hello through the UART
./run.sh hello soc

# Official tests (clone riscv-tests into tb/riscv-tests first)
./run_riscv_tests.sh

# Lint the whole design (top.sv needs a Vivado IP, so it is left out)
verilator --lint-only -Wall --top-module soc $(ls ../rtl/*.sv | grep -v top.sv) \
    ../../uart/rtl/uart_tx.sv ../../uart/rtl/baud_gen.sv
```

### On the FPGA

1. Run `./run.sh hello soc` so that `program.hex` holds the Hello program.
2. Create a Vivado project for `xc7a100tcsg324-1`. Add `rtl/*.sv`, the two UART files above and `constraints/board.xdc`.
3. Add `tb/program.hex` and `tb/data.hex` as design sources with the type **Memory Initialization Files**.
4. Generate a Clocking Wizard with a 100 MHz input, a 50 MHz output, `locked` on and `reset` off. Its name must match the instance in `top.sv`.
5. Set `top` as the top module, generate the bitstream and program the board.
6. Open a serial terminal at 115200 baud and press **CPU RESET**. Each press prints "Hello".

## Next steps

- A 5-stage pipelined version using BRAM, compared against this design's 56 MHz
- Multiply and divide (M extension)
- A memory-mapped FIR accelerator, benchmarked against software