; timing_demo.asm -- the program behind the README timing diagrams, the
; GTKWave view (sim/dsd8_timing.gtkw) and the clock-cycle animation.
; One instruction of every class, plus a slow I/O device (SLOW_ECHO).
        LDI  R1, 5           ; 000
        LDI  R2, 5           ; 001
        ADD  R3, R1, R2      ; 002  R3 = 0x0A
        CMP  R1, R2          ; 003  Z = 1
        BEQ  T1              ; 004  taken (Z = 1)
        NOP                  ; 005  skipped
T1:     BNE  T1              ; 006  not taken (Z = 1)
        LDI  R4, 0x20        ; 007
        ST   [R4], R3        ; 008  DMEM[0x20] = 0x0A
        LD   R5, [R4]        ; 009  R5 = 0x0A
        OUT  0x40, R5        ; 00A  SLOW_ECHO: waits 0-7 cycles
        IN   R6, 0x40        ; 00B  R6 = 0x0A after the wait
        JMP  END             ; 00C
        NOP                  ; 00D  skipped
END:    HLT                  ; 00E  PC stays at 00E
