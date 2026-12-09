; x09_sub_borrow.asm -- SUB: {C,result} = a + ~b + 1, so C=1 means NO borrow
        LDI  R1, 0x05
        LDI  R2, 0x03
        SUB  R3, R1, R2      ; 0x02: C=1 (5 >= 3, no borrow)
        SUB  R4, R2, R1      ; 0xFE: C=0 (borrow), N=1
        SUB  R5, R1, R1      ; 0x00: Z=1 C=1
        LDI  R1, 0x80
        LDI  R2, 0x01
        SUB  R6, R1, R2      ; 0x7F: V=1 (-128 - 1 overflows)
        HLT
