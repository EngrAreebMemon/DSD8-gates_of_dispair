; x07_ld_keeps_flags.asm -- LD and ST do not change the flags
        LDI  R1, 0x10
        LDI  R2, 0x00
        ST   [R1], R2
        LDI  R3, 0x01
        SUB  R4, R3, R3      ; Z=1
        LD   R5, [R1]        ; loads 0x00, flags still from SUB
        ST   [R1], R3
        LD   R6, [R1]        ; loads 0x01, flags unchanged
        BEQ  OK
OK:     HLT
