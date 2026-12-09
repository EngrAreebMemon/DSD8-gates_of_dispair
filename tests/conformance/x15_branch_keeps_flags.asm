; x15_branch_keeps_flags.asm -- branches (taken or not) leave the flags alone
        LDI  R1, 0x00
        CMP  R1, R1          ; Z=1 C=1
        BNE  NEXT            ; not taken
NEXT:   BEQ  T               ; taken, flags still Z=1
        HLT
T:      BCS  END             ; C still 1
        HLT
END:    HLT
