; x18_io_leds_switches.asm -- LEDs, switches, 7-seg registers, unmapped port
        LDI  R1, 0xA5
        OUT  0x02, R1        ; LEDs
        IN   R2, 0x00        ; switches (0x00 in the harness)
        IN   R3, 0x01        ; buttons
        OUT  0x10, R1        ; 7-seg value
        OUT  0x11, R1        ; 7-seg enable
        IN   R4, 0x99        ; unmapped: reads 0x00
        OUT  0x99, R1        ; unmapped: write discarded
        HLT
