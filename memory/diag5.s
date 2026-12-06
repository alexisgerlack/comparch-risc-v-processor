# Diagnostic 5: `bne` -- the one instruction the real program uses that no
# passing diagnostic has exercised on hardware. Tests BOTH directions.
#
#   GREEN  + user LED -> bne correct both ways (expected)
#   BLUE   + user LED -> bne wrongly TAKEN when operands are equal
#   YELLOW + user LED -> bne wrongly NOT taken when operands differ
#   RED    + user LED -> halted/stuck inside the bne test

    addi x1, x0, 255
    slli x8, x1, 16
    lui  x9, 0xFF000
    or   x8, x8, x9
    sw   x8, -4(x0)        # RED marker

    addi x1, x0, 5
    addi x2, x0, 5
    bne  x1, x2, bad       # equal -> must NOT branch
    addi x2, x0, 6
    bne  x1, x2, good      # unequal -> MUST branch
    jal  x0, bad2

good:
    addi x1, x0, 255
    slli x8, x1, 8         # green
    jal  x0, emit
bad:
    addi x1, x0, 255
    or   x8, x0, x1        # blue
    jal  x0, emit
bad2:
    addi x1, x0, 255
    slli x8, x1, 16
    slli x9, x1, 8
    or   x8, x8, x9        # yellow
emit:
    lui  x9, 0xFF000
    or   x8, x8, x9
    sw   x8, -4(x0)
spin:
    jal  x0, spin
