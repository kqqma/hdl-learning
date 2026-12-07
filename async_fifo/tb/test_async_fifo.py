import os
DEPTH = int(os.environ.get("DEPTH", 4))   # default matches the RTL default
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, ClockCycles, Timer
import random
from collections import deque


async def wait_not_empty(dut, N):
    for i in range(N):
        await FallingEdge(dut.rclk)
        if dut.empty.value == 0:
            return
    assert dut.empty.value == 0, f"empty flag did not raise after {N} cycles, empty = {dut.empty.value}"


async def wait_not_full(dut, N):
    for i in range(N):
        await FallingEdge(dut.wclk)
        if dut.full.value == 0:
            return
    assert dut.full.value == 0, f"full flag did not raise after {N} cycles, full = {dut.full.value}"
    
    
async def reset(dut):
    dut.wr_en.value = 0
    dut.rd_en.value = 0
    dut.resetn.value = 0 # flashes the reset signal low for 2 clock cycles to reset the DUT
    await ClockCycles(dut.rclk, 2) #waits for 2 clock cycles to ensure the reset is applied
    await ClockCycles(dut.wclk, 2)
    dut.resetn.value = 1
    await ClockCycles(dut.rclk, 2) #waits for 2 clock cycles to ensure the reset is applied
    await ClockCycles(dut.wclk, 2)

async def push(dut, data):
    await FallingEdge(dut.wclk)
    dut.wr_en.value = 1
    dut.data_in.value = data
    await FallingEdge(dut.wclk)
    dut.wr_en.value = 0

    
async def pop(dut):
    await FallingEdge(dut.rclk)
    dut.rd_en.value = 1
    await FallingEdge(dut.rclk)
    dut.rd_en.value = 0
    return dut.data_out.value


@cocotb.test()
@cocotb.parametrize(clocks=[(10, 17, 0), (20, 10, 0), (10, 10.1, 0), (10, 10, 3), (10, 10, 0)])
async def test_async_fifo(dut, clocks):
    wper, rper, offset = clocks
    cocotb.start_soon(Clock(dut.wclk, wper, unit="ns").start())  # instantiate a wper ns period clock on dut.wclk
    if offset > 0:
        await Timer(offset, unit="ns")
    cocotb.start_soon(Clock(dut.rclk, rper, unit="ns").start())  # instantiate a rper ns period clock on dut.rclk
    await reset(dut)

    #check the fifo is empty after reset
    assert dut.full.value  == 0,  f"full = {dut.full.value}, expected 0"
    assert dut.empty.value == 1, f"empty = {dut.empty.value}, expected 1"

    await push(dut, 1)
    await wait_not_empty(dut, 5)
    await pop(dut)
    assert dut.data_out.value == 1, f"data out = {dut.data_out.value}, expected 1"


@cocotb.test()
@cocotb.parametrize(clocks=[(10, 17, 0), (20, 10, 0), (10, 10.1, 0), (10, 10, 3), (10, 10, 0)])
async def test_fill_drain(dut, clocks):
    wper, rper, offset = clocks
    cocotb.start_soon(Clock(dut.wclk, wper, unit="ns").start())  # write clock
    if offset > 0:
        await Timer(offset, unit="ns")
    cocotb.start_soon(Clock(dut.rclk, rper, unit="ns").start())  # read clock
    await reset(dut)


    for i in range(DEPTH):
        await push(dut, i)
        if i < DEPTH - 1:
            assert dut.full.value == 0, f"full = {dut.full.value}, expected 0"
        else:
            assert dut.full.value == 1, f"full = {dut.full.value}, expected 1"
    await push(dut, 67) # check for full flag
    assert dut.full.value == 1, f"full = {dut.full.value}, expected 1"
    await wait_not_empty(dut, 5)
    await pop(dut)
    await wait_not_full(dut, 5) #check that full flag drops
    assert dut.data_out.value == 0, f"data out = {dut.data_out.value}, expected 0"
    assert dut.full.value == 0, f"full = {dut.full.value}, expected 0"
    await push(dut, 68)
    assert dut.full.value == 1, f"full = {dut.full.value}, expected 1"

    for i in range(DEPTH):
        await wait_not_empty(dut, 5)
        await pop(dut)
        if i < DEPTH - 1:
            assert dut.data_out.value == i + 1, f"data out: {dut.data_out.value}, expected {i+1}"
        else:
            assert dut.data_out.value == 68, f"data out: {dut.data_out.value}, expected 68"
    assert dut.empty.value == 1, f"empty = {dut.empty.value}, expected 1"

