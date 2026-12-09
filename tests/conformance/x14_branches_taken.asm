; x14_branches_taken.asm -- each of the 8 conditions, taken and not taken.
; R7 counts the taken branches; a not-taken branch falls into an LDI marker.
        LDI  R7, 0
        LDI  R6, 1
        LDI  R1, 0x00
        LDI  R2, 0x00
        CMP  R1, R2          ; Z=1 N=0 C=1 V=0
        BEQ  T1
        LDI  R5, 0xE1
T1:     ADD  R7, R7, R6
        CMP  R1, R2
        BNE  BAD
        BCS  T2
        LDI  R5, 0xE2
T2:     ADD  R7, R7, R6
        CMP  R1, R2
        BCC  BAD
        BPL  T3
        LDI  R5, 0xE3
T3:     ADD  R7, R7, R6
        CMP  R1, R2
        BMI  BAD
        BVC  T4
        LDI  R5, 0xE4
T4:     BVS  BAD
        LDI  R1, 0x80
        LDI  R2, 0x01
        CMP  R1, R2          ; 0x80-0x01 = 0x7F: Z=0 N=0 C=1 V=1
        BVS  T5
        LDI  R5, 0xE5
T5:     LDI  R1, 0x01
        LDI  R2, 0x02
        CMP  R1, R2          ; 0xFF: Z=0 N=1 C=0 V=0
        BMI  T6
        LDI  R5, 0xE6
T6:     BCC  T7
        LDI  R5, 0xE7
T7:     BNE  T8
        LDI  R5, 0xE8
T8:     ADD  R7, R7, R6
        OUT  0x02, R7
        HLT
BAD:    LDI  R5, 0xBA
        HLT
