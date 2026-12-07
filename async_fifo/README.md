# Asynchronous FIFO (CDC)

A dual-clock FIFO with independent, unrelated write and read clocks. Cummings-style design: binary + Gray pointer registers on each side, 2-FF synchronizers for the Gray pointers only, and `full`/`empty` registered from the next pointer values. Written in SystemVerilog, verified with cocotb on Icarus Verilog.

## Status

- [x] RTL: Verilator `-Wall` lint clean
- [x] cocotb tests: 3 tests x 5 clock relationships (15 runs), all passing at DEPTH 4 and DEPTH 8
- [x] Random scoreboard test with overflow / underflow / data checks and coverage counters
- [x] Mutation checks: each test shown to fail on a deliberately broken RTL (see Bug story)
- [x] SVA assertions (planned in Vivado XSim)
- [x] Yosys synthesis numbers

## Interface

| Port | Dir | Width | Clock domain | Description |
| --- | --- | --- | --- | --- |
| `wclk` | in | 1 | - | write clock |
| `rclk` | in | 1 | - | read clock, unrelated to `wclk` |
| `resetn` | in | 1 | async | active-low reset; asserts immediately, released per domain through an internal reset synchronizer |
| `wr_en` | in | 1 | wclk | write request |
| `data_in` | in | WIDTH | wclk | write data, captured on the `wclk` edge where the push is accepted |
| `full` | out | 1 | wclk | registered; 1 = pushes are ignored |
| `rd_en` | in | 1 | rclk | read request |
| `data_out` | out | WIDTH | rclk | registered read data, valid one `rclk` edge after an accepted pop; holds its value otherwise |
| `empty` | out | 1 | rclk | registered; 1 = pops are ignored |

| Parameter | Default | Constraint |
| --- | --- | --- |
| `DEPTH` | 4 | power of 2 and >= 4 (checked with `$fatal`) |
| `WIDTH` | 8 | any |

Interface rules:

- A push is accepted when `wr_en && !full`; a push while full is ignored (no overwrite).
- A pop is accepted when `rd_en && !empty`; a pop while empty is ignored.
- Read latency is one `rclk` cycle. `data_out` only changes on an accepted pop, and is not reset (it is X until the first pop).
- `full` and `empty` are pessimistic: `empty` drops about 3 `rclk` edges after a write, and `full` drops about 3 `wclk` edges after a read.

## Design

### Pointers

Each side keeps two pointer registers, both `AW+1` bits wide (`AW = log2(DEPTH)`; the extra MSB counts laps, which is what tells full apart from empty):

- a **binary** pointer: its low `AW` bits address the memory, and it is easy to increment
- a **Gray** pointer: the only signal that crosses to the other domain

Both are loaded on every edge from the same next value: `wr_ptr_next = wr_ptr + push`, `wr_gray_next = wr_ptr_next ^ (wr_ptr_next >> 1)`. The read side mirrors this with `pop`. Because both registers come from one next-value signal, they can never disagree, and no Gray-to-binary conversion is needed anywhere.

### Synchronizers

- Only the two Gray pointers cross, one in each direction. Data crosses through the dual-port memory, never through a synchronizer.
- Each crossing starts at a flip-flop in the source domain (`wr_gray`, `rd_gray`) with no logic in between, so no combinational glitch can be captured.
- Each goes through two flip-flops clocked by the destination clock (`*_sync2`, `*_sync3`); only `*_sync3` is used, because `*_sync2` can go metastable.
- Gray code changes one bit per increment, so a synchronizer that catches a change mid-way settles to either the old or the new pointer, never to an invalid value.

### Full and empty

- **Empty** (read side): `rd_gray_next == wr_sync3`. Equal values have equal Gray codes, so this is a plain equality compare.
- **Full** (write side): the writer is exactly one lap ahead. In Gray this means the **top two bits are inverted and all lower bits are equal**:
  `wr_gray_next[AW:AW-1] == ~rd_sync3[AW:AW-1] && wr_gray_next[AW-2:0] == rd_sync3[AW-2:0]`.
  Example with DEPTH 4: wptr 4 = `110`, rptr 0 = `000`. The binary rule ("same address bits, different MSB") does not carry over to Gray. Checking the top two bits with `!=` is also wrong: wptr 3 = `010` vs rptr 0 = `000` would report full with only 3 entries.
- The `[AW-2:0]` slice needs `AW >= 2`, which is why DEPTH must be at least 4.

**Why the flags are registered from the next pointer:** a flag registered from the *current* pointer is one edge late. With DEPTH 4 and the reader idle, the 4th push would still see "not full" after its edge, so a 5th push would be accepted (overflow). Computing the flag from the pointer's next value gives the same timing as a combinational flag, but `full` and `empty` come straight from flip-flops.

### Pessimism

A synchronized pointer is always an older copy of the real one, and pointers only count up, so the synchronized copy is always **at or behind** the real position. As a result:

- the writer can only think the FIFO is fuller than it is (`full` early or late to drop, never late to rise), so it cannot overflow
- the reader can only think it is emptier than it is, so it cannot underflow

This holds because of three rules: Gray-coded pointers, the crossing starting at a flip-flop, and both sides resetting together.

