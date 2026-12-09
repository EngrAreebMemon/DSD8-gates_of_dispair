; top_test.asm -- program for tb_dsd8_top.v (board tops, fixes R2, R3)
; switch 0 = 1: send 'A' on the UART and show the byte received back (the
;               bench loops uart_tx to uart_rx on dsd8_top_uart);
; switch 0 = 0: no UART (dsd8_top), show 0x3C.
; The seven-segment display shows 5A in both cases.
        LDI  R1, 0x03
        OUT  0x11, R1        ; enable digits 0 and 1
        LDI  R1, 0x5A
        OUT  0x10, R1        ; 7-seg value 0x5A
        OUT  0x40, R1        ; SLOW_ECHO round trip
        IN   R6, 0x40
        CMP  R6, R1
        BNE  FAIL
        IN   R6, 0x00        ; switches
        LDI  R7, 1
        AND  R6, R6, R7
        BEQ  NOUART
        LDI  R2, 0x41
        OUT  0x20, R2        ; UART TX 'A'
        LDI  R5, 0x02
WAIT:   IN   R3, 0x22        ; UART status
        AND  R3, R3, R5      ; rx_valid ?
        BEQ  WAIT
        IN   R4, 0x21        ; received byte
        OUT  0x02, R4
        HLT
NOUART: LDI  R4, 0x3C
        OUT  0x02, R4
        HLT
FAIL:   LDI  R4, 0xEE
        OUT  0x02, R4
        HLT
