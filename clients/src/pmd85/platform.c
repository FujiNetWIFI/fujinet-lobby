#ifdef __PMD85__

#include <stdlib.h>
#include <conio.h>

unsigned char readJoystick(void)
{
  return 0;
}

void initialize(void)
{
  clrscr();
}

// No vsync to wait for: about a frame
void waitvsync(void)
{
  msleep(20);
}

/// @brief Restart through the monitor, which starts the image in the ROM module slot
void reboot(void)
{
#asm
    jp      0x8000
#endasm
}

#endif /* __PMD85__ */
