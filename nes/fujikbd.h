/* fujikbd.h -- the Famicom expansion-port keyboards: Nintendo's Family BASIC
 * Keyboard and the Subor keyboard. Call fuji_nes_kbd_detect() once (it says
 * which one, if any, answers); then fuji_nes_kbd_getc() once a frame returns
 * the character of a key that has just gone down, 0 if none. Letters come
 * lower case, upper case with Shift (or Caps Lock, on the Subor). The keys
 * below come as these codes; function keys and the modifiers return nothing.
 */

#ifndef FUJIKBD_H
#define FUJIKBD_H

#include <stdint.h>

#define FUJI_NES_KBD_NONE         0
#define FUJI_NES_KBD_FAMILY_BASIC 1
#define FUJI_NES_KBD_SUBOR        2

#define FUJI_NES_KEY_BS    0x08
#define FUJI_NES_KEY_TAB   0x09
#define FUJI_NES_KEY_ENTER 0x0D
#define FUJI_NES_KEY_ESC   0x1B
#define FUJI_NES_KEY_UP    ((char) 0x80)
#define FUJI_NES_KEY_DOWN  ((char) 0x81)
#define FUJI_NES_KEY_LEFT  ((char) 0x82)
#define FUJI_NES_KEY_RIGHT ((char) 0x83)
#define FUJI_NES_KEY_HOME  ((char) 0x84)

extern uint8_t fuji_nes_kbd_detect(void);
extern char fuji_nes_kbd_getc(void);

#endif /* FUJIKBD_H */
