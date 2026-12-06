# Diagnostic 4: the REAL colour program, byte-for-byte in its sector logic,
# but the LEDs show the SECTOR NUMBER x4 instead of the packed colour. That
# makes the state machine itself visible.
#
# Expected: the RGB colour changes every 255 ms through six steps --
#   off -> red -> green -> yellow -> blue -> magenta -> off ...
#   (sector 0    1      2       3        4      5)
#
#   steady single colour -> stuck in that sector; the colour names it
#   rapid flicker/blend  -> sectors advancing every millisecond (bne failing)

    addi x1, x0, 255
    addi x2, x0, 0
    addi x3, x0, 0
    addi x4, x0, 0
    lw   x5, -8(x0)
main_loop:
    lw   x6, -8(x0)
    beq  x6, x5, main_loop
    addi x5, x6, 0

    beq  x4, x0, sector0
    addi x7, x0, 1
    beq  x4, x7, sector1
    addi x7, x0, 2
    beq  x4, x7, sector2
    addi x7, x0, 3
    beq  x4, x7, sector3
    addi x7, x0, 4
    beq  x4, x7, sector4
    jal  x0, sector5

sector0:
    addi x2, x2, 1
    addi x7, x0, 255
    bne  x2, x7, show
    addi x4, x0, 1
    jal  x0, show
sector1:
    addi x1, x1, -1
    bne  x1, x0, show
    addi x4, x0, 2
    jal  x0, show
sector2:
    addi x3, x3, 1
    addi x7, x0, 255
    bne  x3, x7, show
    addi x4, x0, 3
    jal  x0, show
sector3:
    addi x2, x2, -1
    bne  x2, x0, show
    addi x4, x0, 4
    jal  x0, show
sector4:
    addi x1, x1, 1
    addi x7, x0, 255
    bne  x1, x7, show
    addi x4, x0, 5
    jal  x0, show
sector5:
    addi x3, x3, -1
    bne  x3, x0, show
    addi x4, x0, 0

show:
    addi x7, x0, 1
    beq  x4, x7, d1
    addi x7, x0, 2
    beq  x4, x7, d2
    addi x7, x0, 3
    beq  x4, x7, d3
    addi x7, x0, 4
    beq  x4, x7, d4
    addi x7, x0, 5
    beq  x4, x7, d5
    addi x8, x0, 0          # sector 0 -> RGB off
    jal  x0, emit
d1:
    addi x10, x0, 255
    slli x8, x10, 16        # red
    jal  x0, emit
d2:
    addi x10, x0, 255
    slli x8, x10, 8         # green
    jal  x0, emit
d3:
    addi x10, x0, 255
    slli x8, x10, 16
    slli x11, x10, 8
    or   x8, x8, x11        # yellow
    jal  x0, emit
d4:
    addi x10, x0, 255
    or   x8, x0, x10        # blue
    jal  x0, emit
d5:
    addi x10, x0, 255
    slli x8, x10, 16
    or   x8, x8, x10        # magenta
emit:
    lui  x9, 0xFF000
    or   x8, x8, x9
    sw   x8, -4(x0)
    jal  x0, main_loop
