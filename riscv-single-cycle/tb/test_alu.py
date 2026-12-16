import cocotb
from cocotb.triggers import Timer
import random
mask = 0xFFFFFFFF
OPS = [0b0000, 0b1000, 0b0111, 0b0110, 0b0100, 0b0001, 0b0101, 0b1101, 0b0010, 0b0011]
def to_signed(x):
        if (x & 0x80000000):
            return x - (1 << 32)
        else:
            return x
        
def alu_model(a, b, op):
    sh = b & 0x1F # shift limit is 31 
    if op == 0b0000:
        y= (a + b) & mask
    elif op == 0b1000:
        y= (a - b) & mask
    elif op == 0b0111:
        y= (a & b) & mask
    elif op == 0b0110:
        y= (a | b) & mask
    elif op == 0b0100:
        y= (a ^ b) & mask
    elif op == 0b0001:
        y= (a << sh) & mask
    elif op == 0b0101:
        y= (a >> sh) & mask
    elif op == 0b1101:
        y= (to_signed(a) >> sh) & mask
    elif op == 0b0010:
        y= (to_signed(a) < to_signed(b))
    elif op == 0b0011:
        y = (a < b) & mask
    else:
        raise ValueError("Invalid operation code")
    z = (y == 0)

    n = (y >> 31) & 1
    return (y & mask, int(z), n)
    

@cocotb.test()
async def test(dut):
    
    for i in range(1000):
        
        op = random.choice(OPS)
        a = random.randint(0, 0xFFFFFFFF)
        b = random.randint(0, 0xFFFFFFFF)
        dut.a.value = a
        dut.b.value = b
        dut.op.value = op
        await Timer(1, unit="ns")
        expected_y, expected_z, expected_n = alu_model(a, b, op)
        assert dut.y.value == expected_y, f"y: got {int(dut.y.value)}, expected {expected_y} (a={a}, b={b}, op={op:04b})"
        assert dut.z.value == expected_z, f"z: got {int(dut.z.value)}, expected {expected_z} (a={a}, b={b}, op={op:04b})"
        assert dut.n.value == expected_n, f"n: got {int(dut.n.value)}, expected {expected_n} (a={a}, b={b}, op={op:04b})"

    #edge values
        edge_values = [0, 1, 0xFFFFFFFF, 0x7FFFFFFF, 0x80000000]
        
        for a in edge_values:
            for b in edge_values:
                for op in OPS:
                    dut.a.value = a
                    dut.b.value = b
                    dut.op.value = op
                    await Timer(1, unit="ns")
                    expected_y, expected_z, expected_n = alu_model(a, b, op)
                    assert dut.y.value == expected_y, f"y: got {int(dut.y.value)}, expected {expected_y} (a={a}, b={b}, op={op:04b})"
                    assert dut.z.value == expected_z, f"z: got {int(dut.z.value)}, expected {expected_z} (a={a}, b={b}, op={op:04b})"
                    assert dut.n.value == expected_n, f"n: got {int(dut.n.value)}, expected {expected_n} (a={a}, b={b}, op={op:04b})"