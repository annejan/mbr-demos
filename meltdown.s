# Meltdown: whatever the BIOS left on the screen comes loose letter by letter,
# tumbles down and piles up at the bottom. Later every letter is sucked back up
# into its own place, and after a short rest it starts again, in another order.
#
# The text screen is redrawn pixel for pixel in a 720x400 graphics mode with
# the same timing, so nobody sees the switch. From then on each letter is an
# object with a position, a speed and real collisions: it falls until its own
# pixels touch pixels of others, slides off sideways if it can, or bounces.
# While in the air it drifts towards the middle, which makes the heap a hill.
# Every landing and every homecoming clicks on the PC speaker, low on the left
# and high on the right.
#
# Fits in the 446 bytes in front of the partition table. Needs a Pentium
# (rdtsc) and VGA. No writes to disk; the letters live in memory only.
# Only the letters are redrawn: background colours turn black, and black text
# on a coloured bar disappears.
#
# as -o meltdown.o meltdown.s
# ld --oformat binary -Ttext 0x7c00 -o meltdown.mbr meltdown.o

.set PAUSE, 110        # frames of rest before the first letter moves (66 per second)
.set LAST, 540         # frames of falling (or rising); then the other way
.set PITCH, 90         # bytes per line
.set SPEAKER, 0x61
.set TICK, 0x23        # timer 0 divisor / 257: 1193182/0x2323 = 133 Hz, two
                       # per frame. The low bits also open the speaker.

# One record per screen cell, blank or not, in the top of the data segment.
# %si points at its position.
.set SIZE, 9
.set LETTERS, 0x10000-2000*SIZE
.set VY, -5            # speed down (up while rising), in 1/4 pixel per frame
.set STATE, -4         # below HOME: blank, HOME, FALL, above: rising
.set ATTR, -3
.set GLYPH, -2         # where its 16 bytes are in the BIOS font
.set X, 0
.set Y, 2

# %bh is the state that is waiting for its turn: HOME while letters come loose,
# FALL while they are called back. The BIOS font call wants a 6 there first.
# %bl is 1, and 0 while flip should only look.
.set HOME, 5
.set FALL, 6

.code16
.section .text
.global _start
_start:
sti
cld
mov $0x0f, %ah         # only touch the screen mode if it is not 80x25 text
int $0x10
cmp $3, %al
je 1f
mov $3, %ax
int $0x10
1:
mov $msg, %si          # %bh = the page in use
1:
lodsb %cs:(%si)
mov $0x0e, %ah
int $0x10
cmp $'_', %al          # the last one plays the cursor
jne 1b
push %si               # = crtc

mov $0x1130, %ax
push %ax               # as good a data segment as any
mov $FALL<<8|1, %bx
int $0x10              # es:bp = 8x16 font
push %es
pop %gs
pop %es

# save the text page as records
push $0xb800
pop %ds
xor %si, %si
mov $LETTERS, %di
1:
lodsw
cmp $32, %al
ja 2f
mov $0, %al            # blank: never moves
2:
stosw                  # state = the character: above FALL, so it rises. That
mov $16, %ah           # brings it home in one step and draws the first picture
mul %ah
add %bp, %ax
stosw
mov $(0x8000+430)<<16+0x404, %eax # not on the screen, and above everything
stosl
stosb                  # vy = 4 for the next one
test %di, %di
jnz 1b

# map of all pixels in use, with a solid floor below line 400
xor %ax, %ax
mov $400*PITCH/2, %cx
rep stosw
dec %ax
mov $4, %ch
rep stosw

# 640x200 in 16 colours, stretched to the 720x400 of the text screen
mov $0x0e, %ax
int $0x10
mov $0x3d4, %dx
pop %si
push %cs
pop %ds
mov $(misc-crtc)/2, %cl
rep outsw
mov $0xc2, %dl
outsb
mov $0xce, %dl
outsw

push %es
pop %ds
push $0xa000
pop %es
mov $0xb6, %al         # speaker pitch: low byte, high byte
out %al, $0x43
mov $TICK, %al
out %al, $0x40
out %al, $0x40
out %al, $SPEAKER      # on, and it stays on
jmp phase

