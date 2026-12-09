; x01_ldi_all_regs.asm -- LDI writes every register, including R0 (all GP)
        LDI  R0, 0x00
        LDI  R1, 0x11
        LDI  R2, 0x22
        LDI  R3, 0x33
        LDI  R4, 0x44
        LDI  R5, 0x80
        LDI  R6, 0xFE
        LDI  R7, 0xFF
        HLT
