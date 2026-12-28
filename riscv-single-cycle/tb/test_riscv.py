import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge

MAX_CYCLES = 5000

@cocotb.test()
async def test_riscv(dut):
    dut.reset.value = 1
    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())
    await FallingEdge(dut.clk)
    await FallingEdge(dut.clk)
    dut.reset.value = 0

    # Each program ends in "1: j 1b", so the PC stops changing.
    last = None
    for cycle in range(MAX_CYCLES):
        await FallingEdge(dut.clk)
        pc = dut.pc.value
        assert pc.is_resolvable, f"PC is X at cycle {cycle}"
        if int(pc) == last:
            break
        last = int(pc)
    else:
        assert False, f"timeout, pc={last:#x}"

    a7 = dut.u_regfile.regs[17].value
    a0 = dut.u_regfile.regs[10].value
    assert a7.is_resolvable and int(a7) == 93, f"stuck at pc={last:#x} before finishing"
    assert a0.is_resolvable and int(a0) == 0, f"failed test case {a0.to_unsigned() if a0.is_resolvable else 'X'}"