### Reset

- One active-low input `resetn`, asynchronous assert, synchronous deassert.
- A 2-FF reset synchronizer per domain (D = 1, `resetn` on the async clear) produces `wrst_n_sync` and `rrst_n_sync`. Every other flop uses the synchronized reset of its own clock.
- Reset values: pointers and synchronizer flops 0, `empty` = 1, `full` = 0. The memory is not reset.
- One reset source means both sides always reset together, so their pointers are always consistent.
- **Uneven release is safe.** The two domains can leave reset a few cycles apart. If the writer leaves first and pushes, the data is stored in `mem[0]` and `wr_ptr` advances. The reader is still held in reset, with `wr_sync*` at 0, so it sees an empty FIFO. The writer sees the read pointer held at 0, so it cannot lap and overwrite slot 0. When the reader leaves reset, the write pointer crosses and `empty` drops a few edges later. Nothing is lost; flags are only delayed.
- Note: `push` is not gated by reset, so the memory can be written while `wr_ptr` is still held in reset. This is harmless: the slot is written again by the first real push.

## Cycle tables (DEPTH = 4)

### Empty drops after one write (reader idle)

| Edge | `wr_gray` | `wr_sync2` | `wr_sync3` | `empty` |
| --- | --- | --- | --- | --- |
| `wclk`, push = 1 | 001 | 000 | 000 | 1 |
| 1st `rclk` | 001 | 001 | 000 | 1 |
| 2nd `rclk` | 001 | 001 | 001 | 1 |
| 3rd `rclk` | 001 | 001 | 001 | **0** |

### Full drops after one read (FIFO full: wptr 4 = `110`, rptr 0 = `000`)

| Edge | `rd_gray` | `rd_sync2` | `rd_sync3` | `full` |
| --- | --- | --- | --- | --- |
| `rclk`, pop = 1 | 001 | 000 | 000 | 1 |
| 1st `wclk` | 001 | 001 | 000 | 1 |
| 2nd `wclk` | 001 | 001 | 001 | 1 |
| 3rd `wclk` | 001 | 001 | 001 | **0** |

Each flag drops on about the 3rd edge of its own clock after the other side's activity, or the 4th if the first synchronizer flop misses an edge. Flags caused by a side's **own** action are exact: `full` rises on the edge of the push that fills the FIFO, and `empty` rises on the edge of the pop that empties it.

## Verification

### Clock relationships

Every test runs once per setup (`@cocotb.parametrize`).

| Setup | wclk (ns) | rclk (ns) | rclk offset (ns) | Why |
| --- | --- | --- | --- | --- |
| 0 | 10 | 17 | 0 | very different, writer faster: hits full often |
| 1 | 20 | 10 | 0 | very different, reader faster: hits empty often |
| 2 | 10 | 10.1 | 0 | nearly equal: edges drift slowly past each other |
| 3 | 10 | 10 | 3 | equal frequency, phase offset |
| 4 | 10 | 10 | 0 | equal frequency, edges coincide |

### Tests

| Test | What it checks | Exact or tolerant |
| --- | --- | --- |
| `test_async_fifo` | flags after reset (`empty` = 1, `full` = 0); one push, wait for `empty` to drop, one pop returns the same value | `empty` drop: tolerant (timeout) |
| `test_fill_drain` | `full` rises exactly on the DEPTH-th push; a push while full is ignored (value 67 never comes out); drain returns 0..DEPTH-1 in order; `empty` = 1 right after the last pop | `full` rise and final `empty` rise: exact (own side). `empty` drop before each pop: tolerant |
| `scoreboard_fifo` | random traffic, see below | data: exact. Flags: read from the DUT |

**Testbench helpers:** `push` and `pop` align to a falling edge of their own clock before driving inputs, so there is exactly one rising edge per request. Write-side inputs are only driven on `wclk`, read-side inputs only on `rclk`. `wait_not_empty(N)` waits up to N `rclk` edges for `empty` to drop and fails otherwise, so the tests do not depend on the exact synchronizer delay.

**Random scoreboard test:**

- A writer coroutine on `wclk` and a reader coroutine on `rclk` run at the same time, sharing a Python `deque` as the reference model.
- Phases (500 ns each, repeated 5 times, about 7.5 µs per setup):

  | Phase | P(`wr_en`) | P(`rd_en`) |
  | --- | --- | --- |
  | fill | 0.8 | 0.2 |
  | drain | 0.2 | 0.8 |
  | balanced | 0.5 | 0.5 |

- **Acceptance comes from the DUT's flags.** At a falling edge, the `full` (or `empty`) value read is the one the DUT uses at the next rising edge, so the test knows whether a request will be accepted. The model does not try to predict the flags, which lets it allow for pessimism.
- Checks: every accepted pop returns the front of the model; **no overflow** (a push accepted with DEPTH entries in the model); **no underflow** (a pop accepted with an empty model).
- At the end: stop both coroutines, drain the rest and check it, then check `empty` = 1 and that the model is empty.

### Assertions (SVA)

<!-- TODO: planned in Vivado XSim. Gray pointers change at most one bit per edge (each domain); Gray register always equals bin2gray of the binary pointer; pointer stays or increments by exactly 1; full => write pointer stable next edge; empty => read pointer stable next edge. Plus cover properties. -->

