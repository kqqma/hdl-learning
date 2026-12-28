import cocotb
from cpu_common import run_and_check

@cocotb.test()
async def test_jumps(dut):
    await run_and_check(dut, cycles=10,
                        regs={3: 0, 4: 0, 5: 0x12345000, 6: 0x100C,
                              7: 0x14, 8: 0x18, 9: 0x20, 10: 0x24})
