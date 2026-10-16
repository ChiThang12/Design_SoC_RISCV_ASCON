/* Full-SoC lifecycle test for the ASCON two-context register bank. */
#include <stdint.h>
#include "uart.h"
#include "ascon.h"
#include "dmem_layout.h"

static int bank_is_zero(void)
{
    uint32_t value;
#define CHECK_ZERO(offset) do { ASCON_READ(offset, value); if (value != 0u) return 0; } while (0)
    CHECK_ZERO(ASCON_OFS_KEY_0);
    CHECK_ZERO(ASCON_OFS_NONCE_0);
    CHECK_ZERO(ASCON_OFS_PTEXT_0);
    CHECK_ZERO(ASCON_OFS_PTEXT_1);
    CHECK_ZERO(ASCON_OFS_PTEXT_2);
    CHECK_ZERO(ASCON_OFS_PTEXT_3);
    CHECK_ZERO(ASCON_OFS_AD_DATA_0);
    CHECK_ZERO(ASCON_OFS_AD_DATA_1);
    CHECK_ZERO(ASCON_OFS_AD_LEN);
    CHECK_ZERO(ASCON_OFS_TAG_IN_0);
#undef CHECK_ZERO
    return 1;
}

int main(void)
{
    uint32_t key_readback, status, tag0, tag1, tag2, tag3, fail_code = 0u;

    uart_init(UART_DIV_115200_100MHZ, 0u, 0u);
    uart_puts("[ASCON-ZEROIZE]\r\n");

    ascon_select_context(0u);
    ascon_set_key(0x11111111u, 0x22222222u, 0x33333333u, 0x44444444u);
    ascon_set_nonce(0xAAAABBBB, 0xCCCCDDDD, 0xEEEEFFFF, 0x12345678u);
    ascon_set_ptext128(0x01020304u, 0x05060708u, 0x090A0B0Cu, 0x0D0E0F10u, 16u);
    ascon_set_ad(0xA0A1A2A3u, 0xA4A5A6A7u, 0u, 0u, 8u);
    ascon_set_tag_in(0xDEADBEEFu, 0xCAFEBABEu, 0x01234567u, 0x89ABCDEFu);

    ascon_select_context(1u);
    ascon_set_key(0x55555555u, 0x66666666u, 0x77777777u, 0x88888888u);
    ascon_set_nonce(0x87654321u, 0xFEDCBA98u, 0x76543210u, 0x01234567u);
    ascon_set_ptext128(0x10203040u, 0x50607080u, 0x90A0B0C0u, 0xD0E0F000u, 16u);
    ascon_set_ad(0xB0B1B2B3u, 0xB4B5B6B7u, 0u, 0u, 8u);
    ascon_set_tag_in(0x11112222u, 0x33334444u, 0x55556666u, 0x77778888u);

    /* Key is always write-only, before and after lifecycle handling. */
    ASCON_READ(ASCON_OFS_KEY_0, key_readback);
    if (key_readback != 0u) { fail_code = 0x11u; goto fail; }

    ASCON_WRITE(ASCON_OFS_CTRL, 0x8u);
    __asm__ volatile ("fence rw,rw" ::: "memory");

    ascon_select_context(0u);
    if (!bank_is_zero()) { fail_code = 0x20u; goto fail; }
    ascon_select_context(1u);
    if (!bank_is_zero()) { fail_code = 0x21u; goto fail; }

    /* A post-zeroize operation must use only the cleared state. */
    ascon_select_context(0u);
    ascon_set_mode(ASCON_MODE_128_ENC);
    ascon_clear_ad();
    ascon_set_ptext128(0u, 0u, 0u, 0u, 0u);
    ascon_core_start();
    do {
        ASCON_READ(ASCON_OFS_STATUS, status);
    } while (!(status & (ASCON_ST_CORE_DONE | ASCON_ST_CORE_ERR)));
    if (status & ASCON_ST_CORE_ERR) { fail_code = 0x30u; goto fail; }
    ascon_get_tag(&tag0, &tag1, &tag2, &tag3);
    if (tag0 != 0xF1E8DA91u || tag1 != 0xF9FBF090u ||
        tag2 != 0xCAF3E37Cu || tag3 != 0xCAD91BAEu) { fail_code = 0x31u; goto fail; }

    DMEM->RETCODE = 0u;
    uart_puts("[PASS] ascon_zeroize\r\n");
    while (1) __asm__ volatile ("nop");

fail:
    DMEM->RETCODE = fail_code ? fail_code : (uint32_t)-4;
    uart_puts("[FAIL] ascon_zeroize code=0x");
    uart_puthex32(DMEM->RETCODE);
    uart_puts("\r\n");
    while (1) __asm__ volatile ("nop");
}
