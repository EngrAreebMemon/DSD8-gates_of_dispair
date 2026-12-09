; x16_loop256.asm -- an 8-bit counter wraps: exactly 256 iterations
        LDI  R1, 0           ; counter
        LDI  R2, 1
        LDI  R3, 0           ; iterations (wraps to 0 after 256)
LOOP:   ADD  R3, R3, R2
        SUB  R1, R1, R2      ; 0x00 - 1 = 0xFF ... back to 0 after 256
        BNE  LOOP
        HLT
