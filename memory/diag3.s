# Diagnostic 3: does the x4 sector-dispatch chain pick the right target,
# and does `jal` reach its label?
#
# x4 is set to 3, so a correct dispatch must land on t3. Each possible
# landing site paints a different colour, so the colour names the bug.
#
#   WHITE   + user LED -> dispatch correct, jal works  (expected)
#   RED     + user LED -> stuck/halted inside the dispatch chain
#   user LED only      -> wrongly took the `beq x4, x0` (sector0) branch
#   GREEN   + user LED -> wrongly took the x4==1 (sector1) branch
#   BLUE    + user LED -> wrongly took the x4==2 (sector2) branch
#   YELLOW  + user LED -> fell through every beq to the trailing jal

    addi x1, x0, 255
    slli x8, x1, 16
    lui  x9, 0xFF000
    or   x8, x8, x9
    sw   x8, -4(x0)        # RED marker: reached the dispatch test

    addi x4, x0, 3         # pretend we are in sector 3
    beq  x4, x0, t0
    addi x7, x0, 1
    beq  x4, x7, t1
    addi x7, x0, 2
    beq  x4, x7, t2
    addi x7, x0, 3
    beq  x4, x7, t3
    jal  x0, tfall

t0:
    addi x8, x0, 0         # user LED only
    jal  x0, show
t1:
    addi x1, x0, 255
    slli x8, x1, 8         # green
    jal  x0, show
t2:
    addi x1, x0, 255
    or   x8, x0, x1        # blue
    jal  x0, show
t3:
    addi x1, x0, 255       # CORRECT target -> white
    slli x2, x1, 16
    slli x3, x1, 8
    or   x8, x2, x3
    or   x8, x8, x1
    jal  x0, show
tfall:
    addi x1, x0, 255
    slli x2, x1, 16
    slli x8, x1, 8
    or   x8, x8, x2        # yellow

show:
    lui  x9, 0xFF000
    or   x8, x8, x9
    sw   x8, -4(x0)
spin:
    jal  x0, spin
