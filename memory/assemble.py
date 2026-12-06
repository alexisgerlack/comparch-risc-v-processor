#!/usr/bin/env python3
"""Minimal RV32I assembler for exactly the instructions this toy
processor's controller_fsm/alu_decoder support. Just enough to hand-encode
the color-cycling LED program without hand bit-bashing each word."""

import sys, re

REGS = {f"x{i}": i for i in range(32)}

def reg(s):
    s = s.strip()
    if s not in REGS:
        raise ValueError(f"bad reg {s!r}")
    return REGS[s]

def simm(v, bits):
    v = int(v)
    lo, hi = -(1 << (bits - 1)), (1 << (bits - 1)) - 1
    if not (lo <= v <= hi):
        raise ValueError(f"imm {v} out of range for {bits} bits")
    return v & ((1 << bits) - 1)

OPIMM, LOAD, STORE, BRANCH, JAL, JALR, LUI, AUIPC, OP = \
    0x13, 0x03, 0x23, 0x63, 0x6F, 0x67, 0x37, 0x17, 0x33

def itype(imm, rs1, funct3, rd, opcode):
    return ((simm(imm, 12) << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode) & 0xFFFFFFFF

def rtype(funct7, rs2, rs1, funct3, rd, opcode):
    return ((funct7 << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode) & 0xFFFFFFFF

def stype(imm, rs2, rs1, funct3, opcode):
    imm = simm(imm, 12)
    return (((imm >> 5) << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | ((imm & 0x1F) << 7) | opcode) & 0xFFFFFFFF

def btype(imm, rs2, rs1, funct3, opcode):
    # imm is a byte offset, must be even; encode as the 13-bit signed field
    assert imm % 2 == 0
    imm13 = simm(imm, 13)
    bit12 = (imm13 >> 12) & 1
    bits10_5 = (imm13 >> 5) & 0x3F
    bits4_1 = (imm13 >> 1) & 0xF
    bit11 = (imm13 >> 11) & 1
    return ((bit12 << 31) | (bits10_5 << 25) | (rs2 << 20) | (rs1 << 15) |
            (funct3 << 12) | (bits4_1 << 8) | (bit11 << 7) | opcode) & 0xFFFFFFFF

def utype(imm20, rd, opcode):
    if not (0 <= imm20 <= 0xFFFFF):
        raise ValueError(f"imm {imm20} out of range for 20-bit U-type field")
    return ((imm20 << 12) | (rd << 7) | opcode) & 0xFFFFFFFF

def jtype(imm, rd, opcode):
    assert imm % 2 == 0
    imm21 = simm(imm, 21)
    bit20 = (imm21 >> 20) & 1
    bits10_1 = (imm21 >> 1) & 0x3FF
    bit11 = (imm21 >> 11) & 1
    bits19_12 = (imm21 >> 12) & 0xFF
    return ((bit20 << 31) | (bits10_1 << 21) | (bit11 << 20) | (bits19_12 << 12) |
            (rd << 7) | opcode) & 0xFFFFFFFF

FUNCT3_BR = {"beq": 0, "bne": 1, "blt": 4, "bge": 5, "bltu": 6, "bgeu": 7}
FUNCT3_LD = {"lb": 0, "lh": 1, "lw": 2, "lbu": 4, "lhu": 5}
FUNCT3_ST = {"sb": 0, "sh": 1, "sw": 2}

def assemble(lines, base_addr):
    # pass 1: strip comments/blank lines, record label -> word index
    insns = []
    labels = {}
    for raw in lines:
        line = raw.split('#', 1)[0].strip()
        if not line:
            continue
        if line.endswith(':'):
            labels[line[:-1]] = len(insns)
            continue
        m = re.match(r'^(\w+):\s*(.*)$', line)
        if m and m.group(2):
            labels[m.group(1)] = len(insns)
            line = m.group(2)
        elif m:
            labels[m.group(1)] = len(insns)
            continue
        insns.append(line)

    words = []
    for idx, line in enumerate(insns):
        mnem, _, rest = line.partition(' ')
        args = [a.strip() for a in rest.split(',')] if rest else []
        mnem = mnem.lower()

        def mem_operand(s):
            m = re.match(r'^(-?\d+)\((x\d+)\)$', s.strip())
            return int(m.group(1)), reg(m.group(2))

        def target(label_or_num):
            if label_or_num in labels:
                return (labels[label_or_num] - idx) * 4
            return int(label_or_num)

        if mnem == 'addi':
            w = itype(target(args[2]) if args[2] in labels else int(args[2]), reg(args[1]), 0, reg(args[0]), OPIMM)
        elif mnem in ('slli', 'srli', 'srai'):
            f3 = {'slli': 1, 'srli': 5, 'srai': 5}[mnem]
            shamt = int(args[2])
            imm = shamt | (0x20 << 5 if mnem == 'srai' else 0)
            w = itype(imm, reg(args[1]), f3, reg(args[0]), OPIMM)
        elif mnem == 'lw' or mnem == 'lb' or mnem == 'lh' or mnem == 'lbu' or mnem == 'lhu':
            off, base = mem_operand(args[1])
            w = itype(off, base, FUNCT3_LD[mnem], reg(args[0]), LOAD)
        elif mnem in ('sw', 'sb', 'sh'):
            off, base = mem_operand(args[1])
            w = stype(off, reg(args[0]), base, FUNCT3_ST[mnem], STORE)
        elif mnem in FUNCT3_BR:
            w = btype(target(args[2]), reg(args[1]), reg(args[0]), FUNCT3_BR[mnem], BRANCH)
        elif mnem == 'jal':
            w = jtype(target(args[1]), reg(args[0]), JAL)
        elif mnem == 'lui':
            w = utype(int(args[1], 0), reg(args[0]), LUI)
        elif mnem in ('add', 'sub', 'sll', 'slt', 'sltu', 'xor', 'srl', 'sra', 'or', 'and'):
            f3 = {'add':0,'sub':0,'sll':1,'slt':2,'sltu':3,'xor':4,'srl':5,'sra':5,'or':6,'and':7}[mnem]
            f7 = 0x20 if mnem in ('sub', 'sra') else 0
            w = rtype(f7, reg(args[2]), reg(args[1]), f3, reg(args[0]), OP)
        else:
            raise ValueError(f"unsupported mnemonic {mnem!r} in line: {line!r}")
        words.append(w & 0xFFFFFFFF)
    return words, labels

if __name__ == '__main__':
    src_path, out_prefix = sys.argv[1], sys.argv[2]
    with open(src_path) as f:
        lines = f.readlines()
    words, labels = assemble(lines, 0x1000)
    for i, w in enumerate(words):
        print(f"{i:3d}  0x{0x1000+i*4:04x}  {w:08x}")
    planes = [[], [], [], []]
    for w in words:
        for p in range(4):
            planes[p].append(f"{(w >> (8*p)) & 0xFF:02x}")
    while len(planes[0]) < 1024:
        for p in range(4):
            planes[p].append("00")
    for p in range(4):
        with open(f"{out_prefix}{p}.txt", 'w') as f:
            f.write('\n'.join(planes[p]) + '\n')
    print(f"\n{len(words)} words written to {out_prefix}{{0,1,2,3}}.txt")
