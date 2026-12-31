# Lay of the Land: a sunset flight between generated peaks. The melody is read
# from the landscape. Fits in the 446 bytes in front of the partition table.
# Needs a 386 with VGA; the sound comes from the PC speaker.

.set T, 0x46c          # BIOS tick counter, sped up to 72.5 Hz
.set POS, 0x7e00       # camera position, 1/64 cells
.set RAY, 0x7e02       # horizontal ray direction
.set SUN, 0x7e04       # reflection in this column
.set CAMH, 150
.set WATER, 112        # sea level
.set SCALE, 14000       # vertical scale
.set N0, 8             # noise shift: first and last smoothing pass
.set N1, 22
.set GLOW, 18000       # brightness of the reflection
.set RIP, 2            # ripple strength, higher is calmer
.set BASE, 30          # brightness of level ground
.set HORIZON, 70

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

# palette: indigo - crimson - orange - pale yellow
mov $0x3c8, %dx
xor %bx, %bx
mov %bl, %al
out %al, %dx
inc %dx
1:
mov %bl, %al
shr $1, %al
call channel
mov %bl, %al
mul %al
shr $9, %ax
call channel
mov %bl, %al
shr $3, %al
add $10, %al
call channel
inc %bl
jnz 1b

# landscape: 256x256 cells, repeatedly smoothed while adding ever finer noise
push $0x2000
pop %fs
mov $N0, %cl
1:
movzbw %fs:1(%bx), %ax
movzbw %fs:-1(%bx), %dx
add %dx, %ax
mov %fs:0x100(%bx), %dl
add %dx, %ax
mov %fs:-0x100(%bx), %dl
add %dx, %ax
shr $2, %ax
imul $0x4e35, %si, %si
inc %si
mov %si, %dx
sar %cl, %dx
add %dx, %ax
mov %al, %fs:(%bx)
inc %bx
jnz 1b
inc %cx
cmp $N1, %cl
jne 1b

.ifdef START           # as --defsym START=n: begin at a fixed tick
movw $START, T
.endif
movl $music, 0x70      # int 0x1c = 0:music
push $0x3000
pop %es

frame:
mov T, %ax
shl $4, %ax
mov %ax, POS
mov $319, %si
column:
lea 64000(%si), %di
mov $200, %bp          # everything below row bp is drawn
lea -160(%si), %ax
mov %ax, RAY
shl $5, %ax
imul %ax
xchg %dx, %bx
add $127, %bx
mov $GLOW, %ax
cwd
div %bx
mov %al, SUN
mov POS, %cx           # cx = distance, start on a cell boundary
or $0xffc0, %cx
neg %cx
add $4, %ch
march:
mov RAY, %ax
imul %cx
shrd $5, %dx, %ax
add POS, %ax           # drift sideways at a quarter of the speed
mov %ah, %bl
mov POS, %ax
add %cx, %ax
shl $2, %ax
mov %ah, %bh
movzbw %fs:(%bx), %ax
mov %al, %dl           # colour: slope
sub %fs:1(%bx), %dl
shl $2, %dl
add $BASE, %dl
jns 2f
xor %dx, %dx             # too steep: black, not wrapped to white
2:
cmp $WATER, %al
ja 1f
mov $WATER, %al
sar $RIP, %dl            # the hidden sea bed makes the ripples
add SUN, %dl
1:
add %ch, %dl           # haze
push %dx
sub $CAMH, %ax
mov $-SCALE, %dx
imul %dx
idiv %cx
add $HORIZON, %ax      # screen row
pop %dx
2:
cmp %ax, %bp
jle 3f
dec %bp
sub $320, %di
mov %dl, %es:(%di)
jmp 2b
3:
add $64, %cx
cmp $0x3c, %ch
jb march

# sky: glow around the sun
4:
dec %bp
js 5f
sub $320, %di
lea -160(%si), %ax
imul %ax, %ax
xchg %ax, %bx
lea -50(%bp), %ax
imul %ax, %ax
add %ax, %bx
add $200, %bx
xor %dx, %dx
mov $36000, %ax
div %bx
add %bp, %ax
add $20, %ax
test %ah, %ah
jz 6f
mov $255, %al
6:
mov %al, %es:(%di)
jmp 4b
5:
dec %si
jns column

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
inc %si                # was -1
xor %di, %di
mov $32000, %cx
rep movsw
pop %es
pop %ds
jmp frame

channel:
cmp $63, %al
jb 1f
mov $63, %al
1:
out %al, %dx
ret

music:
pusha
mov %cs:T, %cx
mov %cl, %al
shr $3, %al
and $3, %al
add %al, %al           # climb the scale in thirds
mov %cx, %bx
shl $6, %bx            # a new cell every four notes
and $0xf800, %bx
mov %fs:(%bx), %bl
shr $3, %bl
and $3, %bl
add %bl, %al
mov $scale, %bx
xlat %cs:(%bx)
or $0xf9, %cl          # last quarter of each note is silent
inc %cl
jnz 1f
mov $16, %al           # 75 kHz
1:
out %al, $0x42
and $15, %al
out %al, $0x42
popa
iret
scale: .byte 223, 93, 235, 154, 232, 247, 166, 245, 69, 116 # D minor pentatonic, D4..C6
