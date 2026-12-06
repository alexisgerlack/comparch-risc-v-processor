    lui x1, 0xFEDCC         # pc = 0x00, x1 = 0xFEDCC000
    addi x1, x1, 0xA98      # pc = 0x04, x1 = 0xFEDCBA98
    srli x2, x1, 4          # pc = 0x08, x2 = 0x0FEDCBA9
    srai x3, x1, 4          # pc = 0x0C, x3 = 0xFFEDCBA9
    xori x4, x3, -1         # pc = 0x10, x4 = 0x00123456
    addi x5, x0, 2          # pc = 0x14, x5 = 0x00000002
    add x6, x5, x4          # pc = 0x18, x6 = 0x00123458
    sub x7, x6, x4          # pc = 0x1C, x7 = 0x00000002
    sll x8, x4, x5          # pc = 0x20, x8 = 0x0048D158
    ori x9, x8, 7           # pc = 0x24, x9 = 0x0048D15F
    auipc x10, 0x12345      # pc = 0x28, x10 = 0x12345028
    slt x11, x3, x4         # pc = 0x2C, x11 = 0x00000001
    sltu x12, x3, x4        # pc = 0x30, x12 = 0x00000000
    jal x13, 0x28           # pc = 0x34, x13 = 0x00000038
    addi x15, x0, 10        # pc = 0x38, x15 = 0x0000000A
    beq x15, x0, 12         # pc = 0x3C
    addi x15, x15, -1       # pc = 0x40
    jal x16, -8             # pc = 0x44, x16 = 0x00000048
    bltu x3, x4, 8          # pc = 0x48
    blt x3, x4, 20          # pc = 0x4C
                            # pc = 0x50
                            # pc = 0x54
                            # pc = 0x58
    jalr x14, 0(x13)        # pc = 0x5C, x14 = 0x00000060
    addi x17, x0, 0xC0      # pc = 0x60, x17 = 0x000000C0
    sb x17, -4(x0)          # pc = 0x64
    sb x17, -3(x0)          # pc = 0x68
    sb x17, -2(x0)          # pc = 0x6C
    sb x17, -1(x0)          # pc = 0x70
    fence iorw, iorw        # pc = 0x74, complete the MMIO stores before reading back
    lw x18, -4(x0)          # pc = 0x78, x18 = 0xC0C0C0C0
    lw x19, -12(x0)         # pc = 0x7C, x19 = micros
    lh x20, -4(x0)          # pc = 0x80, x20 = 0xFFFFC0C0
    lhu x21, -4(x0)         # pc = 0x84, x21 = 0x0000C0C0
    lb x22, -4(x0)          # pc = 0x88, x22 = 0xFFFFFFC0
    lbu x23, -4(x0)         # pc = 0x8C, x23 = 0x000000C0

    # Cycle through red, green, and blue every 100 ms, with an off phase.
    addi x24, x0, -8         # pc = 0x90, x24 = 0xFFFFFFF8 (millis timer)
    addi x25, x0, -4         # pc = 0x94, x25 = 0xFFFFFFFC (LED/RGB register)
    lw x26, 0(x24)           # pc = 0x98, initial millis count
    lui x27, 0x00C00         # pc = 0x9C, red duty = 0xC0
    lui x28, 0x80000         # pc = 0xA0, user LED duty = 0x80
    or x29, x27, x28         # pc = 0xA4
    sw x29, 0(x25)            # pc = 0xA8
    addi x23, x0, 0          # pc = 0xAC, phase 0 means the RGB color is on
blink_wait:
    lw x30, 0(x24)           # pc = 0xB0, sample millis
    sub x30, x30, x26        # pc = 0xB4, elapsed milliseconds
    addi x31, x0, 100        # pc = 0xB8
    bltu x30, x31, blink_wait # pc = 0xBC
    addi x26, x26, 100       # pc = 0xC0, advance the deadline
    beq x23, x0, blink_off   # pc = 0xC4
    andi x29, x27, 255       # pc = 0xC8
    addi x30, x0, 192        # pc = 0xCC
    beq x29, x30, blink_red  # pc = 0xD0, blue wraps to red
    srli x27, x27, 8         # pc = 0xD4, red -> green -> blue
    jal x0, blink_on_store   # pc = 0xD8
blink_red:
    slli x27, x27, 16        # pc = 0xDC
blink_on_store:
    addi x23, x0, 0          # pc = 0xE0
    or x29, x27, x28         # pc = 0xE4
    sw x29, 0(x25)            # pc = 0xE8
    jal x0, blink_wait       # pc = 0xEC
blink_off:
    addi x23, x0, 1          # pc = 0xF0
    sw x0, 0(x25)             # pc = 0xF4
    jal x0, blink_wait       # pc = 0xF8
