    addi  x1, x0, 12         # 0b1100
    addi  x2, x0, 10         # 0b1010
    xor   x3, x1, x2
    and   x4, x1, x2
    lui   x5, 0x80000        # 0x80000000
    addi  x6, x0, 4
    srl   x7, x5, x6
    sra   x8, x5, x6
    addi  x10, x0, 0         # taken branches: skipped addi adds 0x100 (wrong path)
    bne   x1, x2, b1
    addi  x10, x10, 0x100
b1: addi  x10, x10, 1
    bge   x1, x2, b2
    addi  x10, x10, 0x100
b2: addi  x10, x10, 2
    bgeu  x5, x1, b3         # taken only if compared unsigned
    addi  x10, x10, 0x100
b3: addi  x10, x10, 4
    addi  x11, x0, 0         # not-taken branches: fall-through addi must run
    bne   x1, x1, n1
    addi  x11, x11, 1
n1: bge   x2, x1, n2
    addi  x11, x11, 2
n2: bgeu  x1, x5, n3
    addi  x11, x11, 4
n3: addi  x12, x0, 0x200     # sh test
    lui   x13, 0x89ABD
    addi  x13, x13, -0x211   # 0x89ABCDEF
    addi  x15, x0, 0x123
    sw    x0, 0(x12)
    sh    x15, 0(x12)        # lower half
    sh    x13, 2(x12)        # upper half
    lw    x14, 0(x12)
done:
    jal   x0, done
