# Magic Eye: a moving autostereogram. The screen shows woven, coloured noise and
# nothing else, until you relax your eyes and look through it: then a thick tube
# hangs in front of a rolling sea, turns, grows into a ring, a saddle, a spring,
# a pretzel, shrinks back to a ball and starts on the next figure.
# How to see it: look at something far behind the screen until the two marks at
# the top have become three, then let your eyes sink into the picture. Crossing
# the eyes works too, but turns the depth inside out. On a very large screen use
# a smaller picture: the marks should be less than 6 cm apart.
#
# Every pixel repeats the one that lies PERIOD dots to its left, or a bit less
# where something is nearer. That is all the depth there is: a still picture
# has no outline, no change of colour and no change of grain.
#
# Fits in the 446 bytes in front of the partition table. Needs a 386 with VGA,
# no FPU; the sound comes from the PC speaker.

.set HEIGHT, 0x2000    # segment: how far each pixel stands out, in 1/16 pixel
.set PICTURE, 0x3000   # segment: the picture being made
.set NOISE, 0x4000     # segment: the cloth it is cut from
.set PERIOD, 40        # repeat distance of the farthest things, 1/8 screen
.set R, 16             # radius of the tube, fixed by the ah = 0 test below
.set MIDDLE, 76        # height of the middle of the figure; the top is at 186,
                       # so distances run from 40 down to 28 pixels
.set STRIP, 12         # lines at the top left plain, for the marks
.set MARK, 8           # size of the two marks
.set GROW, 6           # balls per tick while a figure grows or shrinks
.set SILENT, 32        # note of 37 kHz

.code16
.section .text
.global _start
_start:
xor %ebx, %ebx
mov %bx, %ds
cld
mov %ebx, 0x46c        # start at the first figure, a plain ring
mov $0x13, %ax
out %al, $0x61         # speaker on (low two bits)
int $0x10
mov $0xb6, %al
out %al, $0x43
mov $0xc0, %al         # timer 0: 1193182/0xc0c0 = 24.2 frames per second
out %al, $0x40
out %al, $0x40

# palette: red, green and blue are sines, a bit out of step; colour 0 is dark
mov $0x3c8, %dx
mov %bl, %al
out %al, %dx
inc %dx
1:
mov $3, %cx
2:
mov %bl, %al
call sine
shr $7, %ax
add $32, %al
out %al, %dx
add $40, %bl
loop 2b
sub $(3*40-1), %bl
jnz 1b

# two marks, one PERIOD apart, on the plain strip that is never drawn over
push $0xa000
pop %es
mov $(320*(STRIP-MARK)/2+160-PERIOD/2-MARK/2), %di
mov $0xa0a0, %ax       # cream
mov $MARK, %cl
1:
stosw
stosw
stosw
stosw
add $(PERIOD-MARK), %di
stosw
stosw
stosw
stosw
add $(320-PERIOD-MARK), %di
loop 1b

# noise: each pixel is halfway between its neighbour and a random number
push $NOISE
pop %es
1:
imul $0x4e35, %bx, %bx
inc %bx
add %bh, %al
rcr $1, %al
stosb
loop 1b

frame:                 # cx = 0 here
mov 0x46c, %bp         # bp = time: all motion hangs on the BIOS clock

# music: a pluck of 2 ticks every 8, runs up the scale that keep changing
mov %bp, %bx
mov $SILENT, %al
test $6, %bl
jnz 1f
shr $3, %bx
mov %bx, %ax
shr $3, %ax
xor %al, %bl
shr $3, %ax
xor %al, %bl           # and another order for every figure
and $7, %bx
mov notes(%bx), %al
1:
out %al, $0x42         # divisor = (al&31)*256 + al
and $31, %al
out %al, $0x42

# the sea: slanted waves, 0 to 2 pixels high
push $HEIGHT
pop %es
xor %di, %di
1:
imul $413, %di, %ax    # 159 pixels from crest to crest, or 60 lines
mov %ah, %al
add %bp, %ax
call sine
mov %ah, %al
add $16, %al
stosb
loop 1b

