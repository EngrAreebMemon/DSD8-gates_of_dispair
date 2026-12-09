; x04_same_reg_operands.asm -- rd = rs1 = rs2 reads before it writes
        LDI  R1, 0x21
        ADD  R1, R1, R1      ; 0x42
        SUB  R2, R1, R1      ; 0x00, Z=1 C=1
        XOR  R1, R1, R1      ; 0x00
        HLT
