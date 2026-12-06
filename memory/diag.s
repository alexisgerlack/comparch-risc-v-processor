# Hardware diagnostic: isolates `slli` from everything else.
#
# No loops, no branches, no millis timer -- just a straight line of
# instructions ending in one store and a self-jump, so whatever colour
# appears is permanent and unambiguous.
#
#   red   channel <- slli x1, 16   (tests the shifter)
#   green channel <- slli x3, 8    (tests the shifter again, other amount)
#   user LED      <- lui 0xFF000   (tests lui + or, known-good path)
#
# How to read the result on the board:
#   user LED + red + green (yellow RGB) -> slli works; the bug is elsewhere
#   user LED only, RGB dark             -> slli returns 0  (CONFIRMS the theory)
#   nothing lit at all                  -> never reached the store

    addi x1, x0, 255        # pc 0x00
    slli x2, x1, 16         # pc 0x04, x2 = 0x00FF0000 if slli works
    addi x3, x0, 255        # pc 0x08
    slli x4, x3, 8          # pc 0x0C, x4 = 0x0000FF00 if slli works
    lui  x5, 0xFF000        # pc 0x10, x5 = 0xFF000000 (user LED, known-good)
    or   x8, x2, x4         # pc 0x14
    or   x8, x8, x5         # pc 0x18
    sw   x8, -4(x0)         # pc 0x1C, write the LED/RGB peripheral
spin:
    jal  x0, spin           # pc 0x20, park here forever
