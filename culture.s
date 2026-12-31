# Culture: 8192 slime mould cells grow on a microscope slide. Each one looks
# ahead, left and right, turns to the strongest trail, steps, and leaves its own.
# How sharply they turn changes over time, so the network never settles.
# Keys drop cells on the slide, space scatters the colony.
# A needle falls through the culture and plays a note on every vein it touches.
#
# Fits in the 446 bytes in front of the partition table. Needs a 386 with FPU
# and VGA; the sound comes from the PC speaker.

.set SEED, 0x46c       # random state lives in the BIOS clock: no two boots alike
.set SINE, 0x8000      # 256 steps per turn, signed bytes, two turns; kept off the
                       # page that holds the code, for speed
.set FRAME, SINE+511   # the last sine leaves -3 here, so it starts near zero
.set TURN, 0x8ff4
.set NEWX, 0x8ff8
.set NEWY, 0x8ffc
.set SENSE, 4          # log2 of the distance they look ahead, in 0.6 pixels
.set STEP, 1           # log2 of the distance they move
.set KEEP, 60          # trail left after a frame, 64 = all of it
.set JITTER, 15        # random wobble

.code16
.section .text
.global _start
_start:
push $0
pop %ds
cld
mov $0x13, %ax
out %al, $0x61         # speaker on (low two bits)
int $0x10
mov $0xb6, %al
out %al, $0x43
mov $0x40, %al         # timer 0: 1193182/0x4040 = 72.5 frames per second
out %al, $0x40
out %al, $0x40

# palette: a stained slide, cream - pink - violet - indigo
mov $0x3c8, %dx
xor %bx, %bx
mov %bl, %al
out %al, %dx
inc %dx
1:
mov %bl, %al
mul %al
mov %ah, %al
shr $2, %al
xor $63, %al
out %al, %dx           # red: 1 - i^2
mov %bl, %al
not %al
push %ax
mul %al
mov %ah, %al
shr $2, %al
out %al, %dx           # green: (1 - i)^2
pop %ax
shr $3, %al
add $26, %al
out %al, %dx           # blue: 1 - i/2
inc %bl
jnz 1b

fninit
1:
mov %bx, NEWX
filds NEWX
fmuls radian
fsin
fimuls amp
fistps SINE(%bx)
inc %bx
test $2, %bh
jz 1b

# cells: x, y (65536 = screen size), heading, unused. All start in one drop.
push $0x2000
pop %fs
push %fs
pop %es
xor %di, %di
1:
mov $0x8000, %ax
stosw
stosw
mov %di, %ax
shr $3, %ax
stosw
stosw
test %di, %di
jnz 1b

push $0x3000           # trails
pop %es
xor %ax, %ax
xor %cx, %cx
rep stosb

frame:
# keyboard: space scatters the colony, any other key drops cells on the slide
# at the place that key has on the keyboard
mov $1, %ah
int $0x16
jz 3f
mov $0, %ah
int $0x16
cmp $0x39, %ah
jne 1f
mov %si, FRAME         # si = 0: walk straight on
jmp 3f
1:
mov %ah, %al
aam $14                # ah = row, al = column + 2
shl $6, %ah
add $0x20, %ah
mov %ax, %bx           # y
mov $26, %ah
mul %ah
sub $40, %al
mov %al, %ah           # x
mov SEED, %si
and $0x38, %si         # one in eight cells
2:
mov %ax, %fs:(%si)
mov %bx, %fs:2(%si)
add $64, %si
jnc 2b
3:
incw FRAME
imul $961, FRAME, %bx  # needle: 3 lines down and 1 pixel right per frame
mov $16, %al           # 75 kHz, silent
cmpb $90, %es:(%bx)
jb 1f
shr $13, %bx
mov notes(%bx), %al
1:
out %al, $0x42         # divisor = (al&15)*256 + al
and $15, %al
out %al, $0x42

mov FRAME, %ax
shr $4, %ax
and $63, %al
mov %al, TURN

xor %si, %si
cell:
movzbw %fs:4(%si), %bx
mov %bx, %bp
mov $SENSE, %cx        # ch = strongest trail so far, bp = its heading
call look
add TURN, %bl
call look
sub TURN, %bl
sub TURN, %bl
call look
imul $0x4e35, SEED, %ax
inc %ax
mov %ax, SEED
mov %ah, %al
and $JITTER, %al
sub $(JITTER/2), %al
mov %bp, %bx
add %al, %bl
mov %bx, %fs:4(%si)
mov $STEP, %cl
call probe
mov NEWX, %ax
mov %ax, %fs:(%si)
mov NEWY, %ax
mov %ax, %fs:2(%si)
movb $255, %es:(%di)
add $8, %si
jnz cell

sti
hlt                    # next timer tick

# spread and fade the trails onto the screen, then copy them back
push %ds
push %es
push %es
pop %ds
push $0xa000
pop %es
xor %di, %di
xor %cx, %cx
xor %dx, %dx
1:
movzbw -1(%di), %ax
mov 1(%di), %dl
add %dx, %ax
mov -320(%di), %dl
add %dx, %ax
mov 320(%di), %dl
add %dx, %ax
imul $KEEP, %ax, %ax
mov %ah, %al
stosb
loop 1b
push %es
pop %ds
pop %es
mov $0x80, %ch         # si is still 0
rep movsw
pop %ds
jmp frame

look:
call probe
cmp %ch, %es:(%di)
jbe 1f
mov %es:(%di), %ch
mov %bx, %bp
1:
ret

# bx = heading (0-255), cl = log2 distance -> NEWX, NEWY and es:di = that spot
probe:
movsbw SINE(%bx), %ax
shl %cl, %ax
add %fs:(%si), %ax
mov %ax, NEWX
mov $320, %dx
mul %dx
mov %dx, %di
movsbw SINE+64(%bx), %ax
shl %cl, %ax
add %fs:2(%si), %ax
mov %ax, NEWY
mov $200, %dx
mul %dx
imul $320, %dx, %dx
add %dx, %di
ret

.set radian, .-2       # float 2*pi/256, its low half is the code above
.word 0x3cc9
amp: .word 120
notes: .byte 83, 243, 116, 69, 166, 247, 232, 154 # F major pentatonic, F6..A4
