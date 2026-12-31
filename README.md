# mbr-demos

Demos that fit in the master boot record: at most 446 bytes, so there is still
room for the partition table.

**Writing a boot sector to the wrong disk makes it unbootable. Use at your own risk.**

## Banking Hours (433 bytes)

Cubes, an endless floor and ceiling, and a twisting tunnel, seen from a camera
that banks from side to side. Music comes from the PC speaker.

Needs legacy BIOS boot, a Pentium or later, and VGA. Tested in QEMU, not yet on
real hardware.

## Running

In QEMU with sound (replace `pa` with `alsa`, `coreaudio`, `dsound`, ...):

    qemu-system-i386 -audiodev pa,id=snd -machine pcspk-audiodev=snd \
                     -drive file=banking_hours.img,format=raw

On a USB stick, use the `.mbr` file. The `.img` overwrites the partition table:

    dd if=banking_hours.mbr of=/dev/usbstick

## Building

`make`, with GNU as and ld on x86 Linux.
