; net.inc -- lobby fetches over the network device (71H), the reply left in
; the cart's window. The transactions are ../nes/netraw.c's: OPEN with two
; parameters, STATUS with two zeros, READ with one 16-bit length.

FN_DEV_NET      EQU     71H
FN_RXLEN        EQU     0FC04H          ; 16-bit LE
NET_QUANTA      EQU     110             ; past the cart's 90 s and its 3 s
                                        ; wait for the link
NET_GET         EQU     0CH             ; OPEN: HTTP GET
NET_OK          EQU     1               ; STATUS errors
NET_EOF         EQU     136
NET_NOT_FOUND   EQU     170             ; HTTP 404: an empty list

NET_LIST        EQU     0               ; net_open: a page of the list
NET_JOIN        EQU     1               ; or table_id's urls

; tx_num: A in decimal onto the TX stream.
tx_num: CALL    u8_str
        JP      CTXSTR

; tx_slash_num: '/' and A.
tx_slash_num:
        PUSH    AF
        LD      A,'/'
        CALL    FNTXBYT
        POP     AF
        JR      tx_num

; net_open: ask the lobby for A (NET_LIST: the page `pageno` of the games,
; or of game_type's tables while in_game) and wait for the reply to settle.
; Carry set on failure; then net_fault is zero if the lobby answered that
; there is nothing (a 404), else net_err is the code to show. Close it
; either way.
net_open:
        LD      (net_what),A
        XOR     A
        LD      (net_fault),A
        LD      (net_err),A
        LD      A,FN_DEV_NET
        LD      E,'O'
        LD      L,2
        CALL    FNBEGIN
        LD      A,NET_GET
        CALL    FNPARB
        XOR     A
        CALL    FNPARB
        LD      HL,str_url_main
        LD      A,(qa_mode)
        OR      A
        JR      Z,no_url
        LD      HL,str_url_qa
no_url: CALL    CTXSTR
        LD      A,(in_game)
        OR      A
        JR      Z,no_query
        LD      A,(game_type)
        CALL    tx_slash_num
        LD      A,(net_what)
        OR      A
        JR      Z,no_query
        LD      A,(table_id)
        CALL    tx_slash_num
no_query:
        LD      HL,str_url_query
        CALL    CTXSTR
        LD      A,(net_what)
        OR      A
        JR      NZ,no_send
        LD      HL,str_url_page
        CALL    CTXSTR
        LD      A,(pageno)              ; at most 255 entries: 32 pages
        ADD     A,A
        ADD     A,A
        ADD     A,A
        CALL    tx_num
no_send:
        LD      B,NET_QUANTA
        CALL    CGO_B
        JR      C,net_fail
        LD      HL,0                    ; until the count holds still: a cold
        LD      (net_prev),HL           ; fetch trickles in
        LD      B,20
no_settle:
        LD      A,1
        CALL    in_wait
        PUSH    BC
        CALL    net_status
        POP     BC
        RET     C
        LD      A,H
        OR      L
        JR      Z,no_again
        LD      DE,(net_prev)
        OR      A
        SBC     HL,DE
        RET     Z
        ADD     HL,DE
no_again:
        LD      (net_prev),HL
        DJNZ    no_settle
        OR      A
        RET

; net_fail: note error A (0: a NAK) as a fault. Returns carry set.
net_fail:
        OR      A
        JR      NZ,nf_code
        LD      A,(FN_REPLYCMD)
nf_code:
        LD      (net_err),A
        LD      A,1
        LD      (net_fault),A
        SCF
        RET

; net_status: HL = the bytes waiting. Carry set on an error, noted as
; net_open says: an HTTP error has a readable body too, so the count alone
; can't tell.
net_status:
        LD      A,FN_DEV_NET
        LD      E,'S'
        LD      L,2
        CALL    FNBEGIN
        XOR     A
        CALL    FNPARB
        XOR     A
        CALL    FNPARB
        LD      B,NET_QUANTA
        CALL    CGO_B
        LD      HL,0
        JR      C,net_fail
        LD      HL,(FN_REPLY)
        LD      A,(FN_REPLY+3)
        CP      NET_OK
        RET     Z
        CP      NET_NOT_FOUND
        JR      NZ,net_fail
        SCF
        RET

; net_read: HL bytes, once they have arrived (a second at most). HL = the
; count read, 0 on failure.
net_read:
        LD      B,60
nr_wait:
        PUSH    BC
        PUSH    HL
        CALL    net_status
        POP     DE                      ; DE = wanted
        POP     BC
        EX      DE,HL
        JR      C,nr_read               ; no use waiting
        EX      DE,HL
        SBC     HL,DE
        EX      DE,HL
        JR      NC,nr_read
        LD      A,1
        CALL    in_wait
        DJNZ    nr_wait
nr_read:
        PUSH    HL
        LD      A,FN_DEV_NET
        LD      E,'R'
        LD      L,1
        CALL    FNBEGIN
        POP     HL
        CALL    FNPARW
        LD      B,NET_QUANTA
        CALL    CGO_B
        LD      HL,0
        RET     C
        LD      HL,(FN_RXLEN)
        RET

; net_close: best effort; net_fault and net_err stay as they were.
net_close:
        LD      A,FN_DEV_NET
        LD      E,'C'
        LD      L,0
        CALL    FNBEGIN
        LD      B,NET_QUANTA
        JP      CGO_B
