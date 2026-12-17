; zx_io.asm -- the keyboard's rows and the frame interrupt, ZX Spectrum. The lobby is a cartridge
; in place of the Spectrum's ROM, so nothing of the ROM may be called: the keyboard is read here,
; and the cartridge's own 0038h answers the frame interrupt (src/zxspectrum/cart/lobbycart.asm).

    SECTION code_user
    PUBLIC  _con_row
    PUBLIC  _zx_halt
    PUBLIC  _waitvsync

; con_row(row), fastcall: L = a half-row's address high byte; the ULA answers every even port
_con_row:
    ld      b,l
    ld      c,0FEh
    in      a,(c)
    ld      l,a
    ld      h,0
    ret

; zx_halt(), waitvsync(): wait for the next frame. EI first: a FujiNet call may leave them off.
_zx_halt:
_waitvsync:
    ei
    halt
    ret
