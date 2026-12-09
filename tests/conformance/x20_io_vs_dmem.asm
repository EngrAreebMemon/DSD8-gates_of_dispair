; x20_io_vs_dmem.asm -- port 0x02 and DMEM[0x02] are different places
        LDI  R1, 0x02
        LDI  R2, 0x77
        ST   [R1], R2        ; DMEM[2] = 0x77
        LDI  R3, 0x11
        OUT  0x02, R3        ; LEDs = 0x11
        LD   R4, [R1]        ; still 0x77
        HLT
