; Fast cell routines for the PMD 85, working straight on video memory instead
; of rendering glyphs in software.
;
; A cell is one byte (6 pixels + 2 colour bits) by 8 lines; lines are 64
; bytes apart. Like z88dk's generic_console_printc, even lines take
; __pmd85_attribute and odd lines __pmd85_attribute2, and the inverse flag
; (bit 7 of generic_console_flags) turns the cell solid. A reverse cell is a
; normal one with its pixel bits flipped, which is what invert relies on.

    SECTION code_user

    PUBLIC  _pmd85_fill_cells
    PUBLIC  _pmd85_invert_cells

    EXTERN  __console_x
    EXTERN  __console_y
    EXTERN  generic_console_flags
    EXTERN  generic_console_xypos
    EXTERN  __pmd85_attribute
    EXTERN  __pmd85_attribute2

    defc    COLUMNS=48
    defc    PIXELS=@00111111

; void pmd85_invert_cells(unsigned int n) __z88dk_fastcall
; Flips the pixels of n cells from the cursor, keeping their colours.
_pmd85_invert_cells:
    ld      a, 1
    jr      start

; void pmd85_fill_cells(unsigned int n) __z88dk_fastcall
; Fills n cells from the cursor with blank (or solid, when inverse).
_pmd85_fill_cells:
    xor     a

; Both clip n to the row and move the cursor past the cells.
start:
    ld      (invert), a
    ld      a, l
    or      a
    ret     z
    ld      e, a                        ; e = cells
    ld      a, (__console_y)
    ld      b, a
    ld      a, (__console_x)
    ld      c, a
    ld      a, COLUMNS
    sub     c                           ; a = cells left in the row
    ret     c
    ret     z
    cp      e
    jr      nc, fits
    ld      e, a
fits:
    ld      a, c
    add     a, e
    ld      (__console_x), a

    push    de
    call    generic_console_xypos       ; hl = address of (c, b)
    pop     de

    ld      a, (invert)
    or      a
    jr      nz, invert_lines

    ld      a, (generic_console_flags)
    rlca
    sbc     a, a
    and     PIXELS
    ld      d, a                        ; d = pixel bits: 0, or all set when inverse

    ld      c, 4                        ; 4 pairs of lines
fill_lines:
    ld      a, (__pmd85_attribute)
    or      d
    call    fill_line
    ld      a, (__pmd85_attribute2)
    or      d
    call    fill_line
    dec     c
    jr      nz, fill_lines
    ret

; Writes a to e bytes from hl, then moves hl to the same column one line down.
fill_line:
    push    hl
    ld      b, e
fill_byte:
    ld      (hl), a
    inc     hl
    djnz    fill_byte
    pop     hl
    push    bc
    ld      bc, 64
    add     hl, bc
    pop     bc
    ret

invert_lines:
    ld      c, 8
invert_line:
    push    hl
    ld      b, e
invert_byte:
    ld      a, (hl)
    xor     PIXELS
    ld      (hl), a
    inc     hl
    djnz    invert_byte
    pop     hl
    push    bc
    ld      bc, 64
    add     hl, bc
    pop     bc
    dec     c
    jr      nz, invert_line
    ret

    SECTION bss_user

invert:
    defb    0
