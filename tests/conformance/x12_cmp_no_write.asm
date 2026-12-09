; x12_cmp_no_write.asm -- CMP sets flags like SUB but writes no register
        LDI  R1, 0x10
        LDI  R2, 0x20
        CMP  R1, R2          ; borrow: C=0 N=1
        CMP  R2, R1          ; C=1
        CMP  R1, R1          ; Z=1
        LDI  R3, 0x01
        HLT
