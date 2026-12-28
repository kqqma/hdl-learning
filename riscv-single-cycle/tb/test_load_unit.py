import random
import cocotb
from cocotb.triggers import Timer

LB, LH, LW, LBU, LHU = 0b000, 0b001, 0b010, 0b100, 0b101

# legal offsets for each load
OFFSETS = {LB: [0, 1, 2, 3], LBU: [0, 1, 2, 3], LH: [0, 2], LHU: [0, 2], LW: [0]}

def expected(word, offset, funct3):
    result = (word >> (offset * 8))
    if (funct3 == LB):
        b = result & 0xFF
        if ((b >> 7) == 1):
            return result | 0xFFFFFF00
        else:
            return b
    elif (funct3 == LBU):
        return result & 0xFF
    elif (funct3 == LH):
        b = result & 0xFFFF
        if ((b >> 15) == 1):
            return result | 0xFFFF0000
        else:
            return b
    elif (funct3 == LHU):
        return result & 0xFFFF
    elif (funct3 == LW):
        return result & 0xFFFFFFFF
@cocotb.test()
async def test_load_unit(dut):
    words = [0x80F37F05, 0x00000000, 0xFFFFFFFF]
    words += [random.getrandbits(32) for _ in range(97)]

    for word in words:
        for funct3, offsets in OFFSETS.items():
            for offset in offsets:
                dut.word.value = word
                dut.funct3.value = funct3
                dut.offset.value = offset
                await Timer(1, unit="ns")
                got = int(dut.data.value)
                exp = expected(word, offset, funct3)
                assert got == exp, (f"word={word:08x} funct3={funct3:03b} "
                                    f"offset={offset}: got {got:08x}, expected {exp:08x}")