; x19_slow_echo.asm -- 8 transfers to SLOW_ECHO (0-7 random wait cycles each)
        LDI  R1, 0x11
        OUT  0x40, R1
        IN   R2, 0x40
        LDI  R1, 0x22
        OUT  0x40, R1
        IN   R3, 0x40
        LDI  R1, 0x33
        OUT  0x40, R1
        IN   R4, 0x40
        LDI  R1, 0x44
        OUT  0x40, R1
        IN   R5, 0x40
        HLT
