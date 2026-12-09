; x17_signed_compare.asm -- signed less-than from N xor V
; -100 < 50 is true, but the unsigned compare says 0x9C > 0x32.
        LDI  R1, 0x9C        ; -100
        LDI  R2, 0x32        ; 50
        CMP  R1, R2          ; 0x9C - 0x32 = 0x6A: N=0 V=1 -> N xor V = 1
        BVS  OVF
        BMI  LESS
        JMP  GE
OVF:    BPL  LESS            ; V=1 and N=0: signed less-than
GE:     LDI  R3, 0x00
        HLT
LESS:   LDI  R3, 0x01
        HLT
