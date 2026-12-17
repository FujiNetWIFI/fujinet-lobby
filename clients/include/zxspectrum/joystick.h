#ifndef _JOYSTICK_H
#define _JOYSTICK_H

#ifdef __SPECTRUM__

/* Macros that evaluate the return code of readJoystick().
   readJoystick() in src/zxspectrum/platform.c translates the Kempston port's
   000FUDLR into this layout, the same one the Adam uses. */
#define JOY_UP(bits)    ((bits) & 1)
#define JOY_DOWN(bits)  ((bits) & 2)
#define JOY_LEFT(bits)  ((bits) & 4)
#define JOY_RIGHT(bits) ((bits) & 8)
#define JOY_BTN_1(bits) ((bits) & 16) /* Universally available */
#define JOY_BTN_2(bits) ((bits) & 32) /* Second button if available */

#endif /* __SPECTRUM__ */

#endif
