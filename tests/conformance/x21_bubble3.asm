; x21_bubble3.asm -- bubble sort of 3 bytes in data memory (ascending)
        LDI  R1, 0x30
        LDI  R2, 0x09
        ST   [R1], R2
        LDI  R1, 0x31
        LDI  R2, 0x03
        ST   [R1], R2
        LDI  R1, 0x32
        LDI  R2, 0x05
        ST   [R1], R2
        LDI  R6, 1
        LDI  R7, 2           ; passes
PASS:   LDI  R1, 0x30
        LDI  R5, 2           ; compares per pass
CMPL:   ADD  R2, R1, R6
        LD   R3, [R1]
        LD   R4, [R2]
        CMP  R4, R3          ; C=1: [i+1] >= [i], already in order
        BCS  NOSW
        ST   [R1], R4
        ST   [R2], R3
NOSW:   MOV  R1, R2
        SUB  R5, R5, R6
        BNE  CMPL
        SUB  R7, R7, R6
        BNE  PASS
        HLT