# the figure: balls strung on x = sin(a*i+time/2), z = cos(a*i+time/2),
# y = sin(b*i), seen a little from above. A new a and b every 512 ticks. There
# are 1 to 256 balls: the string grows out of ball 0, stays whole for a while
# and draws back into it.
mov %bp, %ax
mov %ah, %bl
shr %bl                # carry = second half of the 512 ticks
jnc 1f
not %al
1:
and $7, %bx            # bx = which figure
mov $GROW, %ah
mul %ah
sbb %ah, %ah           # at most 255
or %ah, %al
movzbw %al, %si
shr $1, %bp            # one turn per figure

ball:
push %bx
mov %si, %ax
mulb figures(%bx)
add %bp, %ax
push %ax
call sine
imul $6, %ax, %ax
movsbw %ah, %di        # x: -95..95
pop %ax
add $64, %al
call sine
sar $1, %ax
mov %ax, %cx           # near things hang lower
imul $6, %ax, %ax
mov %ah, %dl           # dl = z: -47..47
mov %si, %ax
mulb figures+1(%bx)
call sine
add %cx, %ax
imul $3, %ax, %ax
movsbw %ah, %ax        # y: -71..71
imul $320, %ax, %ax
add %ax, %di
add $(320*(100-R)+160+PERIOD/2-R), %di
mov $-R, %ch
1:
mov $-R, %cl
2:
mov %ch, %al
imul %al
xchg %ax, %bx
mov %cl, %al
imul %al
add %bx, %ax
test %ah, %ah          # outside the ball: distance^2 > 255
jnz 3f
not %al
shr $2, %al
add %dl, %al
add $MIDDLE, %al
cmp %es:(%di), %al     # the nearest surface wins
jbe 3f
mov %al, %es:(%di)
3:
inc %di
inc %cl                # not cx: cl passes 0
cmp $R, %cl
jne 2b
add $(320-2*R), %di
inc %ch
cmp $R, %ch
jne 1b
pop %bx
dec %si
jns ball

# the stereogram
push %ds
push %es               # fs = HEIGHT
pop %fs
push $PICTURE
pop %es
push $NOISE
pop %ds
imul $2, %bp, %bx      # the cloth stays put, its colours drift upwards
xor %dx, %dx           # dl = colour of the line
xor %di, %di
1:
lea PERIOD-1(%di), %bp # bp = last pixel that was repeated, + PERIOD
mov $320, %cx
add $5, %dl
2:
mov %dl, %al           # every line rounds the height another way: that makes
and $15, %al           # depths of a fraction of a pixel
add %fs:(%di), %al
shr $4, %al
cbw
xchg %ax, %si
add %di, %si
mov (%di), %al         # fresh noise, for a pixel hidden from one eye:
add %dl, %al
add %bl, %al
cmp %bp, %si           # its source is already used, or off the left edge
jbe 3f
mov %si, %bp
mov %es:-PERIOD(%si), %al
3:
stosb
loop 2b
cmp $64000, %di
jne 1b

push %es
pop %ds
push $0xa000
pop %es
mov $(320*STRIP), %si
mov %si, %di
sti
hlt                    # next timer tick
mov $0x3da, %dx        # then the next picture of the monitor
1:
in %dx, %al
test $8, %al
jz 1b
mov $(160*(200-STRIP)), %cx
rep movsw
pop %ds
jmp frame

sine:                  # al = angle, 256 per turn -> ax = -4032..4032
mov %al, %ah
test %al, %al
jns 1f
neg %al
1:
sub $127, %al
imul %ah               # a parabola is close enough
ret

figures: .byte 1, 1, 2, 1, 3, 2, 3, 4, 1 # a and b overlap: 1:1, 1:2, 2:1, 1:3 ...
notes: .byte 191, 53, 239, 77, 209, 235, 138, SILENT # D3 A3 D4 F4 C4 G4 A4 -