next:
add $SIZE, %si
jnc letter
cmp $LAST, %bp
jne frame
phase:
xor $HOME^FALL, %bh
mov $-PAUSE, %bp
frame:
hlt
xchg %ax, %si          # = 4: far above hearing, so silence. A click lasts
out %al, $0x42         # half a frame
mov %ah, %al
out %al, $0x42
hlt
inc %bp
mov $LETTERS-STATE, %si

letter:
cmp %bh, STATE(%si)
jne 1f
rdtsc                  # its turn? The chance grows with time, so much that
imul $107, %ax, %ax    # nobody is left behind (1 in 50 million)
shr $3, %ax
cmp %bp, %ax
jge 1f
incb STATE(%si)
1:
cmpb $FALL, STATE(%si)
jb next
lahf
incb VY(%si)           # gravity
movsbw VY(%si), %cx
sar $2, %cx
jz next
call flip              # lift it out
dec %bx                # from here flip only looks
sahf
ja rise
test %cx, %cx
js air

fall:                  # pixel by pixel
incw Y(%si)
call flip
jz 1f
rdtsc                  # blocked: try to slide off, up to 8 pixels
cbw                    # left or 7 right
sar $4, %ax
add %ax, X(%si)
call flip
jz 1f
decw Y(%si)            # landed
jmp bounce

rise:                  # straight through the others
lea -LETTERS+STATE(%si), %ax
cwd
mov $80*SIZE, %di      # nice: a record is as long as a letter is wide
div %di
shl $4, %ax            # dx, ax = home
mov %dx, %di
sub X(%si), %dx
sar $3, %dx
add %dx, X(%si)
sub %cx, Y(%si)
cmp %ax, Y(%si)
jg done
mov %di, X(%si)
mov %ax, Y(%si)
movw $HOME<<8, VY(%si) # home, and vy = 0
jmp tick

1:
loop fall
air:                   # drift, and up if it bounced (cx < 0)
mov %si, %ax
mov $1, %ah            # every letter has its own favourite column
sub X(%si), %ax
sar $7, %ax
add %ax, X(%si)
add %cx, Y(%si)
call flip
jz done
sub %cx, Y(%si)
bounce:
sub %ax, X(%si)
jcxz done              # only touched something sideways
neg %cx                # back, with the steps that were left
mov %cl, VY(%si)
inc %cx
jz done                # it only lay there

tick:
mov X(%si), %ax
shr $6, %ax
xor $15, %al           # 1193182/257/(15..4) = 310..1160 Hz
out %al, $0x42
out %al, $0x42
done:
inc %bx
push $next             # put it back, then go on there

# bl = 0: does letter si touch anything? zf = no
# else: draw or erase it, on the screen and in the map
flip:
pusha
mov $0x3c4, %dx
mov $2, %al
mov ATTR(%si), %ah
out %ax, %dx           # its colour = the planes to write
imul $PITCH, Y(%si), %di
mov X(%si), %cx
imul $46, %cx, %ax
cwd                    # dx = -1 if x is not in 0..712
mov %cx, %ax
shr $3, %ax
add %ax, %di
and $7, %cl
mov $16, %ch
mov GLYPH(%si), %si
1:
movzbw %gs:(%si), %ax
test %ax, %ax          # empty rows are common, and screen memory is slow
jz 3f
ror %cl, %ax
test %ax, (%di)
jz 2f
dec %dx
2:
test %bl, %bl
jz 3f
xor %ax, (%di)
xchg %al, %es:(%di)
xchg %ah, %es:1(%di)
3:
add $PITCH, %di
inc %si
dec %ch
jnz 1b
test %dx, %dx
popa
ret

msg: .ascii "Loading gravity..._"
# unlock, 90 columns with the timing of 80 columns of 9 pixels, no line doubling
crtc: .word 0x0e11, 0x6b00, 0x5901, 0x5a02, 0x8e03, 0x5e04, 0x8a05, 0x4009, 0x2d13
misc: .byte 0x67       # 28 MHz pixel clock
.word 0x1803           # xor: drawing twice erases
