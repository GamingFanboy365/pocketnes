#ifndef __LOADCART_H__
#define __LOADCART_H__

#ifdef __cplusplus
extern "C" {
#endif

#define TQROM 119
#define VRC7 85

#define MIRROR	0x01
#define SRAM_	0x02
#define TRAINER	0x04
#define SCREEN4	0x08
#define VS		0x10

extern char rom_is_compressed;
extern char ewram_owner_is_sram;
extern char sprite_vram_in_use;
extern char do_not_decompress;
extern char do_not_reset_all;

void redecompress(void);
//static void read_rom_header(u8 *nesheader);
//static int get_prg_bank_size(int mapper);
void loadcart(int rom_number, int emu_flags, int called_from);
void init_cache(u8* nes_header, int called_from);
void bigchr_setup(u8 *chr_base, int chr_1k_pages, int keep);
extern u8 *mmc5_mem;
void mmc5_restore(void);
void mapper40_restore(void);
void mmc2_restore(void);
#define MMC5_RAM_EXTRA 0x6000	//MMC5 PRG RAM chip 0 banks 1-3 (loadcart.c)
#define MMC5_CHIP0_MASK mapperstate[33]	//(m5_chip0mask in map5.s)
#define MMC5_SAVE_COUNTDOWN mapperstate[34]	//(mmc5_save_countdown in equates.h)
u8 *mmc5_chip0_extra(void);
void mmc5_set_chip0_mask(void);
int bigchr_page(int real);
void bigchr_encode(void);
void bigchr_decode(void);
void stop_dma_interrupts(void);
void resume_interrupts(void);
void swapmem (u32* A, u32*B, u32 Asize);
void simpleswap (void* a_in, void* b_in, u32 size);

void setup_cheatfinder(u8 *cache_end_of_rom, int mode);

#ifdef __cplusplus
}
#endif

#endif
