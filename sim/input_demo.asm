; input_demo.asm -- how input reaches DSD-8 at run time (video demo)
; Reads the slide switches (port 0x00) and the push buttons (port 0x01) with
; IN, adds them, and shows the sum on the LEDs (0x02) and in hexadecimal on
; the seven-segment display (0x10/0x11). Runs forever, so changing a switch
; changes the output within a few clock cycles.
        LDI  R4, 0x03
        OUT  0x11, R4        ; enable 7-seg digits 0 and 1
LOOP:   IN   R1, 0x00        ; R1 <- switches
        IN   R2, 0x01        ; R2 <- buttons
        ADD  R3, R1, R2
        OUT  0x02, R3        ; LEDs
        OUT  0x10, R3        ; 7-seg shows R3 in hex
        JMP  LOOP
