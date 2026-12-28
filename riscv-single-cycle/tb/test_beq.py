import cocotb
from cpu_common import run_and_check

@cocotb.test()
async def test_beq(dut):
    await run_and_check(dut, cycles=12, regs={3: 0, 4: 1, 5: 2})