### How to run

```
cd tb
make clean && make            # DEPTH=4
make clean && make DEPTH=8
```

Always run `make clean` when changing `DEPTH`. Changing only a parameter does not always trigger a recompile, so a stale build from another DEPTH can run against tests that expect a different depth (see Bug story). To reproduce a random failure, rerun with the seed printed at the top of the log: `make COCOTB_RANDOM_SEED=<seed>`.

## Results

### Coverage (random test, DEPTH 4, seed 1796097744)

| Setup | full seen | empty seen | push blocked | pop blocked | max occupancy |
| --- | --- | --- | --- | --- | --- |
| 10 / 17 | 334 | 107 | 210 | 75 | 4 |
| 20 / 10 | 93 | 392 | 60 | 256 | 4 |
| 10 / 10.1 | 305 | 251 | 213 | 171 | 4 |
| 10 / 10, +3 ns | 274 | 258 | 182 | 187 | 4 |
| 10 / 10, aligned | 279 | 294 | 187 | 187 | 4 |

Each counter is asserted > 0 and max occupancy == DEPTH, so a run that never reached full or empty fails instead of passing silently. As expected, the fast writer (10/17) saw `full` most often and the fast reader (20/10) saw `empty` most often.

### Synthesis (Yosys)

<!-- TODO: predict flip-flop counts by hand first, then run Yosys. -->

| DEPTH | Flip-flops (predicted) | Flip-flops (actual) | Other cells |
| --- | --- | --- | --- |
| 4 | | | |
| 8 | | | |
| 16 | | | |

## Trade-offs

- **Registered flags vs combinational flags.** Same timing (computed from the next pointer), but `full`/`empty` come straight from flip-flops, so they are glitch-free outputs. Cost: two extra incrementer-to-Gray-to-compare paths into the flag flops.
- **One reset with internal synchronizers vs two resets (Cummings).** One `resetn` makes the FIFO self-contained and guarantees both sides reset together, with no interface rule for the user to follow. Cummings uses `wrst_n` / `rrst_n` with synchronizers outside the FIFO, which fits better in an SoC that already has per-domain reset synchronizers, but then both resets must be asserted together.
- **Pessimistic flags.** Safe by construction, but the writer sees free space and the reader sees new data a few cycles late, which costs throughput near full and empty.
- **DEPTH >= 4.** Keeps the Gray `full` rule a simple bit-slice expression; DEPTH 2 is not supported.
- **Memory not reset.** Saves area; `data_out` is X until the first pop.

## Bug story

### Mutation checks (RTL broken on purpose, one at a time)

| # | Mutation | How it showed up | Caught by |
| --- | --- | --- | --- |
| 1 | `!full` removed from `push` | `full = 0, expected 1` after the push of 67 (the push while full went through and moved the pointer) | `test_fill_drain`; random test overflow assert |
| 2 | `~` removed from the full rule | `full = 1` right after reset (the rule became "pointers equal", which is true when empty) | `test_async_fifo`, `test_fill_drain` |
| 3 | `wr_gray` loaded with the **binary** next pointer | `empty = 0, expected 1` after the last pop: the reader compares its Gray pointer (4 = `110`) with a binary value (4 = `100`), so they never match. `test_async_fifo` passed, because 1 is `001` in both codes | `test_fill_drain` (final `empty` check) |
| 4 | `!empty` removed from `pop` | underflow | random test underflow assert |
| 5 | `wr_sync2` used instead of `wr_sync3` in `empty` | **all tests pass**. Only visible effect: `test_async_fifo` finished one `rclk` period (17 ns) earlier, because `empty` dropped one edge sooner | not catchable in simulation |
| 6 | <!-- TODO: write address `wr_ptr[AW-1:0] ^ 1` --> | | random test data check (expected) |

Mutation 5 shows a limit of simulation: there is no metastability in RTL simulation, so one synchronizer flop behaves exactly like two. A missing synchronizer stage needs a structural check (CDC lint, or review against the design rules), not a functional test.

Mutation 3 is caught here only by accident, through a format mismatch in the `empty` compare. The real danger of a binary pointer crossing (several bits changing at once) cannot be shown in simulation either. The planned SVA check "the Gray pointer changes at most one bit per edge" catches it directly.

### Bugs found while writing the RTL

- `full`/`empty` compared the raw write and read pointers directly: two clock domains in one expression, with no synchronizer
- logic used the first synchronizer flop's output (`wr_sync2`), the one that can go metastable
- bin2gray was combinational into the synchronizer; fixed with a Gray register so the crossing starts at a flop
- synchronizer flops declared 1 bit wide, dropping all but the low pointer bit
- memory addressed with the other domain's synced Gray pointer instead of the side's own binary pointer
- flag compares mixed binary and Gray values
- `full` used `!=` on the top two bits (true if only one differs), so 3 entries looked full
- an extra `wr_data` register delayed write data by one cycle; an extra `data_out` register gave two cycles of read latency
- `if (push)` without `begin`/`end`, so the pointer moved every cycle
- the same flop assigned in two `always_ff` blocks, including Gray registers reset in the wrong domain
- `wr_ptr_next = wr_ptr_next + push`: a combinational loop
- synchronizer flops not reset, so `empty` started as X
- reset polarity inverted (`if (wrst_n_sync)`), and the memory placed inside an async-reset block

