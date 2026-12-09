; x22_asr.asm -- arithmetic shift right built from SHR (logical) + sign refill
        LDI  R1, 0xF0        ; -16
        LDI  R2, 0x80
        AND  R3, R1, R2      ; sign bit
        SHR  R4, R1          ; 0x78 (logical)
        OR   R4, R4, R3      ; 0xF8 = -8
        HLT
