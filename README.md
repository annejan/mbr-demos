# mbr-demos

Demos that fit in the master boot record: at most 446 bytes, so there is still
room for the partition table.

**Writing a boot sector to the wrong disk makes it unbootable. Use at your own risk.**

## Banking Hours (433 bytes)

Cubes, an endless floor and ceiling, and a twisting tunnel, seen from a camera
that banks from side to side. Music comes from the PC speaker.

## Lay of the Land (446 bytes)

A fast sunset flight between jagged, generated peaks. The melody is read from
the landscape: higher ground gives higher notes, on a D minor pentatonic scale.

## Culture (446 bytes)

A slime mould simulation, seen as a stained microscope slide. 8192 cells follow
and reinforce each other's trails, and vein networks grow out of that. How
sharply they turn changes over time, so every 14 seconds the network bursts
into a fine web and starts over. No two boots look the same.

A needle falls through the culture and plays a note on every vein it touches.

The keyboard is laid out over the slide: a letter or digit drops cells at the
place that key has on the keyboard, so Q lands on the left and P on the right.
Space scatters the whole colony.

## Meltdown (446 bytes)

Meltdown takes whatever text the BIOS left on the screen and adds one line of
its own, "Loading gravity...". After a second or two the letters come loose
one by one, fall, bounce off each other and pile up in a heap at the bottom.
Then every letter is pulled back up to its own place, the original screen
stands still for a moment, and it starts again in a different order. Landings
click on the PC speaker, low on the left and high on the right.

The more text on the boot screen, the bigger the heap: a network boot (PXE)
gives the best show. Behind the scenes the text screen is redrawn in a 720x400
graphics mode, so letters can move pixel by pixel; coloured backgrounds are
not kept.

## Magic Eye (442 bytes)

A moving autostereogram. At first you see only woven, coloured noise and two
small marks at the top. Look through the screen, as if at something far behind
it, until the two marks become three. A thick tube then floats in front of a
rolling sea, turning slowly and changing from a ring to a saddle, a double
loop, a crown, several knots and a spring. All the depth comes from how far
apart the pattern repeats along each line, so a still screenshot shows no
outline. The speaker plays soft runs of notes; the eight figures take just
under three minutes.

## Requirements

Legacy BIOS boot, VGA, a PC speaker for the sound, and a Pentium or later
(Lay of the Land, Culture and Magic Eye should manage with a 386, Culture also
needs an FPU, but a slow machine will not reach full speed). Tested in QEMU, not yet on real
hardware.

## Running

In QEMU with sound, here for Banking Hours (replace `pa` with `alsa`, `coreaudio`, `dsound`, ...):

    qemu-system-i386 -audiodev pa,id=snd -machine pcspk-audiodev=snd \
                     -drive file=banking_hours.img,format=raw

On a USB stick, use the `.mbr` file. The `.img` overwrites the partition table:

    dd if=banking_hours.mbr of=/dev/usbstick

## Building

`make`, with GNU as and ld on x86 Linux.
