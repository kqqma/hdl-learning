import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge, FallingEdge, ClockCycles

# Your table: after each rising edge, the expected pc and registers.
# Only list registers that have been written so far.
EXPECTED = [
    (4,  {1: 5}),
    (8,  {1: 5, 2: 7}),
    (12, {1: 5, 2: 7, 3: 12}),
]

@cocotb.test()
async def test_cpu(dut):
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())

    # hold reset for 2 edges → pc = 0
    dut.reset.value = 1
    await ClockCycles(dut.clk, 2)
    dut.reset.value = 0

    for cycle, (exp_pc, exp_regs) in enumerate(EXPECTED, start=1):
        await RisingEdge(dut.clk)    # CPU executes one instruction
        await FallingEdge(dut.clk)   # half a cycle later: everything has settled

        pc = int(dut.pc.value)
        assert pc == exp_pc, f"cycle {cycle}: pc = {pc:#x}, expected {exp_pc:#x}"

        for reg, exp_val in exp_regs.items():
            got = int(dut.u_regfile.regs[reg].value)
            assert got == exp_val, f"cycle {cycle}: x{reg} = {got}, expected {exp_val}"