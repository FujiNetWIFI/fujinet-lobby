; strings.inc -- every word the lobby says. Lines in the message window
; hold 30 characters, 26 before an error's hex code.

        INCLUDE "url.inc"               ; generated: str_url_main, str_url_qa
str_url_query:          DB      "?bin=1&platform=coleco",0
str_url_page:           DB      "&pagesize=9&offset=",0

str_no_cart:            DB      "NO FUJINET CART",0
str_for_coleco:         DB      "COLECOVISION GAME LOBBY",0
str_press_fire:         DB      "PRESS FIRE",0

; legends: the left button, the right button, * the menu
str_leg_games:          DB      "L OPEN  R NAME  <> PAGE  *MENU",0
str_leg_tables:         DB      "L JOIN  R BACK  <> PAGE  *MENU",0
str_leg_edit:           DB      "L TYPE  R RUB  * END",0

; titles and menu items
str_t_lobby:            DB      "FUJINET LOBBY",0
str_t_qa:               DB      "QA LOBBY",0
str_t_name:             DB      "YOUR NAME",0
str_m_reload:           DB      "RELOAD",0
str_m_name:             DB      "CHANGE NAME",0
str_m_qa                EQU     str_t_qa
str_m_main:             DB      "MAIN LOBBY",0

; prompts and results
str_reading_name:       DB      "READING YOUR NAME...",0
str_input_name:         DB      "2 TO 8 LETTERS OR DIGITS.",0
str_no_name:            DB      "COLECO",0
str_saving:             DB      "SAVING...",0
str_get_games:          DB      "GETTING GAMES...",0
str_get_tables:         DB      "GETTING TABLES...",0
str_get_table:          DB      "GETTING THE TABLE...",0
str_select_game:        DB      "SELECT A GAME.",0
str_select_table:       DB      "SELECT A TABLE.",0
str_no_games:           DB      "(NO GAMES ONLINE)",0
str_no_tables:          DB      "(NO TABLES)",0
str_reload_hint:        DB      "PRESS # TO RELOAD.",0
str_unreachable:        DB      "CANNOT REACH THE LOBBY.",0
str_table_gone:         DB      "THAT TABLE IS GONE.",0
str_bad_url:            DB      "THE GAME'S ADDRESS IS BAD.",0
str_setting_host:       DB      "SETTING HOST...",0
str_mounting_host:      DB      "MOUNTING HOST...",0
str_please_wait2:       DB      "PLEASE WAIT.",0
str_not_rom:            DB      "NOT A CARTRIDGE IMAGE.",0

; the progress window's phase words, padded so each covers the last
str_mounting:           DB      "MOUNTING",0
str_loading:            DB      "LOADING ",0
str_ready:              DB      "READY   ",0
str_k_of:               DB      "K OF ",0

; the keyboard's actions
str_a_case:             DB      "CASE",0
str_a_spc:              DB      "SPC",0
str_a_rub:              DB      "RUB",0
str_a_end:              DB      "END",0
str_a_esc:              DB      "ESC",0

; errors, shown with the code beside them
str_ehost:              DB      "EHOST",0
str_ewrite:             DB      "EWRITE",0
str_epath:              DB      "EPATH",0
str_emount:             DB      "EMOUNT",0
str_etimeout:           DB      "ETIMEOUT",0
str_eload:              DB      "ELOAD",0
str_eload_big:          DB      "ELOAD: TOO BIG",0
str_eload_short:        DB      "ELOAD: TRUNCATED",0
str_eload_map:          DB      "ELOAD: NO MAPPER",0
str_eload_busy:         DB      "ELOAD: CART BUSY",0
