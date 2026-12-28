.globl _start
_start:
    addi x1, x0, -1
    addi x2, x0, 1
    addi x10, x0, 0
    addi x11, x0, 0
    addi x12, x0, 0
    addi x13, x0, 0
    addi x14, x0, 0

    bne  x1, x2, 1f         # taken
    addi x10, x10, 1
1:  bne  x1, x1, 1f         # not taken
    addi x10, x10, 2
1:
    blt  x1, x2, 1f         # taken: -1 < 1
    addi x11, x11, 1
1:  blt  x2, x1, 1f         # not taken
    addi x11, x11, 2
1:
    bge  x2, x1, 1f         # taken: 1 >= -1
    addi x12, x12, 1
1:  bge  x1, x2, 1f         # not taken
    addi x12, x12, 2
1:
    bltu x2, x1, 1f         # taken: 1 < 0xFFFFFFFF
    addi x13, x13, 1
1:  bltu x1, x2, 1f         # not taken
    addi x13, x13, 2
1:
    bgeu x1, x2, 1f         # taken: 0xFFFFFFFF >= 1
    addi x14, x14, 1
1:  bgeu x2, x1, 1f         # not taken
    addi x14, x14, 2
1:
    addi x5, x0, 3          # loop: backward branch
    addi x6, x0, 0
loop:
    addi x6, x6, 1
    addi x5, x5, -1
    bne  x5, x0, loop