### Testbench false failure: stale build
# Asynchronous FIFO (CDC)

A dual-clock FIFO with independent, unrelated write and read clocks. Cummings-style design: binary + Gray pointer registers on each side, 2-FF synchronizers for the Gray pointers only, and `full`/`empty` registered from the next pointer values. Written in SystemVerilog, verified with cocotb on Icarus Verilog, plus an SVA checker (bound to the DUT) and a directed SystemVerilog testbench in Vivado XSim.

## Status

- [x] RTL: Verilator `-Wall` lint clean
- [x] cocotb tests: 3 tests x 5 clock relationships (15 runs), all passing at DEPTH 4 and DEPTH 8
- [x] Random scoreboard test with overflow / underflow / data checks and coverage counters
- [x] Mutation checks: each test shown to fail on a deliberately broken RTL (see Bug story)
- [x] SVA checker: 10 assertions, 2 assumptions, 3 covers, bound with `bind`; clean in Vivado XSim 2025.2
- [x] SVA mutation checks: each pointer assertion shown to fire on a deliberately broken RTL
- [ ] Yosys synthesis numbers
- [ ] Data-path mutation check for the random test

## Interface

| Port | Dir | Width | Clock domain | Description |
| --- | --- | --- | --- | --- |
| `wclk` | in | 1 | - | write clock |
| `rclk` | in | 1 | - | read clock, unrelated to `wclk` |
| `resetn` | in | 1 | async | active-low reset; asserts immediately, released per domain through an internal reset synchronizer |
| `wr_en` | in | 1 | wclk | write request |
| `data_in` | in | WIDTH | wclk | write data, captured on the `wclk` edge where the push is accepted |
| `full` | out | 1 | wclk | registered; 1 = pushes are ignored |
| `rd_en` | in | 1 | rclk | read request |
| `data_out` | out | WIDTH | rclk | registered read data, valid one `rclk` edge after an accepted pop; holds its value otherwise |
| `empty` | out | 1 | rclk | registered; 1 = pops are ignored |

| Parameter | Default | Constraint |
| --- | --- | --- |
| `DEPTH` | 4 | power of 2 and >= 4 (checked with `$fatal`) |
| `WIDTH` | 8 | any |

Interface rules:

- A push is accepted when `wr_en && !full`; a push while full is ignored (no overwrite).
- A pop is accepted when `rd_en && !empty`; a pop while empty is ignored.
- Read latency is one `rclk` cycle. `data_out` only changes on an accepted pop, and is not reset (it is X until the first pop).
- `full` and `empty` are pessimistic: `empty` drops about 3 `rclk` edges after a write, and `full` drops about 3 `wclk` edges after a read.

## Design

### Block diagram

<!-- TODO: diagram with every flop and its clock, marking the two domain crossings. -->

```
 write domain (wclk)                                   read domain (rclk)

 wr_ptr (bin) ─► mem write address          mem read address ◄─ rd_ptr (bin)
 wr_gray ─────────────────────► wr_sync2 ─► wr_sync3 ─► empty logic
 full logic ◄─ rd_sync3 ◄─ rd_sync2 ◄──────────────────────── rd_gray
```

### Pointers

Each side keeps two pointer registers, both `AW+1` bits wide (`AW = log2(DEPTH)`; the extra MSB counts laps, which is what tells full apart from empty):

- a **binary** pointer: its low `AW` bits address the memory, and it is easy to increment
- a **Gray** pointer: the only signal that crosses to the other domain

Both are loaded on every edge from the same next value: `wr_ptr_next = wr_ptr + push`, `wr_gray_next = wr_ptr_next ^ (wr_ptr_next >> 1)`. The read side mirrors this with `pop`. Because both registers come from one next-value signal, they can never disagree, and no Gray-to-binary conversion is needed anywhere.

### Synchronizers

- Only the two Gray pointers cross, one in each direction. Data crosses through the dual-port memory, never through a synchronizer.
- Each crossing starts at a flip-flop in the source domain (`wr_gray`, `rd_gray`) with no logic in between, so no combinational glitch can be captured.
- Each goes through two flip-flops clocked by the destination clock (`*_sync2`, `*_sync3`); only `*_sync3` is used, because `*_sync2` can go metastable.
- Gray code changes one bit per increment, so a synchronizer that catches a change mid-way settles to either the old or the new pointer, never to an invalid value.

### Full and empty

- **Empty** (read side): `rd_gray_next == wr_sync3`. Equal values have equal Gray codes, so this is a plain equality compare.
- **Full** (write side): the writer is exactly one lap ahead. In Gray this means the **top two bits are inverted and all lower bits are equal**:
  `wr_gray_next[AW:AW-1] == ~rd_sync3[AW:AW-1] && wr_gray_next[AW-2:0] == rd_sync3[AW-2:0]`.
  Example with DEPTH 4: wptr 4 = `110`, rptr 0 = `000`. The binary rule ("same address bits, different MSB") does not carry over to Gray. Checking the top two bits with `!=` is also wrong: wptr 3 = `010` vs rptr 0 = `000` would report full with only 3 entries.
