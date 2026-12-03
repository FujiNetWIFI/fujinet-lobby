#ifndef _JOYSTICK_H
#define _JOYSTICK_H

#ifdef __PMD85__

// No joystick, keyboard only
#define JOY_UP(v)    (0)
#define JOY_DOWN(v)  (0)
#define JOY_LEFT(v)  (0)
#define JOY_RIGHT(v) (0)
#define JOY_BTN_1(v) (0)
#define JOY_BTN_2(v) (0)

#endif /* __PMD85__ */

#endif
