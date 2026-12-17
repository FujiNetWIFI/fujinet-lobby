;=====================================================================
; LOBBYCART.ASM -- the lobby as a 16K Interface 2 cartridge, which the
; card serves in place of the Spectrum's ROM. It unpacks the lobby to
; 8000h and runs it there, as the card's ROM does for CONFIG.
;
; The lobby's first FujiNet call puts the card's mailbox over
; 2000h-2FFFh for good, so after the unpack nothing may need the
; cartridge above 1FFFh: only the two handlers below stay in use.
; Needs 48K: on a 16K Spectrum the border turns red and it stops.
;
; lobby.zx0 is the lobby's 8000h binary packed by z88dk-zx0, made by
; clients/Makefile's zxspectrum/executable-post.
;=====================================================================

PROGRAM EQU     8000h
STACK   EQU     0FF58h          ; the lobby's REGISTER_SP

        ORG     0000h
        DI
        JP      START
        DEFS    0038h-ASMPC,0FFh
        EI                      ; the frame interrupt: the lobby HALTs on it
        RET
        DEFS    0066h-ASMPC,0FFh
        RETN                    ; the card's button

START:  LD      SP,STACK
        LD      HL,PROGRAM      ; RAM at 8000h, or a 16K Spectrum
        LD      A,55h
        LD      (HL),A
        CP      (HL)
        JR      NZ,SMALL
        CPL
        LD      (HL),A
        CP      (HL)
        JR      NZ,SMALL
        XOR     A
        OUT     (0FEh),A        ; black border
        LD      HL,4000h        ; zero the screen and RAM up to the stack:
        LD      DE,4001h        ; black, and the lobby's BSS clear
        LD      BC,STACK-4001h
        LD      (HL),A
        LDIR
        LD      HL,PACKED
        LD      DE,PROGRAM
        CALL    dzx0_standard
        IM      1
        EI
        JP      PROGRAM

SMALL:  LD      A,2
        OUT     (0FEh),A        ; red border
        DI
        HALT

        INCLUDE "dzx0_standard.asm"

PACKED: BINARY  "lobby.zx0"
