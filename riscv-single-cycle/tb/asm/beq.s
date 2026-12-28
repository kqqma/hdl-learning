.globl _start
_start:
    addi x1, x0, 5
    addi x2, x0, 5
    addi x3, x0, 0
    addi x4, x0, 0

    beq  x1, x2, skip1
    addi x3, x0, 1
skip1:
    addi x2, x0, 7
    beq  x1, x2, skip2
    addi x4, x0, 1
skip2:
    addi x5, x0, 2