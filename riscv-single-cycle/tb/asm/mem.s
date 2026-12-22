.globl _start
_start:
    addi x1, x0, 5
    addi x3, x0, 16
    sw   x1, 8(x3)
    lw   x2, 8(x3)
    addi x5, x0, 32
    addi x6, x0, 9
    sw   x6, -4(x5)
    lw   x7, -4(x5)