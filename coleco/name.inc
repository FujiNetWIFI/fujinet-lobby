; name.inc -- the player's name: appkey 0, which every FujiNet client
; shares. 2 to 8 capitals or digits.

; name_valid: capitals made of the small letters in the string HL. Carry
; clear if it will do as a name.
name_valid:
        CALL    str_len
        LD      A,B
        CP      2
        RET     C
        CP      USER_MAX+1
        CCF
        RET     C
nv_char:
        LD      A,(HL)
        CP      'a'
        JR      C,nv_digit
        CP      'z'+1
        CCF
        RET     C
        SUB     20H
        LD      (HL),A
nv_digit:
        CP      '0'
        RET     C
        CP      '9'+1
        JR      C,nv_next
        CP      'A'
        RET     C
        CP      'Z'+1
        CCF
        RET     C
nv_next:
        INC     HL
        DJNZ    nv_char
        OR      A
        RET

; name_resolve: `username` from the appkey, or from the keyboard if it has
; none that will do.
name_resolve:
        LD      HL,str_t_lobby
        CALL    draw_frame
        LD      HL,str_reading_name
        CALL    status_now
        XOR     A
        LD      C,A
        CALL    key_open
        JR      NC,nm_read
        XOR     A                       ; once more, for a cold start
        LD      C,A
        CALL    key_open
        JR      C,name_edit
nm_read:
        CALL    key_read
        JR      C,nm_close
        LD      HL,(FN_REPLY)
        LD      A,H
        OR      A
        LD      A,USER_MAX
        JR      NZ,nm_len
        CP      L
        JR      C,nm_len
        LD      A,L
nm_len: OR      A
        JR      Z,nm_close
        LD      C,A
        LD      B,0
        LD      HL,FN_REPLY+2
        LD      DE,username
        LDIR
        XOR     A
        LD      (DE),A
nm_close:
        CALL    key_close
        LD      HL,username
        CALL    name_valid
        RET     NC
        XOR     A
        LD      (username),A

; name_edit: the keyboard over the name, until what it ends with will do.
; Escaping it keeps the old one.
name_edit:
        LD      HL,username
        LD      DE,fn_entry
        CALL    str_copy
ne_again:
        LD      HL,str_t_name
        LD      DE,str_input_name
        LD      A,USER_MAX
        CALL    fn_edit
        JR      C,ne_keep
        LD      HL,fn_entry
        CALL    name_valid
        JR      C,ne_again
        LD      HL,fn_entry
        LD      DE,username
        CALL    str_copy
        LD      HL,str_saving
        CALL    status_now
        XOR     A
        LD      C,1
        CALL    key_open
        RET     C
        LD      HL,username
        CALL    key_write
        JP      key_close
ne_keep:
        LD      A,(username)
        OR      A
        RET     NZ
        LD      HL,str_no_name          ; something to draw
        LD      DE,username
        JP      str_copy