PHASES = {"fill": (0.8, 0.2), "drain": (0.2, 0.8), "balanced": (0.5, 0.5)}
class SB:
    def __init__(self):
        self.model = deque()
        self.phase = "fill"
        self.stop = False
        self.full_seen = 0
        self.empty_seen = 0
        self.push_blocked = 0
        self.pop_blocked = 0
        self.max_occupancy = 0

async def writer(dut, sb):
    while True:
        await FallingEdge(dut.wclk)
        if sb.stop:
            break

        p_wr, p_rd = PHASES[sb.phase]
        wr_en   = 1 if random.random() < p_wr else 0
        data_in = random.randint(0, 255)

        full    = int(dut.full.value)
        push_ok = wr_en and not full

        if full:
            sb.full_seen += 1
        if wr_en and full:
            sb.push_blocked += 1
        if push_ok:
            assert len(sb.model) < DEPTH, f"overflow: push accepted with {len(sb.model)} entries"
            sb.model.append(data_in)
            sb.max_occupancy = max(sb.max_occupancy, len(sb.model))

        dut.wr_en.value   = wr_en
        dut.data_in.value = data_in

    dut.wr_en.value = 0

async def reader(dut, sb):
    pending = None
    while True:
        await FallingEdge(dut.rclk)
        if pending is not None:
            got = int(dut.data_out.value)
            assert got == pending, f"data_out = {got}, expected {pending}"
            pending = None
        if sb.stop:
            break
        p_wr, p_rd = PHASES[sb.phase]
        rd_en   = 1 if random.random() < p_rd else 0

        empty   = int(dut.empty.value)
        pop_ok  = rd_en and not empty
        if empty:
            sb.empty_seen += 1
        if rd_en and empty:
            sb.pop_blocked += 1
        if pop_ok:
            assert len(sb.model) > 0, f"underflow: pop accepted with {len(sb.model)} entries"
            pending = sb.model.popleft()

        dut.rd_en.value   = rd_en

    dut.rd_en.value = 0

@cocotb.test()
@cocotb.parametrize(clocks=[(10, 17, 0), (20, 10, 0), (10, 10.1, 0), (10, 10, 3), (10, 10, 0)])
async def scoreboard_fifo(dut, clocks):
    wper, rper, offset = clocks
    cocotb.start_soon(Clock(dut.wclk, wper, unit="ns").start())  
    if offset > 0:
        await Timer(offset, unit="ns")
    cocotb.start_soon(Clock(dut.rclk, rper, unit="ns").start())  
    await reset(dut)
    sb = SB()
    w = cocotb.start_soon(writer(dut, sb))
    r = cocotb.start_soon(reader(dut, sb))
    for rep in range(5): #set an outer cycle
        for name in ["fill", "drain", "balanced"]:
            sb.phase = name
            await Timer(500, unit="ns")
    sb.stop = True
    await w
    await r

    while len(sb.model) > 0:
        await wait_not_empty(dut, 5)
        value = await pop(dut)
        value1 = sb.model.popleft()
        assert value == value1, f"data out: {value}, expected {value1}"
    assert dut.empty.value == 1, f"empty = {dut.empty.value}, expected 1"
    dut._log.info(f"full={sb.full_seen} empty={sb.empty_seen} "
                    f"push_blocked={sb.push_blocked} pop_blocked={sb.pop_blocked} "
                    f"max_occupancy={sb.max_occupancy}")
    assert sb.full_seen > 0, "never reached full"
    assert sb.empty_seen > 0, "never reached empty"
    assert sb.push_blocked > 0, "never pushed while full"
    assert sb.pop_blocked > 0, "never popped while empty"
    assert sb.max_occupancy == DEPTH, f"max occupancy {sb.max_occupancy} != depth {DEPTH}"