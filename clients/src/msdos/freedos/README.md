# FreeDOS system files for the bootable lobby disk

`bootsect.bin` (FAT12 boot sector), `KERNEL.SYS` and `COMMAND.COM` (FreeCOM)
are from the FreeDOS 1.3 floppy edition, GPL-2.0-or-later: https://www.freedos.org/

`KERNEL.SYS` has its CONFIG block set to skip the F5/F8 prompt and the
drive-assignment listing (byte 9 = 0, byte 10 = FFh, what `SYS CONFIG` edits).

The FujiNet ISA card's option ROM boots slot 1 with no DOS loaded, so the lobby
disk has to boot on its own.
