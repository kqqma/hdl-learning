import cocotb
from cpu_common import run_and_check

@cocotb.test()
async def test_branches(dut):
    # x10..x14 = bne, blt, bge, bltu, bgeu
    # 2 = correct, 0 = always taken, 3 = never taken, 1 = inverted
    await run_and_check(dut, cycles=36,
                        regs={10: 2, 11: 2, 12: 2, 13: 2, 14: 2, 5: 0, 6: 3})
