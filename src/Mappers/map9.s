 .align
 .pool
 .text
 .align
 .pool

#include "../equates.h"
#include "../6502mac.h"

	global_func mapper9init
	global_func mapper10init
	global_func mmc2_restore
	global_func display_bg_unpatch
	global_func mm2_spr_latch

@ MMC2 (mapper 9, Punch-Out!!) and MMC4 (mapper 10, Fire Emblem, Famicom Wars).
@
@ Each pattern table half has two 4K CHR banks, FD and FE ($B000-$E000), and a
@ latch that picks one.  The latch flips when the PPU fetches tile $FD or $FE
@ (the tile itself still comes from the old bank), so games switch banks part
@ way along a scanline by putting those tiles in the nametable.
@
@ PocketNES normally shows one CHR set per scanline from GBA char blocks 0-3.
@ Here the background gets both banks at once: the FD bank is decoded into
@ char block 2 (GBA tiles 0-255, 0x06008000) and the FE bank into char block 3
@ (tiles 512-767, 0x0600C000), and bit 9 of each map entry picks the bank.
@ Once a frame (in GBA vblank, after display_bg has copied the new nametable
@ bytes) each line of tiles is worked out the way the PPU fetches it.  With
@ the X scroll halfway down the screen putting column s at the left edge, a
@ scanline fetches columns s to s+33 (64 columns wide with the nametables side
@ by side, else 32, wrapping round), and the next scanline starts the same
@ way.  So the latch at the left edge is the last $FD/$FE in those 34 tiles
@ (or, if they have none, what the line above left), and each tile uses the
@ latch from before it.  Only lines whose tiles, attributes or incoming latch
@ changed are redone (attribute writes clear bit 9 too), and all of them when
@ the scroll column or mirroring changes: a copy of each row is kept in
@ NES_VRAM, which games with CHR-ROM never use.  Not emulated: a latch change
@ part way down a tile row (the first scanline of each row uses the latch of
@ the rest) and different X scrolls in one frame.
@
@ Sprites: their page list (mm2_spr) has the FE banks, and at the end of each
@ frame mm2_spr_latch goes through OAM for sprites with tile $FD/$FE, which
@ flip the latch of the sprites' pattern table half, and puts the FD bank in
@ the frame's bank buffer for the 8-line bands where that latch is FD.
@
@ The BG CHR cache is told that group 2 holds pages $FE (as MMC5 extended
@ attributes do, map5.s), so the BG char base stays at block 2 and nothing
@ is loaded over these tiles.  Sprites use a page list of their own here.

 reg0 = mapperdata+0	@$B000: $0000 FD bank
 reg1 = mapperdata+1	@$C000: $0000 FE bank
 reg2 = mapperdata+2	@$D000: $1000 FD bank
 reg3 = mapperdata+3	@$E000: $1000 FE bank
 dec_fd = mapperdata+4	@bank decoded at 0x06008000 (0xFF: none)
 dec_fe = mapperdata+5	@bank decoded at 0x0600C000
 dec_half = mapperdata+6	@PPUCTRL bit 4 those banks are for
 mm2_full = mapperdata+7	@nonzero: redo every row
 mm2_spr = mapperdata+8	@8 bytes: 1K CHR pages sprites use
 mm2_mirror = mapperdata+16	@BGmirror the rows were last worked out for
 mm2_lspr = mapperdata+20	@sprite half latch at the end of the last frame (0 = FD, 1 = FE)
 mm2_s = mapperdata+21		@tile column at the left of the screen the rows were worked out for

	.if (mm2_spr & 3)
	.error "mm2_spr must be word aligned"
	.endif
	.if (NES_VRAM & 3) | (NES_VRAM2 & 3)
	.error "NES_VRAM must be word aligned"
	.endif

 MM2_ROWS = NES_VRAM	@60 records (nametables 0 and 1, rows 0-29)
 REC_SIZE = 48
 REC_ATTR = 32		@8 attribute bytes of the row
 REC_SUM = 42		@last $FD/$FE the PPU fetches in the line: 0 = FD, 1 = FE, 2 = none
 REC_IN = 43		@latch the line was drawn with (0/1, 0xFF = never)
 REC_CHG = 44		@row changed since it was drawn

