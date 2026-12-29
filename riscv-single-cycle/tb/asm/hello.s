.globl _start
_start:
    lui  x5, 0x10000     # x5 = UART address

    addi x6, x0, 72      # 'H'
    jal  x1, send
    addi x6, x0, 101     # 'e'
    jal  x1, send
    addi x6, x0, 108     # 'l'
    jal  x1, send
    addi x6, x0, 108     # 'l'
    jal  x1, send
    addi x6, x0, 111     # 'o'
    jal  x1, send

done:
    jal  x0, done        # stay here forever

send:                    # sends the byte in x6
    lw   x7, 0(x5)       # read the busy flag
    bne  x7, x0, send    # still busy? check again
    sb   x6, 0(x5)       # free: send it
    jalr x0, 0(x1)             # go back to the caller