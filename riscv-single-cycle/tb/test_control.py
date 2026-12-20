import cocotb
from cocotb.triggers import Timer
import random


OP_R = 0b0110011
OP_IMM = 0b0010011
LOAD = 0b0000011
STORE = 0b0100011
BRANCH = 0b1100011
JAL = 0b1101111
JALR = 0b1100111
LUI = 0b0110111
AUIPC = 0b0010111
FENCE = 0b0001111
SYSTEM = 0b1110011

CONTROL = {
    OP_R: {   # OP R
        "regwrite": 1,
        "imm_src": None,
        "alusrc": 0,
        "memwrite": 0,
        "resultsrc": 0b00,
        "branch": 0,
        "jump": 0,
        "jalr": 0,
        "alusrc_a": 0b00

    },

    OP_IMM: {   # OP IMM
        "regwrite": 1,
        "imm_src": 0b001,
        "alusrc": 1,
        "memwrite": 0,
        "resultsrc": 0b00,
        "branch":  0,
        "jump": 0,
        "jalr": 0,
        "alusrc_a": 0b00
    },

    LOAD: {   # LOAD
        "regwrite": 1,
        "imm_src": 0b001,
        "alusrc": 1,
        "memwrite": 0,
        "resultsrc": 0b01,
        "branch": 0,
        "jump": 0,
        "jalr": 0,
        "alusrc_a": 0b00
    },
    STORE: {   # STORE
        "regwrite": 0,
        "imm_src": 0b010,
        "alusrc": 1,
        "memwrite": 1,
        "resultsrc": 0b01,
        "branch": 0,
        "jump": 0,
        "jalr": 0,
        "alusrc_a": 0b00
    },
    BRANCH: {   # BRANCH
        "regwrite": 0,
        "imm_src": 0b011,
        "alusrc": 0,
        "memwrite": 0,
        "resultsrc": None,
        "branch": 1,
        "jump": 0,
        "jalr": 0,
        "alusrc_a": 0b00
    },
    JAL: {   # JAL
        "regwrite": 1,
        "imm_src": 0b101,
        "alusrc": None,
        "memwrite": 0,
        "resultsrc": 0b10,
        "branch": 0,
        "jump": 1,
        "jalr": 0,
        "alusrc_a": None
    },
    JALR: {   # JALR
        "regwrite": 1,
        "imm_src": 0b001,
        "alusrc": 1,
        "memwrite": 0,
        "resultsrc": 0b10,
        "branch": 0,
        "jump": 0,
        "jalr": 1,
        "alusrc_a": 0b00
    },
    LUI: {   # LUI
        "regwrite": 1,
        "imm_src": 0b100,
        "alusrc": 1,
        "memwrite": 0,
        "resultsrc": 0b00,
        "branch": 0,
        "jump": 0,
        "jalr": 0,
        "alusrc_a": 0b01
    },
    AUIPC: {   # AUIPC
        "regwrite": 1,
        "imm_src": 0b100,
        "alusrc": 1,
        "memwrite": 0,
        "resultsrc": 0b00,
        "branch": 0,
        "jump": 0,
        "jalr": 0,
        "alusrc_a": 0b10
    }
}
    
def expected_alu(opcode, funct3, bit30):
    if opcode in (LOAD, STORE, JALR, LUI, AUIPC):
        return 0b0000
    elif opcode == BRANCH:
        return 0b1000
    elif (opcode == OP_IMM and funct3 == 0b101) or opcode == OP_R:
        return (bit30 << 3) | funct3
    elif opcode == OP_IMM:
        return (0b0 << 3) | funct3
    elif opcode == JAL:
        return None
    else:
        return None

def make_instr(opcode, funct3, bit30):
    mask = 0xFFFFFFFF
    junkmask = 0xBFFF8F80
    instr = ((bit30 << 30) | (funct3 << 12) | opcode) & mask
    randombits = random.getrandbits(32) & junkmask | instr
    return randombits

@cocotb.test()
async def test_control(dut):
    for op in CONTROL.keys():
        for funct3 in range(8):
            for bit30 in range(2):
                instr = make_instr(op, funct3, bit30)
                dut.instr.value = instr
                await Timer(1, 'ns')
                expected = CONTROL[op]
                for key, value in expected.items():   # walk every signal in the row
                    
                    if value is None:
                        continue
                    else:
                        v = getattr(dut, key).value

                        assert v.is_resolvable and v == value, f"{key}: got {v}, expected {value} (op={op:07b})"

    for i in CONTROL.keys():
        for j in range(8):
            for k in range(2):
                instr = make_instr(i, j, k)
                aluvalue = expected_alu(i, j, k)
                if aluvalue is None:
                    continue
                else:
                    dut.instr.value = instr
                    await Timer(1, 'ns')
                    assert int(dut.alu.value) == aluvalue, f"got {dut.alu.value}, expected {aluvalue}"
    #random
    for i in range(50):
        for j in range(8):
            for k in range(2):
                
                randomop = random.getrandbits(7)
                while (randomop in CONTROL):
                    randomop = random.getrandbits(7)

                case = [SYSTEM, FENCE, randomop]
                randselect = random.choice(case)
                instrrand = make_instr(randselect, j, k)
                dut.instr.value = instrrand
                await Timer(1, 'ns')
                assert dut.regwrite.value == 0, f"regwrite is {dut.regwrite.value}"
                assert dut.memwrite.value == 0, f"memwrite is {dut.memwrite.value}"
                assert dut.branch.value == 0, f"branch is {dut.branch.value}"
                assert dut.jump.value == 0, f"jump is {dut.jump.value}"
                assert dut.jalr.value == 0, f"jalr is {dut.jalr.value}"
        



