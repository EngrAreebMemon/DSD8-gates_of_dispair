; x02_mov_nop.asm -- MOV (OR Rd,Rs,Rs) copies a value along a chain; NOP
; retires without writing a register, memory or flags
        LDI  R1, 0x5A
        NOP
        MOV  R2, R1
        NOP
        MOV  R3, R2
        MOV  R4, R3
        NOP
        HLT
