DEMOS=banking_hours lay_of_the_land culture meltdown magic_eye

all: $(DEMOS:=.mbr) $(DEMOS:=.img)

%.o: %.s
	as -o $@ $<

# code only: at most 446 bytes, so the partition table survives
%.mbr: %.o
	ld --oformat binary -Ttext 0x7c00 -o $@ $<
	@size=$$(stat -c %s $@); echo "$@: $$size of 446 bytes"; test $$size -le 446

# complete 512 byte boot sector with an empty partition table
%.img: %.mbr
	cp $< $@
	truncate -s 510 $@
	printf '\125\252' >> $@

.PHONY: all
.DELETE_ON_ERROR:
