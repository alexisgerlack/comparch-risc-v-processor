# Diagnostic 2: does `lw` from the millis peripheral work, does millis
# actually advance, and does the beq spin-wait exit?
#
# Stores RED first as a "got this far" marker, then runs the exact
# spin-wait the real program uses, then stores GREEN if it escapes.
#
#   GREEN + user LED -> lw, millis and beq all work
#   RED   + user LED -> stuck in the spin: lw returns a constant, millis
#                       never advances, or beq is permanently taken
#   nothing lit      -> halted before even the first store

    addi x1, x0, 255
    slli x8, x1, 16
    lui  x9, 0xFF000
    or   x8, x8, x9
    sw   x8, -4(x0)        # RED marker: reached the lw test

    lw   x5, -8(x0)        # snapshot millis
wait:
    lw   x6, -8(x0)        # re-read it
    beq  x6, x5, wait      # spin while unchanged

    addi x1, x0, 255       # escaped the spin
    slli x8, x1, 8
    lui  x9, 0xFF000
    or   x8, x8, x9
    sw   x8, -4(x0)        # GREEN: lw + millis + beq all good
spin:
    jal  x0, spin
