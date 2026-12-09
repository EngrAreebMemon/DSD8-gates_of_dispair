; x13_jmp.asm -- forward and backward jumps; skipped words never retire
        LDI  R1, 0x01
        JMP  FWD
        LDI  R1, 0xEE        ; skipped
BACK:   LDI  R2, 0x02
        JMP  END
FWD:    LDI  R3, 0x03
        JMP  BACK
END:    HLT