@----------------------------------------------------------------------------
mapper9init:
@----------------------------------------------------------------------------
	.word empty_W,a000_9,c000,e000
map10start:
	ldrb_ r0,cartflags
	bic r0,r0,#SCREEN4	@(many punchout roms have bad headers)
	strb_ r0,cartflags

	stmfd sp!,{lr}
	mov r0,#0
	str_ r0,mapperdata	@all banks 0
	bl mm2_setup
	ldmfd sp!,{lr}

	mov r0,#-1
	b_long map89ABCDEF_		@everything to last bank
@----------------------------------------------------------------------------
mapper10init:
@----------------------------------------------------------------------------
	.word empty_W,a000_10,c000,e000
	b map10start
@------------------------------
a000_10:
	tst addy,#0x1000
	beq_long map89AB_
	b b000
@------------------------------
a000_9:
	tst addy,#0x1000
	beq_long map89_
b000: @-------------------------
	strb_ r0,reg0
	b mm2_banks
c000: @-------------------------
	tst addy,#0x1000
	bne d000
	strb_ r0,reg1
	b mm2_banks
d000: @-------------------------
	strb_ r0,reg2
	b mm2_banks
e000: @-------------------------
	tst addy,#0x1000
	bne f000
	strb_ r0,reg3
	b mm2_banks
f000: @-------------------------
	tst r0,#1
	b_long mirror2V_

@----------------------------------------------------------------------------
mm2_banks:	@a CHR bank register changed: sprite pages and CPU-side CHR map.
@ The background banks are decoded in GBA vblank (mm2_check_chr).
@----------------------------------------------------------------------------
	stmfd sp!,{r3-r5,lr}
	ldr_ r4,vrommask
	adrl_ r3,vram_map
	adrl_ r5,mm2_spr
	ldrb_ r0,reg1		@sprites and $2007 reads use the FE banks
	bl 0f
	ldrb_ r0,reg3
	bl 0f
	ldmfd sp!,{r3-r5,lr}
	b_long updateBGCHR_	@(sprite page list -> bankbuffer)