- The `[AW-2:0]` slice needs `AW >= 2`, which is why DEPTH must be at least 4.

**Why the flags are registered from the next pointer:** a flag registered from the *current* pointer is one edge late. With DEPTH 4 and the reader idle, the 4th push would still see "not full" after its edge, so a 5th push would be accepted (overflow). Computing the flag from the pointer's next value gives the same timing as a combinational flag, but `full` and `empty` come straight from flip-flops.

### Pessimism

A synchronized pointer is always an older copy of the real one, and pointers only count up, so the synchronized copy is always **at or behind** the real position. As a result:

- the writer can only think the FIFO is fuller than it is (`full` early or late to drop, never late to rise), so it cannot overflow
- the reader can only think it is emptier than it is, so it cannot underflow

This holds because of three rules: Gray-coded pointers, the crossing starting at a flip-flop, and both sides resetting together.

### Reset

- One active-low input `resetn`, asynchronous assert, synchronous deassert.
- A 2-FF reset synchronizer per domain (D = 1, `resetn` on the async clear) produces `wrst_n_sync` and `rrst_n_sync`. Every other flop uses the synchronized reset of its own clock.
- Reset values: pointers and synchronizer flops 0, `empty` = 1, `full` = 0. The memory is not reset.
- One reset source means both sides always reset together, so their pointers are always consistent.
- **Uneven release is safe.** The two domains can leave reset a few cycles apart. If the writer leaves first and pushes, the data is stored in `mem[0]` and `wr_ptr` advances. The reader is still held in reset, with `wr_sync*` at 0, so it sees an empty FIFO. The writer sees the read pointer held at 0, so it cannot lap and overwrite slot 0. When the reader leaves reset, the write pointer crosses and `empty` drops a few edges later. Nothing is lost; flags are only delayed.
- Note: `push` is not gated by reset, so the memory can be written while `wr_ptr` is still held in reset. This is harmless: the slot is written again by the first real push.

## Cycle tables (DEPTH = 4)

### Empty drops after one write (reader idle)

| Edge | `wr_gray` | `wr_sync2` | `wr_sync3` | `empty` |
| --- | --- | --- | --- | --- |
| `wclk`, push = 1 | 001 | 000 | 000 | 1 |
| 1st `rclk` | 001 | 001 | 000 | 1 |
| 2nd `rclk` | 001 | 001 | 001 | 1 |
| 3rd `rclk` | 001 | 001 | 001 | **0** |

### Full drops after one read (FIFO full: wptr 4 = `110`, rptr 0 = `000`)

| Edge | `rd_gray` | `rd_sync2` | `rd_sync3` | `full` |
| --- | --- | --- | --- | --- |
| `rclk`, pop = 1 | 001 | 000 | 000 | 1 |
| 1st `wclk` | 001 | 001 | 000 | 1 |
| 2nd `wclk` | 001 | 001 | 001 | 1 |
| 3rd `wclk` | 001 | 001 | 001 | **0** |

Each flag drops on about the 3rd edge of its own clock after the other side's activity, or the 4th if the first synchronizer flop misses an edge. Flags caused by a side's **own** action are exact: `full` rises on the edge of the push that fills the FIFO, and `empty` rises on the edge of the pop that empties it.

## Verification

### Clock relationships

Every test runs once per setup (`@cocotb.parametrize`).

| Setup | wclk (ns) | rclk (ns) | rclk offset (ns) | Why |
| --- | --- | --- | --- | --- |
| 0 | 10 | 17 | 0 | very different, writer faster: hits full often |
| 1 | 20 | 10 | 0 | very different, reader faster: hits empty often |
| 2 | 10 | 10.1 | 0 | nearly equal: edges drift slowly past each other |
| 3 | 10 | 10 | 3 | equal frequency, phase offset |
| 4 | 10 | 10 | 0 | equal frequency, edges coincide |

### Tests

| Test | What it checks | Exact or tolerant |
| --- | --- | --- |
| `test_async_fifo` | flags after reset (`empty` = 1, `full` = 0); one push, wait for `empty` to drop, one pop returns the same value | `empty` drop: tolerant (timeout) |
| `test_fill_drain` | `full` rises exactly on the DEPTH-th push; a push while full is ignored (value 67 never comes out); drain returns 0..DEPTH-1 in order; `empty` = 1 right after the last pop | `full` rise and final `empty` rise: exact (own side). `empty` drop before each pop: tolerant |
| `scoreboard_fifo` | random traffic, see below | data: exact. Flags: read from the DUT |

**Testbench helpers:** `push` and `pop` align to a falling edge of their own clock before driving inputs, so there is exactly one rising edge per request. Write-side inputs are only driven on `wclk`, read-side inputs only on `rclk`. `wait_not_empty(N)` waits up to N `rclk` edges for `empty` to drop and fails otherwise, so the tests do not depend on the exact synchronizer delay.

**Random scoreboard test:**

