.globl _start
_start:
    li   x1, 0x80F37F05
    li   x2, 0x11223344

    sw   x1, 0(x0)          # three copies of the same row
    sw   x1, 4(x0)
    sw   x1, 8(x0)

    sb   x2, 5(x0)          # change one byte
    sh   x2, 10(x0)         # change two bytes

    lb   x10, 1(x0)
    lb   x11, 2(x0)
    lbu  x12, 2(x0)
    lh   x13, 2(x0)
    lhu  x14, 2(x0)
    lb   x15, 5(x0)
    lw   x16, 8(x0)
