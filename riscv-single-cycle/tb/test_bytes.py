import cocotb
from cpu_common import run_and_check

@cocotb.test()
async def test_bytes(dut):
    await run_and_check(dut, cycles=18,
        mem={0: 0x80F37F05, 1: 0x80F34405, 2: 0x33447F05},
        regs={10: 0x0000007F, 11: 0xFFFFFFF3, 12: 0x000000F3,
              13: 0xFFFF80F3, 14: 0x000080F3,
              15: 0x00000044, 16: 0x33447F05})