- A writer coroutine on `wclk` and a reader coroutine on `rclk` run at the same time, sharing a Python `deque` as the reference model.
- Phases (500 ns each, repeated 5 times, about 7.5 µs per setup):

  | Phase | P(`wr_en`) | P(`rd_en`) |
  | --- | --- | --- |
  | fill | 0.8 | 0.2 |
  | drain | 0.2 | 0.8 |
  | balanced | 0.5 | 0.5 |

- **Acceptance comes from the DUT's flags.** At a falling edge, the `full` (or `empty`) value read is the one the DUT uses at the next rising edge, so the test knows whether a request will be accepted. The model does not try to predict the flags, which lets it allow for pessimism.
- Checks: every accepted pop returns the front of the model; **no overflow** (a push accepted with DEPTH entries in the model); **no underflow** (a pop accepted with an empty model).
- At the end: stop both coroutines, drain the rest and check it, then check `empty` = 1 and that the model is empty.

### Assertions (SVA)

`tb/async_fifo_sva.sv` is a separate checker module. A `bind` statement attaches it inside every `async_fifo` instance, so the RTL is unchanged and the checker can see internal signals (pointers, Gray registers, synchronized resets). It is verification-only and never goes to synthesis.

```systemverilog
bind async_fifo async_fifo_sva #(.AW(AW)) u_sva (.*);
```

Rules followed in the checker:

- **Each property is clocked in one domain only**, with that domain's synchronized reset in `disable iff` (`wrst_n_sync` / `rrst_n_sync`), so nothing is checked while a side is in reset.
- **Pointer rules are written against the spec, not the RTL.** An accepted write is `wr_en && !full`, not the RTL's `push`. A property built from `push` checks the design against itself and cannot catch a bug in `push` (see Bug story).
- **Invariants have no implication.** "Gray matches binary" must hold on every edge, so it is a bare expression, not `X |-> ...`.

| Name | Domain | Property | What it guards |
| --- | --- | --- | --- |
| `a_wr_inc` | wclk | `(wr_en && !full) \|=> wr_ptr == $past(wr_ptr) + 1'b1` | an accepted write advances the pointer by exactly 1 (`1'b1` so the sum wraps at AW+1 bits) |
| `a_wr_hold` | wclk | `!(wr_en && !full) \|=> $stable(wr_ptr)` | no accepted write, no movement; this is the overflow protection |
| `a_wr_gray_1bit` | wclk | `$onehot0(wr_gray ^ $past(wr_gray))` | the crossing Gray pointer changes at most one bit per edge |
| `a_wr_gray` | wclk | `wr_gray == (wr_ptr ^ (wr_ptr >> 1))` | the Gray register always equals bin2gray of the binary pointer |
| `a_rd_inc` | rclk | `(rd_en && !empty) \|=> rd_ptr == $past(rd_ptr) + 1'b1` | an accepted read advances the pointer by exactly 1 |
| `a_rd_hold` | rclk | `!(rd_en && !empty) \|=> $stable(rd_ptr)` | no accepted read, no movement; this is the underflow protection |
| `a_rd_gray_1bit` | rclk | `$onehot0(rd_gray ^ $past(rd_gray))` | read Gray pointer changes at most one bit per edge |
| `a_rd_gray` | rclk | `rd_gray == (rd_ptr ^ (rd_ptr >> 1))` | read Gray register matches the binary pointer |
| `m_wr_en_known` | wclk | `!$isunknown(wr_en)` (assume) | input rule: the testbench never drives X/Z |
| `m_rd_en_known` | rclk | `!$isunknown(rd_en)` (assume) | same for `rd_en` |

**Covers** (did the test reach the interesting states?):

| Name | Domain | Event |
| --- | --- | --- |
| `c_wr_when_full` | wclk | `wr_en && full`: a write was attempted into a full FIFO |
| `c_rd_when_empty` | rclk | `rd_en && empty`: a read was attempted from an empty FIFO |
| `c_drained` | rclk | `$rose(empty)`: the FIFO held data and drained back to empty |

Without these, `a_wr_hold` and `a_rd_hold` could pass vacuously: if the test never writes while full, the overflow check never has anything to check.

#### XSim notes

