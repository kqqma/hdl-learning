import os
DEPTH = int(os.environ.get("DEPTH", 4))   # default matches the RTL default
import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge, ClockCycles, Timer
import random
from collections import deque


async def wait_not_empty(dut, N):
    await FallingEdge(dut.rclk)
    for i in range(N):
        await FallingEdge(dut.rclk)
        if dut.empty.value == 0:
            return
    assert dut.empty.value == 0, f"empty flag did not raise after {N} cycles, empty = {dut.empty.value}"
    
    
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
    cocotb.start_soon(Clock(dut.wclk, wper, unit="ns").start())  # instantiate a {wper} ns period clock on dut.wclk
    if offset > 0:
        await Timer(offset, unit="ns")
    cocotb.start_soon(Clock(dut.rclk, rper, unit="ns").start())  # instantiate a {rper} ns period clock on dut.rclk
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
    for i in range(DEPTH):
        await wait_not_empty(dut, 5)
        await pop(dut)
        assert dut.data_out.value == i, f"data out: {dut.data_out.value}, expected {i}"
    assert dut.empty.value == 1, f"empty = {dut.empty.value}, expected 1"

        

