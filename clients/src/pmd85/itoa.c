#ifdef __PMD85__

#include <string.h>

/* z88dk's itoa() is broken on the 8080: the digits come out reversed and the
   stack gets corrupted (seen with z88dk-ticks -m8080). This one builds the
   digits from the end of a buffer, so nothing needs reversing. */
char *pmd85_itoa(int num, char *s, int radix)
{
  static char tmp[17];
  static char *t, *d;
  static unsigned int u;

  t = tmp + sizeof(tmp) - 1;
  *t = 0;
  d = s;

  if (num < 0 && radix == 10) {
    *d++ = '-';
    u = -(unsigned int)num;
  } else {
    u = (unsigned int)num;
  }

  do {
    *--t = "0123456789abcdefghijklmnopqrstuvwxyz"[u % radix];
    u /= radix;
  } while (u);

  strcpy(d, t);
  return s;
}

#endif /* __PMD85__ */
