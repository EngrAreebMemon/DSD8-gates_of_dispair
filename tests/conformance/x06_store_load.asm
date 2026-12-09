; x06_store_load.asm -- store then load at the lowest and highest address
        LDI  R1, 0x00
        LDI  R2, 0xA5
        ST   [R1], R2
        LDI  R1, 0xFF
        LDI  R3, 0x3C
        ST   [R1], R3
        LDI  R1, 0x00
        LD   R4, [R1]        ; 0xA5
        LDI  R1, 0xFF
        LD   R5, [R1]        ; 0x3C
        ST   [R1], R4        ; overwrite 0xFF with 0xA5
        LD   R6, [R1]        ; 0xA5
        LDI  R1, 0x01
        HLT
