# Color-cycling RGB LED demo for the memory-mapped LED/RGB PWM peripheral
# (memory.sv, address 0xFFFFFFFC / -4(x0)). Ports hsv.sv's 6-sector hue
# wheel into software: one channel held at max, one held at 0, and the
# third ramped, rotating which channel does what every time the ramping
# channel hits its boundary (0 or 255).
#
# FADE RATE: one channel step happens every FADE_MS milliseconds, so a
# full six-sector wheel takes 6 * 255 * FADE_MS ms. FADE_MS is the literal
# in the `addi x13, x0, 3` below -- change that one number to retune:
#   1 -> 1.53 s per wheel (fastest, original)
#   3 -> 4.6 s  per wheel (current: a smooth, readable fade)
#   8 -> 12.2 s per wheel (slow drift)
#
# Registers: x1=r x2=g x3=b x4=sector(0-5) x5=last-seen millis snapshot
#            x6,x7=scratch  x8,x9=scratch for packing the store word
#            x12=millis-tick counter  x13=FADE_MS reload value
#
# NOTE: memory.sv actually reads memory/rv32i_test{0,1,2,3}.txt (one
# byte-plane of each instruction word per file), not this file -- this
# is just documentation. Those four files were generated from this
# source with memory/assemble.py, a minimal RV32I assembler covering
# only the instructions this processor's controller_fsm/alu_decoder
# support. If you edit this file, regenerate the four .txt files with:
#   python3 memory/assemble.py memory/rv32i_test.s memory/rv32i_test
# or the hardware/simulation won't see your change.

    addi x1, x0, 255  # r = 255 (start red)
    addi x2, x0, 0  # g = 0
    addi x3, x0, 0  # b = 0
    addi x4, x0, 0         # sector = 0
    addi x12, x0, 0        # tick counter = 0
    lw   x5, -8(x0)        # x5 = millis snapshot

main_loop:
    lw   x6, -8(x0)        # x6 = current millis
    beq  x6, x5, main_loop # spin until millis ticks forward
    addi x5, x6, 0         # snapshot the new millis

    # Fade-rate divider: only advance a channel every FADE_MS ticks, so the
    # ramp is slow enough to read as a fade rather than a 1.5 s blur.
    addi x12, x12, 1       # count this millisecond
    addi x13, x0, 3        # <-- FADE_MS: ms per channel step
    bne  x12, x13, main_loop
    addi x12, x0, 0        # reached FADE_MS: reset and do one step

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

sector0:                    # g up to 255, then -> sector1
    addi x2, x2, 1
    addi x7, x0, 255
    bne  x2, x7, store_color
    addi x4, x0, 1
    jal  x0, store_color

sector1:                    # r down to 0, then -> sector2
    addi x1, x1, -1
    bne  x1, x0, store_color
    addi x4, x0, 2
    jal  x0, store_color

sector2:                    # b up to 255, then -> sector3
    addi x3, x3, 1
    addi x7, x0, 255
    bne  x3, x7, store_color
    addi x4, x0, 3
    jal  x0, store_color

sector3:                    # g down to 0, then -> sector4
    addi x2, x2, -1
    bne  x2, x0, store_color
    addi x4, x0, 4
    jal  x0, store_color

sector4:                    # r up to 255, then -> sector5
    addi x1, x1, 1
    addi x7, x0, 255
    bne  x1, x7, store_color
    addi x4, x0, 5
    jal  x0, store_color

sector5:                    # b down to 0, then -> sector0
    addi x3, x3, -1
    bne  x3, x0, store_color
    addi x4, x0, 0

store_color:
    slli x8, x1, 16  # x8 = r << 16
    slli x9, x2, 8  # x9 = g << 8
    or   x8, x8, x9
    or   x8, x8, x3  # x8 |= b
    lui  x9, 0xFF000  # x9 = 0xFF000000 (user LED always full on)
    or   x8, x8, x9
    sw   x8, -4(x0)  # write LED/RGB peripheral word
    jal  x0, main_loop
