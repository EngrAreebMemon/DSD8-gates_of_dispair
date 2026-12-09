; x08_add_carry.asm -- ADD carry and signed overflow at the boundaries
        LDI  R1, 0x7F
        LDI  R2, 0x01
        ADD  R3, R1, R2      ; 0x80: N=1 V=1 C=0
        LDI  R1, 0xFF
        ADD  R4, R1, R2      ; 0x00: Z=1 C=1 V=0
        LDI  R1, 0x80
        ADD  R5, R1, R1      ; 0x00: Z=1 C=1 V=1
        HLT
