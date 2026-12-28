.globl _start
_start:
    addi  x3, x0, 0
    addi  x4, x0, 0
    lui   x5, 0x12345
    auipc x6, 0x1
    jal   x7, over
    addi  x3, x0, 1         # skipped
over:
    auipc x8, 0
    jalr  x9, 13(x8)        # odd target: bit 0 must be cleared
    addi  x4, x0, 1         # skipped
    auipc x10, 0            # lands here
