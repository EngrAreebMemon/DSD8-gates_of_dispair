; reset_halt.asm -- program for tb_reset_halt.v (fixes R4, R5)
; Run 1 stores 0x77 at DMEM[0x40]; after a reset, run 2 must read 0x00 there.
        LDI  R1, 0x40
        LD   R2, [R1]        ; 0x00 on every run (memory cleared by reset)
        LDI  R3, 0x77
        ST   [R1], R3
        LD   R4, [R1]        ; 0x77
        HLT                  ; address 5: the PC must stay here while halted
