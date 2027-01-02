; fujicmd.inc -- Fuji device (70H) commands on the mailbox transport:
; CONFIG's, less what the lobby has no use for, plus the appkeys.
;
; Every command returns carry clear on an ACK, or carry set with A = the
; transport's error (0FFH: no answer in time; 0: a NAK). The reply stays
; in FN_REPLY until the next commit repaints it.
;
; SET_DEVICE_FULLPATH carries a full 256-byte NUL-padded payload. Every
; command sends all of its parameters: a short count crashes the ESP32.

FC_CLOSE_KEY    EQU     0DBH            ; CLOSE_APPKEY
FC_OPEN_KEY     EQU     0DCH            ; OPEN_APPKEY
FC_READ_KEY     EQU     0DDH            ; READ_APPKEY
FC_WRITE_KEY    EQU     0DEH            ; WRITE_APPKEY
FC_SET_PATH     EQU     0E2H            ; SET_DEVICE_FULLPATH
FC_WHSL         EQU     0F3H            ; WRITE_HOST_SLOTS
FC_RHSL         EQU     0F4H            ; READ_HOST_SLOTS
FC_MOUNT_IMG    EQU     0F8H            ; MOUNT_IMAGE
FC_MOUNT_HOST   EQU     0F9H            ; MOUNT_HOST

CGO_QUANTA      EQU     10              ; past the cart's 5 s and its 3 s
                                        ; wait for the link

; CGO: commit and check for an ACK.
CGO:    LD      B,CGO_QUANTA
CGO_B:  CALL    FNCOMMIT
        JR      C,cgo_tmo
        OR      A
        JR      NZ,cgo_fail
        LD      A,(FN_REPLYCMD)
        CP      FN_ACK
        RET     Z
        LD      A,(FN_ERR)
cgo_fail:
        SCF
        RET
cgo_tmo:
        LD      A,0FFH
        SCF
        RET

; CDO0: command E, no parameters.
CDO0:   LD      A,FN_DEV_FUJI
        LD      L,0
        CALL    FNBEGIN
        JR      CGO

; CDO1: command E, one 1-byte parameter A.
CDO1:   PUSH    AF
        LD      A,FN_DEV_FUJI
        LD      L,1
        CALL    FNBEGIN
        POP     AF
        CALL    FNPARB
        JR      CGO

; CTXSTR: stream the string at HL, adding its length to C. Clobbers A,
; D, E, HL.
CTXSTR: LD      A,(HL)
        OR      A
        RET     Z
        CALL    FNTXBYT
        INC     HL
        INC     C
        JR      CTXSTR

; CTXFIX: stream exactly B bytes (0 = 256) from HL, zeros once a NUL is
; met. Clobbers A, B, D, E, HL.
CTXFIX: LD      A,(HL)
        OR      A
        JR      Z,ctf_zero
        CALL    FNTXBYT
        INC     HL
        DJNZ    CTXFIX
        RET
ctf_zero:
        XOR     A
        CALL    FNTXBYT
        DJNZ    ctf_zero
        RET

cmd_read_hosts:
        LD      E,FC_RHSL
        JR      CDO0

; cmd_mount_host: host slot A.
cmd_mount_host:
        LD      E,FC_MOUNT_HOST
        JR      CDO1

; cmd_write_host: host slot A named HL (RAM or ROM). Re-reads the slots
; and streams the other seven straight back out of the reply window.
cmd_write_host:
        LD      (cw_slot),A
        LD      (cw_name),HL
        CALL    cmd_read_hosts
        RET     C
        LD      A,FN_DEV_FUJI
        LD      E,FC_WHSL
        LD      L,0
        CALL    FNBEGIN
        LD      C,0                     ; C = slot
cwh_slot:
        LD      A,(cw_slot)
        CP      C
        JR      NZ,cwh_reply
        LD      HL,(cw_name)
        LD      B,HOST_STRIDE
        CALL    CTXFIX
        JR      cwh_next
cwh_reply:
        LD      A,C
        RRCA                            ; x 32
        RRCA
        RRCA
        LD      L,A
        LD      H,FN_REPLY/256
        LD      B,HOST_STRIDE
cwh_byte:
        LD      A,(HL)
        CALL    FNTXBYT
        INC     HL
        DJNZ    cwh_byte
cwh_next:
        INC     C
        LD      A,C
        CP      HOST_SLOTS
        JR      C,cwh_slot
        JP      CGO

; path_begin: SET_DEVICE_FULLPATH's head: device slot 0, host A, read.
path_begin:
        PUSH    AF
        LD      A,FN_DEV_FUJI
        LD      E,FC_SET_PATH
        LD      L,3
        CALL    FNBEGIN
        LD      A,DEVICE_SLOT
        CALL    FNPARB
        POP     AF
        CALL    FNPARB
        LD      A,MODE_READ
        JP      FNPARB

; cmd_path_fixed: the device path on host A is the string at HL.
cmd_path_fixed:
        PUSH    HL
        CALL    path_begin
        POP     HL
        LD      B,0
        CALL    CTXFIX
        JP      CGO

; mount_start: MOUNT_IMAGE into device slot 0, sent but not waited for:
; the server pushes the whole image before it ACKs. A = the SEQ to watch
; FN_ACKSEQ for. Nothing may be written to the mailbox until it arrives.
mount_start:
        LD      A,FN_DEV_FUJI
        LD      E,FC_MOUNT_IMG
        LD      L,2
        CALL    FNBEGIN
        LD      A,DEVICE_SLOT
        CALL    FNPARB
        LD      A,MODE_READ
        CALL    FNPARB
        CALL    FN_NEXTSEQ
        PUSH    AF
        LD      C,FR_SEQ
        CALL    FNREGWR
        POP     AF
        RET

; reply_ok: Z if the last reply is an ACK with no transport error.
reply_ok:
        LD      A,(FN_ERR)
        OR      A
        RET     NZ
        LD      A,(FN_REPLYCMD)
        CP      FN_ACK
        RET

; ---- appkeys: creator 1, app 1, the lobby's ------------------------------

; key_open: appkey A, mode C: 0 to read, 1 to write.
key_open:
        LD      B,A
        PUSH    BC
        LD      A,FN_DEV_FUJI
        LD      E,FC_OPEN_KEY
        LD      L,0
        CALL    FNBEGIN
        LD      A,1                     ; creator, low byte first
        CALL    FNTXBYT
        XOR     A
        CALL    FNTXBYT
        LD      A,1                     ; app
        CALL    FNTXBYT
        POP     BC
        LD      A,B
        CALL    FNTXBYT
        LD      A,C
        CALL    FNTXBYT
        XOR     A                       ; reserved, and required
        CALL    FNTXBYT
        JP      CGO

; key_read: the reply is the length, 16 bits, then the value.
key_read:
        LD      E,FC_READ_KEY
        JP      CDO0

; key_write: the string HL.
key_write:
        PUSH    HL
        LD      A,FN_DEV_FUJI
        LD      E,FC_WRITE_KEY
        LD      L,0
        CALL    FNBEGIN
        POP     HL
        CALL    CTXSTR
        JP      CGO

key_close:
        LD      E,FC_CLOSE_KEY
        JP      CDO0
