# Banking Hours: three scenes and a soundtrack in the 446 bytes in front of the
# partition table. Needs a Pentium with VGA; the sound comes from the PC speaker.
#
# cubes - floor and ceiling - cubes - tunnel, 7 seconds each, forever

.set T, 0x46c          # BIOS tick counter, sped up to 72.5 Hz
.set CRTC, 0x463       # BIOS variable, holds 0x3d4 = 980
# scratch words live at 0:0 (vectors 0-2), si = 0 points at them
.set X, 0
.set Y, 2
.set DEPTH, 4
.set U, 6
.set SIN, 8
.set COS, 10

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
mov $0x40, %al         # timer 0: 1193182/0x4040 = 72.5 Hz
out %al, $0x40
out %al, $0x40
movl $music, 0x70      # int 0x1c = 0:music
.ifdef START
movw $START, T
.else
mov %ds, T
.endif
push $0x2000
pop %es
fninit
xor %si, %si
xor %di, %di
xor %cx, %cx

frame:
mov T, %bp
.ifdef COUNT
incw 0x500
.endif
shr $1, %bp
# palette: blue, cyan, magenta, yellow ramps of 64, pulsing on the beat
mov $0x3c8, %dx
mov %cl, %al
out %al, %dx
inc %dx
1:
mov %bp, %ax
and $15, %al
xor $63, %al
mov %cl, %ah
and $63, %ah
mul %ah
shr $6, %ax
mov %ax, %bx           # bl = s
mul %al                # ah = s*s/256
mov %ah, %al
test %cl, %cl
jns 2f
mov %bl, %al
2:
out %al, %dx
mov %ah, %al
test $0x40, %cl
jz 2f
mov %bl, %al
2:
out %al, %dx
mov %ah, %al
cmp $0xc0, %cl
jae 2f
mov %bl, %al
2:
out %al, %dx
inc %cl
jnz 1b

# the camera banks from side to side
filds T
fidivs c190
fsin
fsincos
fimuls c190
fistps COS(%si)
fimuls c190
fistps SIN(%si)

pixel:
pusha
mov $0xcccd, %ax
mul %di
sub $0x6480, %dx       # dl = x, dh = y, signed, centred
movsbw %dl, %bx
movsbw %dh, %cx
mov %bx, %ax
imul SIN(%si), %ax
mov %cx, %dx
imul COS(%si), %dx
add %dx, %ax
mov %ax, Y(%si)        # both times 190
imul COS(%si), %bx
imul SIN(%si), %cx
sub %cx, %bx
mov %bx, (%si)

mov %bp, %ax
test $1, %ah
jz cubes
filds Y(%si)
test $2, %ah
jz plane

# tunnel: u = angle, depth = 1/r = cos(angle)/x
filds (%si)
fpatan
fld %st(0)
fcos
fidivs (%si)
jmp project

# floor and ceiling: u = x/y, depth = 1/|y|
plane:
fidivrs (%si)
fld1
fidivs Y(%si)
fabs
project:
fimuls CRTC
fimuls c190
fistps DEPTH(%si)
fmuls turn
fistps U(%si)
mov DEPTH(%si), %cx
mov U(%si), %ax
add %cx, %ax             # twist
jmp shade

# floating cubes: march until x, y and z are all in the upper half of a cell
cubes:
xor %cx, %cx
1:
inc %cx
mov %bp, %bx
add %cx, %bx
mov Y(%si), %ax
imul %cx
add $2, %dx            # keeps the camera between the cubes
and %dl, %bl
mov (%si), %ax
imul %cx
add $2, %dx
and %dl, %bl
test $4, %bl
jnz 2f
cmp $63, %cl
jb 1b
2:
xchg %ax, %dx

# al = u, cx = depth
shade:
mov %cx, %bx
add %bp, %bx
xor %bl, %al
mov %al, %bl           # xor texture inside each tile
and $15, %bx
add %bx, %cx
shl $2, %al
and $0xc0, %al
cmp $63, %cx
jb 1f
mov $63, %cl
1:
xor $63, %cl
or %cl, %al
stosb
popa
dec %di
jnz pixel

mov $0x3da, %dx
1:
in %dx, %al
test $8, %al
jz 1b

push %ds
push %es
push %es
pop %ds
push $0xa000
pop %es
mov $0x80, %ch
rep movsw
pop %es
pop %ds
jmp frame

music:
pusha
push %ds
push $0
pop %ds
mov T, %ax
mov %ax, %cx
shr $3, %al
and $7, %al
mov $arp, %bx
xlat
xchg %al, %ch
and $3, %al
add $8, %al
xlat
mul %ch
shr $1, %ax
test $4, %cl
jz 1f
shr $2, %ax
1:
test $0x18, %cl
jnz 2f
mov %cl, %ah           # kick: falling pitch
and $7, %ah
shl $2, %ah
test $0x20, %cl
jz 2f
rdtsc                  # snare: random pitch
and $7, %ah
2:
out %al, $0x42
mov %ah, %al
out %al, $0x42
pop %ds
popa
iret

turn:   .float 40.743665
arp:    .byte 72, 36, 48, 36, 32, 36, 48, 36
roots:  .byte 127, 169, 151           # C G A F
c190:   .word 190