0:	@r0 = 4K bank, r3 -> vram_map entries, r5 -> mm2_spr; changes r0-r2
	and r0,r0,r4,lsr#12
	orr r1,r0,r0,lsl#8
	orr r1,r1,r1,lsl#16
	ldr r2,=0x03020100
	orr r2,r2,r1,lsl#2
	str r2,[r5],#4
	ldr_ r1,instant_chr_banks
	ldr r1,[r1,r0,lsl#4]
	add r2,r1,#0x400
	stmia r3!,{r1,r2}
	add r1,r2,#0x400
	add r2,r1,#0x400
	stmia r3!,{r1,r2}
	bx lr

@----------------------------------------------------------------------------
mm2_setup:	@(init and after savestates) changes r0-r2
@----------------------------------------------------------------------------
	stmfd sp!,{r3-r5,lr}
	ldr r4,=REG_BASE+REG_IME
	ldrh r5,[r4]
	mov r0,#0
	strh r0,[r4]

	@the normal BG CHR cache: group 2 = pages $FE, the rest empty (see map5.s)
	ldr r0,=0xFEFEFEFE
	str_ r0,nes_chr_map
	str_ r0,nes_chr_map+4
	str_ r0,chrold
	mvn r1,#0
	adrl_ r2,agb_bg_map	@agb_bg_map, agb_bg_map_requested, agb_real_bg_map
	mov r3,#3
0:
	str r1,[r2],#4
	str r1,[r2],#4
	str r0,[r2],#4
	str r1,[r2],#4
	subs r3,r3,#1
	bne 0b
	ldr r2,=agb_bg_map_req_init
	str r1,[r2]
	str r1,[r2,#4]
	str r0,[r2,#8]
	str r1,[r2,#12]
	ldr r0,=0x0C040008	@group 2 most recent
	str_ r0,bg_recent

	adrl_ r0,mm2_spr
	str_ r0,sprite_chr_map
	ldr r0,=0x01FFFFFF	@nothing decoded, redo every row
	str_ r0,dec_fd
	mvn r0,#0
	str_ r0,mm2_mirror
	mov r0,#1
	strb_ r0,mm2_lspr

	ldr r0,=display_bg
	ldr r1,=0xE51FF004	@ldr pc,[pc,#-4]
	ldr r2,=mm2_display_bg
	stmia r0,{r1,r2}

	strh r5,[r4]
	ldmfd sp!,{r3-r5,lr}
	b mm2_banks

@----------------------------------------------------------------------------
mmc2_restore:	@after a savestate is loaded or saved (from C)
@----------------------------------------------------------------------------
	stmfd sp!,{r3-r11,lr}
	ldr globalptr,=GLOBAL_PTR_BASE
	bl mm2_setup
	ldmfd sp!,{r3-r11,lr}
	bx lr

@----------------------------------------------------------------------------
display_bg_unpatch:	@put display_bg back.  Changes r0-r2.  (cart.s calls this for every game)
@----------------------------------------------------------------------------
	ldr r0,=display_bg
	adr r1,display_bg_start
	ldmia r1,{r1,r2}
	stmia r0,{r1,r2}
	bx lr
display_bg_start:	@display_bg's first two instructions
	ldrb_ r0,bg_cache_updateok
	movs r0,r0

@----------------------------------------------------------------------------
mm2_display_bg:	@display_bg, then the latch pass (GBA vblank)
@----------------------------------------------------------------------------
	stmfd sp!,{r4-r11,lr}
	bl mm2_check_chr
	ldrb_ r0,bg_cache_updateok
	cmp r0,#0
	beq 9f
	ldrb_ r4,bg_cache_full	@(a whole map redraw clears bit 9)
	ldrb_ r5,mm2_full
	orrs r5,r5,r4
	ldr_ r1,bg_cache_produce_limit_consume_begin
	ldr_ r2,bg_cache_produce_base_consume_end
	subs r6,r1,r2		@new nametable writes?
	movne r6,#1
	ldr_ r1,BGmirror
	ldr_ r2,mm2_mirror
	cmp r1,r2
	movne r5,#1
	str_ r1,mm2_mirror
	@column at the left of the screen: the X scroll halfway down
	ldr_ r0,dmascrollbuff
	add r0,r0,#120*4
	ldrh r0,[r0]
	sub r0,r0,#SCREEN_LEFT
	mov r0,r0,lsl#23
	mov r0,r0,lsr#26	@(X & 0x1FF) / 8
	tst r1,#0x4000
	andeq r0,r0,#31		@(32 tiles wide unless side by side)
	ldrb_ r2,mm2_s
	cmp r0,r2
	movne r5,#1
	strb_ r0,mm2_s
	orr r6,r6,r5
	strb_ r5,mm2_full

	stmfd sp!,{r6}
	ldr r0,=display_bg+12	@(after its updateok test; changes r0-r9, r11, r12)
	mov lr,pc
	bx r0
	ldmfd sp!,{r6}

	cmp r6,#0
	blne mm2_pass
9:
	ldmfd sp!,{r4-r11,lr}
	bx lr

@----------------------------------------------------------------------------
mm2_check_chr:	@decode the background FD/FE banks if they changed
@----------------------------------------------------------------------------
	stmfd sp!,{r4,r5,lr}
	ldrb_ r0,ppuctrl0
	and r0,r0,#0x10
	ldrb_ r1,dec_half
	strb_ r0,dec_half
	cmp r0,r1
	mvnne r1,#0
	strneb_ r1,dec_fd
	strneb_ r1,dec_fe
	cmp r0,#0
	ldreqb_ r4,reg0
	ldrneb_ r4,reg2
	ldrb_ r1,dec_fd
	cmp r4,r1
	beq 1f
	strb_ r4,dec_fd
	mov r0,r4
	ldr r5,=BG_VRAM+0x8000
	bl mm2_decode
1:
	ldrb_ r0,dec_half
	cmp r0,#0
	ldreqb_ r4,reg1
	ldrneb_ r4,reg3
	ldrb_ r1,dec_fe
	cmp r4,r1
	beq 2f
	strb_ r4,dec_fe
	mov r0,r4
	ldr r5,=BG_VRAM+0xC000
	bl mm2_decode
2:
	ldmfd sp!,{r4,r5,lr}
	bx lr

@----------------------------------------------------------------------------
mm2_decode:	@r0 = 4K CHR bank, r5 = GBA VRAM: 256 tiles.  Changes r0-r9, r11, r12
@----------------------------------------------------------------------------
	stmfd sp!,{lr}
	ldr_ r1,vrommask
	and r0,r0,r1,lsr#12
	ldr_ r1,instant_chr_banks
	add r1,r1,r0,lsl#4	@-> its 4 1K pages
	mov r12,#4
0:
	ldr r4,[r1],#4
	ldr r2,=CHR_DECODE
	mov r3,#64
	bl_long render_tiles	@(keeps r1, r10, r12; r5 += 0x800)
	subs r12,r12,#1
	bne 0b
	ldmfd sp!,{lr}
	bx lr

@----------------------------------------------------------------------------
mm2_pass:	@set map entry bit 9 by latch.  Changes r0-r9, r11, r12
@----------------------------------------------------------------------------
	stmfd sp!,{lr}
	ldrb_ r2,mm2_full
	mov r0,#0
	strb_ r0,mm2_full
	str r2,[sp,#-4]!	@[sp] = redo every row

	@copy each row's tiles and attributes, and mark the rows that changed
	ldr r4,=NES_VRAM2
	ldr r5,=MM2_ROWS
	mov r11,#0		@row 0-29 of map 0, then 30-59 = map 1
row:
	ldr r12,[sp]
	ldmia r4!,{r0-r3}
	ldmia r5!,{r6-r9}
	cmp r0,r6
	cmpeq r1,r7
	cmpeq r2,r8
	cmpeq r3,r9
	stmnedb r5,{r0-r3}
	movne r12,#1
	ldmia r4!,{r0-r3}
	ldmia r5!,{r6-r9}
	cmp r0,r6
	cmpeq r1,r7
	cmpeq r2,r8
	cmpeq r3,r9
	stmnedb r5,{r0-r3}
	movne r12,#1
	cmp r11,#30
	subhs r0,r11,#30
	movlo r0,r11		@r0 = row in its map
	sub r1,r4,#32
	sub r1,r1,r0,lsl#5	@nametable start
	add r1,r1,#0x3C0
	mov r0,r0,lsr#2
	add r1,r1,r0,lsl#3
	ldmia r1,{r0,r1}
	ldmia r5!,{r6,r7}
	cmp r0,r6
	cmpeq r1,r7
	stmnedb r5,{r0,r1}
	movne r12,#1
	cmp r12,#0
	strneb r12,[r5,#REC_CHG-REC_ATTR-8]
	add r5,r5,#REC_SIZE-REC_ATTR-8
	add r11,r11,#1
	cmp r11,#30
	addeq r4,r4,#0x40	@(past the attribute table to map 1)
	cmp r11,#60
	bne row
	add sp,sp,#4

	@Nametables side by side (vertical mirroring): each line of tiles is 64
	@wide.  Otherwise 32 wide, and nametables one above the other
	@(horizontal mirroring) make one loop of 60 rows.
	ldr_ r0,mm2_mirror
	ldrb_ r1,mm2_s
	ldr r5,=MM2_ROWS
	ldr r7,=AGB_BG
	tst r0,#0x4000
	movne r8,#64
	movne r6,#30
	bne 3f
	mov r8,#32
	tst r0,#0x8000
	movne r6,#60
	bne 3f
	mov r6,#30
	bl mm2_cycle
	ldrb_ r1,mm2_s
	ldr r5,=MM2_ROWS+30*REC_SIZE
	ldr r7,=AGB_BG+0x800
	mov r6,#30
3:
	bl mm2_cycle
	ldmfd sp!,{lr}
	bx lr

 REC_MAP1 = 30*REC_SIZE		@map 1's record of the same row

	.macro mm2_tile		@r0 = tile r2 (0-63) of the line at r9
	cmp r2,#32
	addlo r0,r9,r2
	addhs r0,r9,#REC_MAP1-32
	addhs r0,r0,r2
	ldrb r0,[r0]
	.endm

@----------------------------------------------------------------------------
mm2_cycle:	@r5 = first record, r6 = lines of tiles, r7 = map entries,
@ r8 = tiles in a line (32/64), r1 = column at the left of the screen
@----------------------------------------------------------------------------
	stmfd sp!,{r4-r8,lr}
	mov r4,r1
	@the last $FD/$FE the PPU fetches in each line that changed
	mov r9,r5
	mov r11,#0
0:
	bl mm2_changed
	cmp r0,#0
	blne mm2_sum
	add r9,r9,#REC_SIZE
	add r11,r11,#1
	cmp r11,r6
	bne 0b
	@the latch coming into the first line: from the last line that sets it
	mov r3,#1		@(none: FE)
	mov r2,r6
1:
	sub r9,r9,#REC_SIZE
	ldrb r0,[r9,#REC_SUM]
	cmp r0,#2
	movne r3,r0
	bne 2f
	subs r2,r2,#1
	bne 1b
2:
	mov r9,r5
	mov r11,#0
3:
	ldrb r0,[r9,#REC_IN]
	cmp r0,r3
	bne 4f
	bl mm2_changed
	cmp r0,#0
	beq 5f
4:
	strb r3,[r9,#REC_IN]
	bl mm2_draw
	mov r0,#0
	strb r0,[r9,#REC_CHG]
	cmp r8,#64
	addeq r1,r9,#REC_MAP1
	streqb r0,[r1,#REC_CHG]
5:
	ldrb r0,[r9,#REC_SUM]
	cmp r0,#2
	movne r3,r0
	add r9,r9,#REC_SIZE
	add r11,r11,#1
	cmp r11,r6
	bne 3b
	ldmfd sp!,{r4-r8,lr}
	bx lr

mm2_changed:	@r0 = line r9 changed.  Changes r1
	ldrb r0,[r9,#REC_CHG]
	cmp r8,#64
	addeq r1,r9,#REC_MAP1
	ldreqb r1,[r1,#REC_CHG]
	orreq r0,r0,r1
	bx lr

mm2_sum:	@REC_SUM of line r9: the last $FD/$FE in the tiles the PPU fetches,
@ columns r4 to r4+33.  Changes r0-r2, r12
	mov r12,#33
0:
	add r2,r4,r12
	sub r1,r8,#1
	and r2,r2,r1
	mm2_tile
	sub r0,r0,#0xFD
	cmp r0,#1
	bls 1f
	subs r12,r12,#1
	bpl 0b
	mov r0,#2
1:
	strb r0,[r9,#REC_SUM]
	bx lr

mm2_draw:	@line r9 (r11 in the loop), latch r3 coming in: bit 9 of its map
@ entries on screen.  Changes r0-r2, r12
	stmfd sp!,{r3,r5,lr}
	ldrb r0,[r9,#REC_SUM]
	cmp r0,#2
	movne r3,r0		@the latch at the left edge (except on its first scanline)
	add r1,r7,r11,lsl#6
	cmp r11,#30
	addhs r1,r1,#0x80	@(map 1)
	cmp r8,#64
	moveq r5,#34		@(the rest is off screen)
	movne r5,#32
	mov lr,#0
0:
	add r2,r4,lr
	sub r0,r8,#1
	and r2,r2,r0
	cmp r2,#32
	addlo r12,r1,r2,lsl#1
	addhs r12,r1,#0x800-64
	addhs r12,r12,r2,lsl#1
	ldrh r0,[r12]
	bic r0,r0,#0x200
	orr r0,r0,r3,lsl#9
	strh r0,[r12]
	mm2_tile
	sub r0,r0,#0xFD
	cmp r0,#1
	movls r3,r0
	add lr,lr,#1
	cmp lr,r5
	bne 0b
	ldmfd sp!,{r3,r5,lr}
	bx lr

@----------------------------------------------------------------------------
mm2_spr_latch:	@end of NES frame, after the bank buffers flip (bg_reload_commit_frame).
@ Changes r0, r1.  8x8 sprites only.
@----------------------------------------------------------------------------
	stmfd sp!,{r2-r9,r11,lr}
	ldrb_ r0,ppuctrl0frame
	tst r0,#0x20
	bne 9f
	and r9,r0,#0x08		@sprite pattern table half
	ldrb_ r0,nesoamdirty	@OAM shown this frame (flipped after this)
	cmp r0,#0
	ldrne_ r8,nesoambuff
	ldreq_ r8,dmanesoambuff
	sub sp,sp,#64		@[sp+row]: last $FD/$FE in the band (0/1, 0xFF none), [sp+32+row]: its Y
	mvn r0,#0
	mov r1,#0
0:
	str r0,[sp,r1]
	add r1,r1,#4
	cmp r1,#64
	bne 0b
	mov r1,#0
1:
	ldr r3,[r8,r1,lsl#2]	@Y, tile, attributes, X
	and r4,r3,#0xFF
	cmp r4,#239
	bhs 2f
	and r5,r3,#0xFF00
	sub r5,r5,#0xFD00
	cmp r5,#0x100
	bhi 2f			@not $FD/$FE
	mov r6,r4,lsr#3
	add r7,sp,r6
	ldrb r0,[r7,#32]
	ldrb r2,[r7]
	cmp r2,#0xFF
	cmpne r4,r0		@(later in OAM wins at the same Y)
	blo 2f
	strb r4,[r7,#32]
	mov r5,r5,lsr#8
	strb r5,[r7]
2:
	add r1,r1,#1
	cmp r1,#64
	bne 1b

	@FD pages for that half
	cmp r9,#0
	ldreqb_ r0,reg0
	ldrneb_ r0,reg2
	ldr_ r1,vrommask
	and r0,r0,r1,lsr#12
	orr r1,r0,r0,lsl#8
	orr r1,r1,r1,lsl#16
	ldr r2,=0x03020100
	orr r2,r2,r1,lsl#2
	ldr_ r3,dmabankbuffer
	add r3,r3,r9,lsr#1	@+4 for $1000
	ldrb_ r4,mm2_lspr	@latch at the top: from the last frame
	mov r1,#0
3:
	ldrb r0,[sp,r1]
	cmp r0,#0xFF
	movne r4,r0
	cmp r4,#0
	streq r2,[r3,r1,lsl#3]
	add r1,r1,#1
	cmp r1,#30
	bne 3b
	strb_ r4,mm2_lspr
	add sp,sp,#64
9:
	ldmfd sp!,{r2-r9,r11,lr}
	bx lr
	.pool
@----------------------------------------------------------------------------
	@.end
