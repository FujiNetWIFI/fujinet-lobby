#ifdef BUILD_MSDOS

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <process.h>
#include <i86.h>
#include <conio.h>
#include <dos.h>
#include <direct.h>
#include <fujinet-fuji.h>

#define FUJI_SIGNATURE "FUJI"

typedef struct {
    uint8_t query;
    char    signature[4];
    uint8_t unit;
} fuji_ioctl_query;

/* The FujiNet ISA card's option ROM, in place of FUJINET.SYS. Read from
   memory: asking through INT F5h would make FUJINET.SYS time out. */
static int isa_rom_present(void)
{
    static const char name[] = "FUJIROM";
    unsigned int segment = *(unsigned int far *)MK_FP(0, 0xF5 * 4 + 2);
    const char far *header = MK_FP(segment, 0x0B);
    int idx;

    if (!segment)
        return 0;
    for (idx = 0; idx < 7; idx++)
        if (header[idx] != name[idx])
            return 0;
    return 1;
}

/* The drive the ISA card's ROM gave a slot, or -1. */
static int isa_rom_slot_drive(int slot)
{
    union REGS regs;
    struct SREGS sregs;
    unsigned char reply[2];

    regs.h.al = 0xFF;           /* the ROM itself */
    regs.h.ah = 'd';
    regs.h.cl = (unsigned char)slot;
    regs.h.dl = 0x40;
    regs.h.dh = 0;
    regs.x.di = sizeof(reply);
    sregs.es = FP_SEG(reply);
    regs.x.bx = FP_OFF(reply);
    int86x(0xF5, &regs, &regs, &sregs);
    if (regs.h.al != 'C' || !reply[1])
        return -1;
    return reply[1] - 'A' + 1;
}

static int find_slot_drive(int slot)
{
    int drive;
    union REGS regs;
    struct SREGS sregs;
    fuji_ioctl_query query;

    /* No FUJINET.SYS to ask, and asking DOS reads empty drives */
    if (isa_rom_present())
        return isa_rom_slot_drive(slot);

    for (drive = 3; drive <= 26; drive++) {
        memset(&query, 0, sizeof(query));
        regs.h.ah = 0x44;
        regs.h.al = 0x04;
        regs.h.bl = (unsigned char)drive;
        regs.w.cx = sizeof(query);
        regs.x.dx = FP_OFF(&query);
        sregs.ds  = FP_SEG(&query);
        int86x(0x21, &regs, &regs, &sregs);
        if (!(regs.x.cflag & INTR_CF) &&
            memcmp(query.signature, FUJI_SIGNATURE, 4) == 0 &&
            query.unit == slot)
            return drive;
    }
    return -1;
}

void initialize(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    set_video_mode(VIDEO_MODE_40COL);
    set_screen_bg_blue();
    cursor(0);
}

void waitvsync(void)
{
    delay(17);
}

void reboot(void)
{
    int drive;
    unsigned int total;

    cursor(1);
    set_video_mode(VIDEO_MODE_80COL);
    restore_screen_bg();

    drive = find_slot_drive(0);
    if (drive < 0)
        return;

    _dos_setdrive(drive, &total);
    chdir("\\");

    spawnlp(P_OVERLAY, "COMMAND.COM", "COMMAND.COM", "/C", "AUTOEXEC.BAT", NULL);
}

#endif /* BUILD_MSDOS */
