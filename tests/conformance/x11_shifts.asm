; x11_shifts.asm -- SHL/SHR move the shifted-out bit into C; SHR is logical
        LDI  R1, 0x81
        SHL  R2, R1          ; 0x02, C=1
        SHR  R3, R1          ; 0x40, C=1, N=0 (zero shifted in)
        SHL  R4, R3          ; 0x80, C=0, N=1
        SHR  R5, R2          ; 0x01, C=0
        HLT
