import cocotb
from cocotb.triggers import Timer
import random
def bits(x, hi, lo):
    return (x >> lo) & ((1 << (hi - lo + 1)) - 1)
def encode_i(offset):
    return bits(offset, 11, 0) << 20
def encode_s(offset):
    return (bits(offset, 11, 5) << 25) | (bits(offset, 4, 0) << 7)
def encode_b(offset):
    return (bits(offset, 12, 12) << 31) | (bits(offset, 11, 11) << 7) | (bits(offset, 10, 5) << 25) | (bits(offset, 4, 1) << 8)
def encode_j(offset):
    return (bits(offset, 20, 20) << 31) | (bits(offset, 10, 1) << 21) | (bits(offset, 11, 11) << 20) | (bits(offset, 19, 12) << 12)
def encode_u(offset):
    return bits(offset, 31, 12) << 12
MASK = 0xFFFFFFFF
async def immgen(dut, instr, imm_src, expected):
    dut.instr.value = instr
    dut.imm_src.value = imm_src
    await Timer(1, unit="ns")
    got = int(dut.imm.value)
    assert got == expected & MASK, f"imm_src={imm_src:03b} instr={instr:#010x} got={got:#010x} exp={expected & MASK:#010x}"

@cocotb.test()
async def test_i(dut):
    I_IMM_BITS = encode_i(-1)
    edges = [-2048, -1, 0 , 1, 2047]
    for i in range(1000):
        randoms = random.randint(-2048, 2047)
        randombits = random.getrandbits(32) & ~I_IMM_BITS & MASK
        await immgen(dut, encode_i(randoms) | randombits, 0b001, randoms)
    for i in range(len(edges)):
        await immgen(dut, encode_i(edges[i]), 0b001, edges[i])
    

@cocotb.test()
async def test_s(dut):
    S_IMM_BITS = encode_s(-1)
    edges = [-2048, -1, 0 , 1, 2047]
    for i in range(1000):
        randoms = random.randint(-2048, 2047)
        randombits = random.getrandbits(32) & ~S_IMM_BITS & MASK
        await immgen(dut, encode_s(randoms) | randombits, 0b010, randoms)
    for i in range(len(edges)):
        await immgen(dut, encode_s(edges[i]), 0b010, edges[i])


@cocotb.test()
async def test_B(dut):
    B_IMM_BITS = encode_b(-1)
    edges = [-4096, -2, 0 , 2, 4094]
    for i in range(1000):
        randoms = random.randrange(-4096, 4094, 2)
        randombits = random.getrandbits(32) & ~B_IMM_BITS & MASK
        await immgen(dut, encode_b(randoms) | randombits, 0b011, randoms)
    for i in range(len(edges)):
        await immgen(dut, encode_b(edges[i]), 0b011, edges[i])

@cocotb.test()
async def test_U(dut):
    U_IMM_BITS = 0xFFFFF000
    edges = [0x7FFFF000, 0x80000000, 0 , 0x00001000, 0xFFFFF000]
    for i in range(1000):
        randoms = random.getrandbits(20)
        offset = randoms << 12
        randombits = random.getrandbits(32) & ~U_IMM_BITS & MASK
        await immgen(dut, encode_u(offset) | randombits, 0b100, offset)
    for i in range(len(edges)):
        await immgen(dut, encode_u(edges[i]), 0b100, edges[i])

@cocotb.test()
async def test_J(dut):
    J_IMM_BITS = encode_j(-1)
    edges = [-1048576, -2, 0 , 2, 1048574]
    for i in range(1000):
        randoms = random.randrange(-1048576, 1048574, 2)
        randombits = random.getrandbits(32) & ~J_IMM_BITS & MASK
        await immgen(dut, encode_j(randoms) | randombits, 0b101, randoms)
    for i in range(len(edges)):
        await immgen(dut, encode_j(edges[i]), 0b101, edges[i])


@cocotb.test()
async def test_R(dut):
    for i in range(1000):
        randoms = random.getrandbits(32)
        randombits = random.getrandbits(32) & ~0x00000000 & MASK
        await immgen(dut, randombits, 0b000, 0)