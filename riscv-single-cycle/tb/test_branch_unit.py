import cocotb
from cocotb.triggers import Timer

        
def branch_model(funct3, z, n, c, v):
    if funct3 == 0b000: 
        taken = z
    elif funct3 == 0b001:
        taken = z ^ 1
    elif funct3 == 0b100: 
        taken = (n ^ v)
    elif funct3 == 0b101:
        taken = (n ^ v) ^ 1
    elif funct3 == 0b110: 
        taken = c
    elif funct3 == 0b111:
        taken = c ^ 1
    else:
        taken = 0
    return taken

@cocotb.test()
async def test_branch_unit(dut):
    
    for funct3 in range(8):
        for flags in range(16):
            z = (flags >> 0) & 1
            n = (flags >> 1) & 1
            c = (flags >> 2) & 1
            v = (flags >> 3) & 1
            dut.z.value = z
            dut.n.value = n
            dut.c.value = c
            dut.v.value = v
            dut.funct3.value = funct3
            await Timer(1, 'ns')
            branchmodel = branch_model(funct3, z, n, c, v)
            assert int(dut.taken.value) == branchmodel, f"got {int(dut.taken.value)}, expected {branchmodel}, funct3={funct3:03b} z={z} n={n} v={v} c={c}"
            