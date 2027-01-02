; join.inc -- join a table: boot its game client.
;
; ../nes/st_boot.c's order. The LAST host slot is claimed and always
; written afresh: the others hold whatever earlier clients left. The
; table's server goes to the game through appkey[game_type], and the image
; is mounted and booted by boot.inc.

LOBBY_SLOT      EQU     HOST_SLOTS-1

; table_join: the table whose id is A. Comes back only on failure, with the
; reason on message line 1 and the list as it was.
table_join:
        LD      (table_id),A
        LD      A,SND_OK
        CALL    snd_play
        CALL    tj_go
        JP      list_legend

tj_go:  LD      HL,str_get_table
        CALL    status_now
        LD      A,NET_JOIN
        CALL    net_open
        JR      C,tj_none
        LD      HL,JOIN_SIZE
        CALL    net_read
        LD      DE,JOIN_SIZE
        OR      A
        SBC     HL,DE
        JR      C,tj_none
        LD      HL,FN_REPLY
        LD      DE,server_url           ; client_url follows it
        LD      BC,JOIN_SIZE
        LDIR
        XOR     A
        LD      (server_url+URL_FIELD-1),A
        LD      (client_url+URL_FIELD-1),A
        CALL    net_close
        JR      tj_split
tj_none:
        CALL    net_close
        LD      A,(net_fault)
        OR      A
        JP      NZ,lobby_down
        LD      HL,str_table_gone
        JP      say_error

; The client url is "tnfs://host/path"; the scheme may be missing.
tj_split:
        LD      HL,client_url
tj_scan:
        LD      A,(HL)
        OR      A
        JR      Z,tj_bare
        INC     HL
        CP      ':'
        JR      NZ,tj_scan
        LD      A,(HL)
        CP      '/'
        JR      NZ,tj_scan
        INC     HL
        LD      A,(HL)
        CP      '/'
        JR      NZ,tj_scan
        INC     HL
        JR      tj_host
tj_bare:
        LD      HL,client_url
tj_host:
        LD      (host_ptr),HL
        LD      B,0                     ; B = the host's length
tj_path:
        LD      A,(HL)
        OR      A
        JR      Z,tj_bad
        CP      '/'
        JR      Z,tj_found
        INC     HL
        INC     B
        JR      tj_path
tj_bad: LD      HL,str_bad_url
        JP      say_error
tj_found:
        LD      A,B
        OR      A
        JR      Z,tj_bad
        CP      HOST_STRIDE
        JR      NC,tj_bad
        LD      (path_ptr),HL
        LD      (HL),0                  ; end the host there for now

        LD      HL,str_setting_host
        CALL    status_now
        LD      A,LOBBY_SLOT
        LD      HL,(host_ptr)
        CALL    cmd_write_host
        LD      HL,str_ewrite
        JP      C,fail_code
        LD      HL,(path_ptr)
        LD      (HL),'/'
        LD      HL,str_mounting_host
        CALL    status_now
        LD      A,LOBBY_SLOT
        CALL    cmd_mount_host
        LD      HL,str_ehost
        JP      C,fail_code

        LD      A,(game_type)           ; where the game finds its server.
        LD      C,1                     ; If this fails it still boots
        CALL    key_open
        JR      C,tj_boot
        LD      HL,server_url
        CALL    key_write
        CALL    key_close
tj_boot:
        LD      HL,(path_ptr)
        CALL    boot_begin
        LD      A,LOBBY_SLOT
        LD      HL,(path_ptr)
        CALL    cmd_path_fixed
        JP      NC,boot_mount_swap
        PUSH    AF
        CALL    boot_cancel
        POP     AF
        LD      HL,str_epath
        JP      fail_code
