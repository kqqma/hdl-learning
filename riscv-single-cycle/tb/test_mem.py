import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge

CYCLES = 10   # 8 instructions + 2 spare

EXPECTED_MEM  = {6: 5, 7: 9}   # mem index: value   <- you fill in
EXPECTED_REGS = {2: 5, 7: 9}   # register number: value   <- you fill in

def check(name, value, expected):
    assert value.is_resolvable and int(value) == expected, \
        f"{name} = {value}, expected {expected}"

@cocotb.test()
async def test_mem(dut):
    dut.reset.value = 1
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    await FallingEdge(dut.clk)
    await FallingEdge(dut.clk)
    dut.reset.value = 0
    for _ in range(CYCLES):
        await FallingEdge(dut.clk)

    for i, exp in EXPECTED_MEM.items():
        check(f"mem[{i}]", dut.u_dmem.mem[i].value, exp)
    for r, exp in EXPECTED_REGS.items():
        check(f"x{r}", dut.u_regfile.regs[r].value, exp)