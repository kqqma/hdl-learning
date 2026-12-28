import cocotb
from cocotb.triggers import Timer

RS2 = 0x11223344

# (funct3, offset, expected wdata, expected be)
CASES = [
    (0b000, 0, 0x44444444, 0b0001),   # sb
    (0b000, 1, 0x44444444, 0b0010),
    (0b000, 2, 0x44444444, 0b0100),
    (0b000, 3, 0x44444444, 0b1000),
    (0b001, 0, 0x33443344, 0b0011),   # sh
    (0b001, 2, 0x33443344, 0b1100),
    (0b010, 0, 0x11223344, 0b1111),   # sw
]

@cocotb.test()
async def test_store_unit(dut):
    dut.rs2.value = RS2
    for funct3, offset, exp_wdata, exp_be in CASES:
        dut.funct3.value = funct3
        dut.offset.value = offset
        await Timer(1, unit="ns")
        wdata = int(dut.wdata.value)
        be = int(dut.be.value)
        assert wdata == exp_wdata, f"funct3={funct3:03b} offset={offset}: wdata={wdata:08x}, expected {exp_wdata:08x}"
        assert be == exp_be, f"funct3={funct3:03b} offset={offset}: be={be:04b}, expected {exp_be:04b}"
        