; x05_dmem_uninit.asm -- data memory that was never written reads 0x00
        LDI  R1, 0x00
        LD   R2, [R1]
        LDI  R1, 0x7F
        LD   R3, [R1]
        LDI  R1, 0xFF
        LD   R4, [R1]
        HLT
