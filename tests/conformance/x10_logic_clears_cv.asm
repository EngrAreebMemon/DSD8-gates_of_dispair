; x10_logic_clears_cv.asm -- AND/OR/XOR set Z and N and clear C and V
        LDI  R1, 0x80
        ADD  R2, R1, R1      ; C=1 V=1
        LDI  R3, 0xF0
        AND  R4, R3, R1      ; 0x80: N=1, C=V=0
        ADD  R2, R1, R1      ; C=1 V=1 again
        OR   R5, R3, R1      ; 0xF0
        XOR  R6, R3, R3      ; 0x00: Z=1
        HLT
