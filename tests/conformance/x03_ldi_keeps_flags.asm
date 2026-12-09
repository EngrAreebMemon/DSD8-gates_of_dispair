; x03_ldi_keeps_flags.asm -- LDI must not change Z N C V
        LDI  R1, 0x80
        LDI  R2, 0x80
        ADD  R3, R1, R2      ; 0x80+0x80 = 0x00: Z=1 C=1 V=1
        LDI  R4, 0x7F        ; flags unchanged
        LDI  R5, 0x00        ; flags unchanged (Z stays from the ADD)
        BEQ  OK
        LDI  R6, 0xEE        ; not reached
OK:     HLT
