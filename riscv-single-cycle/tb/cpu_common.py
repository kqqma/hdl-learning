from cocotb.clock import Clock
from cocotb.triggers import FallingEdge
import cocotb

def check(name, value, expected):
    got = int(value) if value.is_resolvable else "X"
    assert got == expected, f"{name} = {got}, expected {expected}"

async def run_and_check(dut, cycles, regs={}, mem={}):
    assert regs or mem, "nothing to check"
    dut.reset.value = 1
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    await FallingEdge(dut.clk)
    await FallingEdge(dut.clk)
    dut.reset.value = 0
    for _ in range(cycles):
        await FallingEdge(dut.clk)

    for i, exp in mem.items():
        check(f"mem[{i}]", dut.u_dmem.mem[i].value, exp)
    for r, exp in regs.items():
        check(f"x{r}", dut.u_regfile.regs[r].value, exp)