- `cover property` is parsed but ignored by XSim 2025.2 ("not supported yet for simulation"). Each cover therefore also has a hand-written counter in an `always` block on its own clock, and a `final` block prints the totals. A count of 0 means the test never reached that state.
- `$past` inside an assertion's `else $error(...)` message is rejected ("unable to infer clocking event"). Giving it an explicit clock (`$past(x, 1, 1'b1, @(posedge clk))`) is worse: XSim then treats it as a delay control in the action block and silently ignores **every** assertion in the file. The messages print current values only; the waveform shows the previous ones.
- Icarus Verilog does not support concurrent assertions, which is why the SVA runs in XSim and not in the cocotb flow.

### Directed SV testbench (XSim)

`tb/test_async_fifo.sv` (module `tb_async_fifo`) drives the DUT with `wclk` at 10 ns and `rclk` at 14 ns:

1. Reset, then wait for both reset synchronizers to release.
2. Write 0..DEPTH-1, then check `full` = 1.
3. One more write (`0xFF`) while full: hits `c_wr_when_full`; `0xFF` must never come out.
4. Read DEPTH entries and check each equals 0..DEPTH-1 (`!==`, so X counts as a mismatch). Hits `c_drained`.
5. One more read while empty: hits `c_rd_when_empty`.

Timing rule used throughout: **change inputs just after a `posedge`, check outputs on a `negedge`.** On the posedge itself the DUT's nonblocking updates have not landed yet, so a check there reads the old value.

### How to run

```
cd tb
make clean && make            # DEPTH=4
make clean && make DEPTH=8
```

**SVA + directed testbench (Vivado XSim):**

1. Create a Vivado RTL project (part `xc7a100tcsg324-1`).
2. Add `rtl/async_fifo.sv` as a design source; add `tb/async_fifo_sva.sv` and `tb/test_async_fifo.sv` as simulation sources. The files can be added straight from WSL (`\\wsl.localhost\Ubuntu\home\<user>\hdl-learning\async_fifo\...`), but Vivado's built-in editor cannot open them from there, so edit them in WSL.
3. Set `tb_async_fifo` as the simulation top, then **Run Behavioral Simulation**.
4. Expected Tcl console output: `0 1 2 3`, `TB done`, three `COVER ... : 1 hits` lines, and no `Error:` lines. The three "System Verilog Cover is not supported" warnings are expected.

Always run `make clean` when changing `DEPTH`. Changing only a parameter does not always trigger a recompile, so a stale build from another DEPTH can run against tests that expect a different depth (see Bug story). To reproduce a random failure, rerun with the seed printed at the top of the log: `make COCOTB_RANDOM_SEED=<seed>`.

## Results

### Coverage (random test, DEPTH 4, seed 1796097744)

| Setup | full seen | empty seen | push blocked | pop blocked | max occupancy |
| --- | --- | --- | --- | --- | --- |
| 10 / 17 | 334 | 107 | 210 | 75 | 4 |
| 20 / 10 | 93 | 392 | 60 | 256 | 4 |
| 10 / 10.1 | 305 | 251 | 213 | 171 | 4 |
| 10 / 10, +3 ns | 274 | 258 | 182 | 187 | 4 |
| 10 / 10, aligned | 279 | 294 | 187 | 187 | 4 |

Each counter is asserted > 0 and max occupancy == DEPTH, so a run that never reached full or empty fails instead of passing silently. As expected, the fast writer (10/17) saw `full` most often and the fast reader (20/10) saw `empty` most often.

### SVA run (XSim, DEPTH 4)

```
0
1
2
3
TB done
COVER c_wr_when_full:  1 hits
COVER c_drained:       1 hits
COVER c_rd_when_empty: 1 hits
```

No assertion failures; all 10 assertions/assumptions active (only the three `cover property` statements are ignored by XSim).

### Synthesis (Yosys)

| DEPTH | Flip-flops (predicted) | Flip-flops (actual) |
| --- | --- | --- |
| 4 | 70 | 68 |
| 8 | 110 | 108 |
| 16 | 182 | 180 |

Since the MSB of a gray code is the same as the MSB of its binary equivalent, each sides ptr[AW] and gray[AW] flops are duplicates, so yosys merged them. 
## Trade-offs

- **Registered flags vs combinational flags.** Same timing (computed from the next pointer), but `full`/`empty` come straight from flip-flops, so they are glitch-free outputs. Cost: two extra incrementer-to-Gray-to-compare paths into the flag flops.
- **One reset with internal synchronizers vs two resets (Cummings).** One `resetn` makes the FIFO self-contained and guarantees both sides reset together, with no interface rule for the user to follow. Cummings uses `wrst_n` / `rrst_n` with synchronizers outside the FIFO, which fits better in an SoC that already has per-domain reset synchronizers, but then both resets must be asserted together.
- **Pessimistic flags.** Safe by construction, but the writer sees free space and the reader sees new data a few cycles late, which costs throughput near full and empty.
- **DEPTH >= 4.** Keeps the Gray `full` rule a simple bit-slice expression; DEPTH 2 is not supported.
- **Memory not reset.** Saves area; `data_out` is X until the first pop.

## Bug story

### Mutation checks (RTL broken on purpose, one at a time)

| # | Mutation | How it showed up | Caught by (cocotb) | Caught by (SVA, XSim) |
| --- | --- | --- | --- | --- |
| 1 | `!full` removed from `push` | `full = 0, expected 1` after the push of 67 (the push while full went through and moved the pointer) | `test_fill_drain`; random test overflow assert | `a_wr_hold`, but only after it was rewritten against the spec (see below) |
| 2 | `~` removed from the full rule | `full = 1` right after reset (the rule became "pointers equal", which is true when empty) | `test_async_fifo`, `test_fill_drain` | not run |
| 3 | `wr_gray` loaded with the **binary** next pointer | `empty = 0, expected 1` after the last pop: the reader compares its Gray pointer (4 = `110`) with a binary value (4 = `100`), so they never match. `test_async_fifo` passed, because 1 is `001` in both codes | `test_fill_drain` (final `empty` check) | `a_wr_gray_1bit` at the first multi-bit step (`001 → 010`), `a_wr_gray` on every edge from wptr 2 on; `c_drained` = 0 |
| 4 | `!empty` removed from `pop` | underflow | random test underflow assert | `a_rd_hold` (started 343 ns, failed 357 ns), once the testbench attempted a read while empty |
| 5 | `wr_sync2` used instead of `wr_sync3` in `empty` | **all tests pass**. Only visible effect: `test_async_fifo` finished one `rclk` period (17 ns) earlier, because `empty` dropped one edge sooner | not catchable in simulation | not catchable in simulation |

Mutation 5 shows a limit of simulation: there is no metastability in RTL simulation, so one synchronizer flop behaves exactly like two. A missing synchronizer stage needs a structural check (CDC lint, or review against the design rules), not a functional test.

Mutation 3 is caught by the cocotb tests only by accident, through a format mismatch in the `empty` compare. The real danger of a binary pointer crossing (several bits changing at once) cannot be shown in simulation, but the SVA checks catch the cause directly: `a_wr_gray_1bit` fires at the first edge where binary counting flips more than one bit, and `a_wr_gray` fires on every edge where binary and Gray differ (they agree only for 0 and 1, which is why nothing fires before wptr 2). In the XSim directed test, the data check still passed (`0 1 2 3`); the only sign outside the assertions was `c_drained = 0`, because `empty` never rose again. A cover caught a real bug that the data check missed.

### SVA findings

- **Assertions that reuse the design's logic miss the design's bugs.** The first versions of the pointer checks were `push |=> ...` and `!push |=> $stable(wr_ptr)`. With mutation 1 (`push = wr_en`), `push` was 1 on the overflow write, the pointer moved by 1, and both properties passed: they were consistent with the bug. Rewriting the antecedents as `wr_en && !full` (the spec's definition of an accepted write) made `a_wr_hold` fire. The read side was written the same way from the start.
- **A mutation needs stimulus that reaches it.** Mutation 4 only differs from correct RTL when `rd_en && empty`. The first directed test read exactly DEPTH times and never read from an empty FIFO, so the mutation would have passed silently. Adding the extra read (and `c_rd_when_empty` to prove it happened) made `a_rd_hold` fire.
- **Clock domain slip.** `a_rd_inc` was first written on `@(posedge wclk)`. `|=>` then means one *write* clock later, which is not when `rd_ptr` updates, so it gives false failures. Every read-side property now uses `rclk`.
- **Operator precedence.** An early version of the Gray invariant, `wr_ptr ^ (wr_ptr >> 1) == wr_gray`, parses as `wr_ptr ^ ((wr_ptr >> 1) == wr_gray)` because `==` binds tighter than `^`. The result is nonzero whenever `wr_ptr` is, so it passes almost always, even with a corrupted `wr_gray`. Fixed with parentheses.
- **Width at wraparound.** `wr_ptr == $past(wr_ptr) + 1` is evaluated at 32 bits because of the literal, so at wrap it compares 0 with 8 and fails on correct RTL. `+ 1'b1` keeps the sum at AW+1 bits.
- **Testbench sampling races.** Checking `full` or printing `data_out` on the same `posedge` that updates them reads the old value (the DUT's nonblocking assignment has not landed). The first read loop printed `X X 0 1`. Checks moved to the `negedge`.

### Bugs found while writing the RTL

- `full`/`empty` compared the raw write and read pointers directly: two clock domains in one expression, with no synchronizer
- logic used the first synchronizer flop's output (`wr_sync2`), the one that can go metastable
- bin2gray was combinational into the synchronizer; fixed with a Gray register so the crossing starts at a flop
- synchronizer flops declared 1 bit wide, dropping all but the low pointer bit
- memory addressed with the other domain's synced Gray pointer instead of the side's own binary pointer
- flag compares mixed binary and Gray values
- `full` used `!=` on the top two bits (true if only one differs), so 3 entries looked full
- an extra `wr_data` register delayed write data by one cycle; an extra `data_out` register gave two cycles of read latency
- `if (push)` without `begin`/`end`, so the pointer moved every cycle
- the same flop assigned in two `always_ff` blocks, including Gray registers reset in the wrong domain
- `wr_ptr_next = wr_ptr_next + push`: a combinational loop
- synchronizer flops not reset, so `empty` started as X
- reset polarity inverted (`if (wrst_n_sync)`), and the memory placed inside an async-reset block

### Testbench false failure: stale build

After running `make DEPTH=8`, a plain `make` reused the DEPTH 8 build while the Python tests assumed DEPTH 4. `full` never rose after 4 pushes and the random test reported an overflow at 4 entries: correct behaviour for an 8-deep FIFO. The give-away was the missing `iverilog` line at the top of the output. Fixed with `make clean`. Lesson: before deciding whether the RTL or the test is wrong, check what is actually being run.
After running `make DEPTH=8`, a plain `make` reused the DEPTH 8 build while the Python tests assumed DEPTH 4. `full` never rose after 4 pushes and the random test reported an overflow at 4 entries: correct behaviour for an 8-deep FIFO. The give-away was the missing `iverilog` line at the top of the output. Fixed with `make clean`. Lesson: before deciding whether the RTL or the test is wrong, check what is actually being run.