#include <stdint.h>

#define UART_BASE       0x50000000u
#define UART_TX_DATA    (UART_BASE + 0x00u)
#define UART_RX_DATA    (UART_BASE + 0x04u)
#define UART_STATUS     (UART_BASE + 0x08u)
#define UART_CTRL       (UART_BASE + 0x0Cu)
#define UART_IRQ_STATUS (UART_BASE + 0x14u)

#define SOC_CTRL_BASE   0x30000000u
#define POWER_CTRL      (SOC_CTRL_BASE + 0x40u)
#define POWER_ACTIVE    (SOC_CTRL_BASE + 0x48u)
#define POWER_IDLE      (SOC_CTRL_BASE + 0x4Cu)
#define POWER_ASCON     (SOC_CTRL_BASE + 0x50u)
#define POWER_WAKE      (SOC_CTRL_BASE + 0x54u)
#define ASCON_BASE      0x20000000u

#define ASCON_STATUS     (ASCON_BASE + 0x004u)
#define ASCON_CONTEXT_SEL (ASCON_BASE + 0x008u)
#define ASCON_MODE       (ASCON_BASE + 0x000u)
#define ASCON_CTRL       (ASCON_BASE + 0x020u)
#define ASCON_KEY_0      (ASCON_BASE + 0x010u)
#define ASCON_NONCE_0    (ASCON_BASE + 0x024u)
#define ASCON_PTEXT_0    (ASCON_BASE + 0x034u)
#define ASCON_DATA_LEN   (ASCON_BASE + 0x03Cu)
#define ASCON_CTEXT_0    (ASCON_BASE + 0x040u)
#define ASCON_CTEXT_1    (ASCON_BASE + 0x044u)
#define ASCON_TAG_0      (ASCON_BASE + 0x048u)
#define ASCON_TAG_1      (ASCON_BASE + 0x04Cu)
#define ASCON_TAG_2      (ASCON_BASE + 0x050u)
#define ASCON_TAG_3      (ASCON_BASE + 0x054u)
#define ASCON_TAG_IN_0   (ASCON_BASE + 0x128u)
#define ASCON_DMA_SRC    (ASCON_BASE + 0x100u)
#define ASCON_DMA_DST    (ASCON_BASE + 0x104u)
#define ASCON_DMA_LEN    (ASCON_BASE + 0x108u)
#define ASCON_DMA_BURST  (ASCON_BASE + 0x114u)
#define ASCON_DMA_COH_CTRL (ASCON_BASE + 0x158u)

#define ASCON_CTRL_KAT   (1u << 4)
#define ASCON_STATUS_KAT_PASS (1u << 11)
#define ASCON_STATUS_KAT_FAIL (1u << 12)
#define ASCON_STATUS_DONE     (1u << 1)
#define ASCON_STATUS_TAG_FAIL (1u << 6)
#define ASCON_STATUS_DMA_ERROR (1u << 5)
#define ASCON_STATUS_DMA_DONE  (1u << 3)

#define FRAME_SOF_REQ   0xA5u
#define FRAME_SOF_RESP  0x5Au
#define OP_ENCRYPT      0u
#define OP_DECRYPT      1u
#define OP_POWER_MODE   2u
#define OP_METRICS      3u
#define OP_COUNTER_CLEAR 4u
#define OP_DMA_ENCRYPT   5u
#define OP_DMA_DECRYPT   6u
#define RESP_OK         0u
#define RESP_BAD_FRAME  1u
#define RESP_TAG_FAIL   2u
#define RESP_TIMEOUT    3u
#define MAX_PAYLOAD     16u
#define DMA_MAX_PAYLOAD 8192u

/* Reserved now so the linker/DMEM contract is verified before long-frame
 * protocol handling is enabled in Phase 2B. */
static uint8_t dma_input_buffer[DMA_MAX_PAYLOAD]
    __attribute__((section(".dma_buffers"), aligned(16), used));
static uint8_t dma_output_buffer[DMA_MAX_PAYLOAD + 16u]
    __attribute__((section(".dma_buffers"), aligned(16), used));

#define MSTATUS_MIE     (1u << 3)
#define MIE_MEIE        (1u << 11)

static volatile uint32_t rx_wake_count;

static inline void mmio_write(uint32_t address, uint32_t value)
{
    *(volatile uint32_t *)address = value;
}

static inline uint32_t mmio_read(uint32_t address)
{
    return *(volatile uint32_t *)address;
}

static inline void csr_write_mtvec(uint32_t value)
{
    __asm__ volatile ("csrw mtvec, %0" :: "r"(value));
}

static inline void csr_set_mie(uint32_t value)
{
    __asm__ volatile ("csrs mie, %0" :: "r"(value));
}

static inline void csr_set_mstatus(uint32_t value)
{
    __asm__ volatile ("csrs mstatus, %0" :: "r"(value));
}

static void uart_putc(char value)
{
    while ((mmio_read(UART_STATUS) & (1u << 1)) != 0u) {
    }
    mmio_write(UART_TX_DATA, (uint32_t)(uint8_t)value);
}

static void uart_puts(const char *text)
{
    while (*text != '\0') {
        uart_putc(*text++);
    }
}

static void uart_put_hex32(uint32_t value)
{
    static const char hex[] = "0123456789ABCDEF";
    uint32_t shift;

    for (shift = 28u;; shift -= 4u) {
        uart_putc(hex[(value >> shift) & 0xFu]);
        if (shift == 0u)
            break;
    }
}

static void uart_report_kat_failure(uint32_t result)
{
    uart_puts("HELLO KAT FAIL R=");
    uart_put_hex32(result);
    uart_puts(" S=");
    uart_put_hex32(mmio_read(ASCON_STATUS));
    uart_puts(" C=");
    uart_put_hex32(mmio_read(ASCON_CTEXT_0));
    uart_put_hex32(mmio_read(ASCON_CTEXT_1));
    uart_puts(" T=");
    uart_put_hex32(mmio_read(ASCON_TAG_0));
    uart_put_hex32(mmio_read(ASCON_TAG_1));
    uart_put_hex32(mmio_read(ASCON_TAG_2));
    uart_put_hex32(mmio_read(ASCON_TAG_3));
    uart_puts("\r\n");
}

static uint8_t uart_getc_blocking(void)
{
    while ((mmio_read(UART_STATUS) & (1u << 2)) != 0u) {
    }
    return (uint8_t)mmio_read(UART_RX_DATA);
}

static uint32_t uart_rx_empty(void)
{
    return mmio_read(UART_STATUS) & (1u << 2);
}

static inline void cpu_wfi(void)
{
    __asm__ volatile ("wfi");
}

static uint32_t eco_mode_enabled(void)
{
    return mmio_read(POWER_CTRL) & 1u;
}

static uint16_t crc16_update(uint16_t crc, uint8_t value)
{
    uint32_t bit;
    crc ^= (uint16_t)value << 8;
    for (bit = 0u; bit < 8u; bit++)
        crc = (crc & 0x8000u) ? (uint16_t)((crc << 1) ^ 0x1021u) : (uint16_t)(crc << 1);
    return crc;
}

static uint32_t load_be32(const uint8_t *bytes)
{
    return ((uint32_t)bytes[0] << 24) | ((uint32_t)bytes[1] << 16) |
           ((uint32_t)bytes[2] << 8) | (uint32_t)bytes[3];
}

static void store_be32(uint8_t *bytes, uint32_t value)
{
    bytes[0] = (uint8_t)(value >> 24);
    bytes[1] = (uint8_t)(value >> 16);
    bytes[2] = (uint8_t)(value >> 8);
    bytes[3] = (uint8_t)value;
}

static void write_words(uint32_t base, const uint8_t *bytes)
{
    uint32_t word;
    for (word = 0u; word < 4u; word++)
        mmio_write(base + word * 4u, load_be32(bytes + word * 4u));
}

static void read_words(uint32_t base, uint8_t *bytes)
{
    uint32_t word;
    for (word = 0u; word < 4u; word++)
        store_be32(bytes + word * 4u, mmio_read(base + word * 4u));
}

static void write_payload(const uint8_t *bytes)
{
    mmio_write(ASCON_PTEXT_0, load_be32(bytes));
    mmio_write(ASCON_PTEXT_0 + 4u, load_be32(bytes + 4u));
    mmio_write(ASCON_BASE + 0x068u, load_be32(bytes + 8u));
    mmio_write(ASCON_BASE + 0x06Cu, load_be32(bytes + 12u));
}

static void read_payload(uint8_t *bytes)
{
    store_be32(bytes, mmio_read(ASCON_CTEXT_0));
    store_be32(bytes + 4u, mmio_read(ASCON_CTEXT_0 + 4u));
    store_be32(bytes + 8u, mmio_read(ASCON_BASE + 0x070u));
    store_be32(bytes + 12u, mmio_read(ASCON_BASE + 0x074u));
}

static void provision_demo_keys(void)
{
    static const uint8_t key0[16] = {
        0x00u, 0x01u, 0x02u, 0x03u, 0x04u, 0x05u, 0x06u, 0x07u,
        0x08u, 0x09u, 0x0Au, 0x0Bu, 0x0Cu, 0x0Du, 0x0Eu, 0x0Fu
    };
    static const uint8_t key1[16] = {
        0x10u, 0x11u, 0x12u, 0x13u, 0x14u, 0x15u, 0x16u, 0x17u,
        0x18u, 0x19u, 0x1Au, 0x1Bu, 0x1Cu, 0x1Du, 0x1Eu, 0x1Fu
    };

    mmio_write(ASCON_CONTEXT_SEL, 0u);
    write_words(ASCON_KEY_0, key0);
    mmio_write(ASCON_CONTEXT_SEL, 1u);
    write_words(ASCON_KEY_0, key1);
}

static void ascon_prepare_direct_transaction(void)
{
    uint32_t settle;

    /*
     * Give every software-driven request an explicit controller boundary.
     * This is especially important when a packet switches context after the
     * boot KAT or a prior request: no stale controller state can own the next
     * start pulse. The direct packet path is a functional bring-up path, so
     * the few setup cycles are preferable to carrying state across requests.
     */
    mmio_write(ASCON_CTRL, 2u);
    for (settle = 0u; settle < 8u; settle++)
        (void)mmio_read(ASCON_STATUS);
}

static uint32_t ascon_crypt(uint8_t context, uint8_t decrypt, uint8_t length,
                            const uint8_t nonce[16], const uint8_t input[16],
                            const uint8_t input_tag[16], uint8_t output[16],
                            uint8_t output_tag[16])
{
    uint32_t timeout = 100000u;

    ascon_prepare_direct_transaction();
    mmio_write(ASCON_CONTEXT_SEL, context);
    mmio_write(ASCON_MODE, decrypt ? 2u : 0u);
    write_words(ASCON_NONCE_0, nonce);
    write_payload(input);
    if (decrypt)
        write_words(ASCON_TAG_IN_0, input_tag);
    mmio_write(ASCON_DATA_LEN, (uint32_t)length);
    mmio_write(ASCON_CTRL, 1u);

    while (timeout-- != 0u) {
        uint32_t status = mmio_read(ASCON_STATUS);
        if ((status & ASCON_STATUS_DONE) != 0u) {
            if ((status & ASCON_STATUS_TAG_FAIL) != 0u)
                return RESP_TAG_FAIL;
            read_payload(output);
            read_words(ASCON_TAG_0, output_tag);
            return RESP_OK;
        }
    }
    return RESP_TIMEOUT;
}

static void uart_put_crc_byte(uint8_t value, uint16_t *crc)
{
    uart_putc((char)value);
    *crc = crc16_update(*crc, value);
}

static void send_response(uint8_t status, uint8_t stream, uint8_t opcode,
                          uint8_t length, const uint8_t data[16],
                          const uint8_t tag[16])
{
    uint16_t crc = 0xFFFFu;
    uint32_t index;

    uart_putc((char)FRAME_SOF_RESP);
    uart_put_crc_byte(status, &crc);
    uart_put_crc_byte(stream, &crc);
    uart_put_crc_byte(opcode, &crc);
    uart_put_crc_byte(length, &crc);
    for (index = 0u; index < length; index++)
        uart_put_crc_byte(data[index], &crc);
    if (status == RESP_OK && opcode == OP_ENCRYPT)
        for (index = 0u; index < 16u; index++)
            uart_put_crc_byte(tag[index], &crc);
    uart_putc((char)(crc >> 8));
    uart_putc((char)crc);
}

/* Long DMA frames carry a 16-bit length; the direct 1--16 byte protocol
 * remains byte-compatible for first-board bring-up. */
static void send_dma_response(uint8_t status, uint8_t stream, uint8_t opcode,
                              uint16_t length, const uint8_t *data,
                              const uint8_t tag[16])
{
    uint16_t crc = 0xFFFFu;
    uint32_t index;

    uart_putc((char)FRAME_SOF_RESP);
    uart_put_crc_byte(status, &crc);
    uart_put_crc_byte(stream, &crc);
    uart_put_crc_byte(opcode, &crc);
    uart_put_crc_byte((uint8_t)(length >> 8), &crc);
    uart_put_crc_byte((uint8_t)length, &crc);
    for (index = 0u; index < length; index++)
        uart_put_crc_byte(data[index], &crc);
    if (status == RESP_OK && opcode == OP_DMA_ENCRYPT)
        for (index = 0u; index < 16u; index++)
            uart_put_crc_byte(tag[index], &crc);
    uart_putc((char)(crc >> 8));
    uart_putc((char)crc);
}

static uint32_t ascon_dma_crypt(uint8_t context, uint8_t decrypt,
                                uint16_t length, const uint8_t nonce[16],
                                const uint8_t input_tag[16])
{
    uint32_t timeout = 2000000u;

    /* KAT and the direct path can leave completion/output-valid state visible
     * to the DMA controller.  Begin every DMA request at the same explicit
     * controller boundary used by software-driven transactions. */
    ascon_prepare_direct_transaction();
    mmio_write(ASCON_CONTEXT_SEL, context);
    mmio_write(ASCON_MODE, decrypt ? 2u : 0u);
    write_words(ASCON_NONCE_0, nonce);
    if (decrypt)
        write_words(ASCON_TAG_IN_0, input_tag);
    mmio_write(ASCON_DMA_SRC, (uint32_t)(uintptr_t)dma_input_buffer);
    mmio_write(ASCON_DMA_DST, (uint32_t)(uintptr_t)dma_output_buffer);
    mmio_write(ASCON_DMA_LEN, length);
    mmio_write(ASCON_DMA_BURST, 15u);
    /* DMA reads firmware-staged input and later writes an output that the CPU
     * immediately serializes. Snoop dirty source lines and invalidate the
     * destination lines so neither operation observes stale D-cache data. */
    mmio_write(ASCON_DMA_COH_CTRL, 3u);
    mmio_write(ASCON_CTRL, 5u); /* START | DMA_EN */

    while (timeout-- != 0u) {
        uint32_t status = mmio_read(ASCON_STATUS);
        if ((status & ASCON_STATUS_DMA_DONE) != 0u) {
            if ((status & ASCON_STATUS_TAG_FAIL) != 0u)
                return RESP_TAG_FAIL;
            if ((status & ASCON_STATUS_DMA_ERROR) != 0u)
                return RESP_TIMEOUT;
            return RESP_OK;
        }
    }
    return RESP_TIMEOUT;
}

static __attribute__((noinline)) void process_dma_frame(uint8_t stream,
                                                         uint8_t opcode,
                                                         uint16_t crc)
{
    uint16_t length;
    uint16_t received_crc;
    uint8_t nonce[16] = {0};
    uint8_t tag_in[16] = {0};
    uint8_t zero_tag[16] = {0};
    uint32_t index;
    uint32_t result;

    length = (uint16_t)uart_getc_blocking() << 8;
    crc = crc16_update(crc, (uint8_t)(length >> 8));
    length |= uart_getc_blocking();
    crc = crc16_update(crc, (uint8_t)length);
    for (index = 0u; index < 16u; index++) {
        nonce[index] = uart_getc_blocking();
        crc = crc16_update(crc, nonce[index]);
    }
    for (index = 0u; index < length; index++) {
        uint8_t value = uart_getc_blocking();
        crc = crc16_update(crc, value);
        if (index < DMA_MAX_PAYLOAD)
            dma_input_buffer[index] = value;
    }
    if (opcode == OP_DMA_DECRYPT) {
        for (index = 0u; index < 16u; index++) {
            tag_in[index] = uart_getc_blocking();
            crc = crc16_update(crc, tag_in[index]);
        }
    }
    received_crc = (uint16_t)uart_getc_blocking() << 8;
    received_crc |= uart_getc_blocking();

    if (length == 0u || length > DMA_MAX_PAYLOAD || stream > 3u ||
        crc != received_crc) {
        send_dma_response(RESP_BAD_FRAME, stream, opcode, 0u,
                          dma_output_buffer, zero_tag);
        return;
    }

    result = ascon_dma_crypt(stream >> 1, opcode == OP_DMA_DECRYPT,
                             length, nonce, tag_in);
    if (result != RESP_OK) {
        /* DMA decrypt never releases a candidate plaintext. */
        send_dma_response((uint8_t)result, stream, opcode, 0u,
                          dma_output_buffer, zero_tag);
        return;
    }
    send_dma_response(RESP_OK, stream, opcode, length, dma_output_buffer,
                      dma_output_buffer + length);
}

static void process_frame(void)
{
    uint8_t stream;
    uint8_t opcode;
    uint8_t length;
    uint8_t nonce[16] = {0};
    uint8_t input[16] = {0};
    uint8_t tag_in[16] = {0};
    uint8_t output[16] = {0};
    uint8_t tag_out[16] = {0};
    uint16_t crc = 0xFFFFu;
    uint16_t received_crc;
    uint32_t index;
    uint32_t result;

    stream = uart_getc_blocking(); crc = crc16_update(crc, stream);
    opcode = uart_getc_blocking(); crc = crc16_update(crc, opcode);
    if (opcode == OP_DMA_ENCRYPT || opcode == OP_DMA_DECRYPT) {
        process_dma_frame(stream, opcode, crc);
        return;
    }
    length = uart_getc_blocking(); crc = crc16_update(crc, length);
    for (index = 0u; index < 16u; index++) {
        nonce[index] = uart_getc_blocking();
        crc = crc16_update(crc, nonce[index]);
    }
    for (index = 0u; index < length; index++) {
        uint8_t value = uart_getc_blocking();
        crc = crc16_update(crc, value);
        if (index < MAX_PAYLOAD)
            input[index] = value;
    }
    if (opcode == OP_DECRYPT) {
        for (index = 0u; index < 16u; index++) {
            tag_in[index] = uart_getc_blocking();
            crc = crc16_update(crc, tag_in[index]);
        }
    }
    received_crc = (uint16_t)uart_getc_blocking() << 8;
    received_crc |= uart_getc_blocking();

    if (length == 0u || length > MAX_PAYLOAD || stream > 3u || opcode > OP_COUNTER_CLEAR || crc != received_crc) {
        send_response(RESP_BAD_FRAME, stream, opcode, 0u, output, tag_out);
        return;
    }

    if (opcode == OP_POWER_MODE) {
        mmio_write(POWER_CTRL, input[0] & 1u);
        output[0] = input[0] & 1u;
        send_response(RESP_OK, stream, opcode, 1u, output, tag_out);
        return;
    }

    if (opcode == OP_METRICS) {
        store_be32(output,      mmio_read(POWER_ACTIVE));
        store_be32(output + 4u, mmio_read(POWER_IDLE));
        store_be32(output + 8u, mmio_read(POWER_ASCON));
        store_be32(output + 12u, mmio_read(POWER_WAKE));
        send_response(RESP_OK, stream, opcode, 16u, output, tag_out);
        return;
    }

    if (opcode == OP_COUNTER_CLEAR) {
        mmio_write(POWER_CTRL, (mmio_read(POWER_CTRL) & 1u) | 2u);
        /* Start the next measurement interval with a fresh UART wake event. */
        mmio_write(UART_IRQ_STATUS, 1u << 1);
        send_response(RESP_OK, stream, opcode, 0u, output, tag_out);
        return;
    }

    result = ascon_crypt(stream >> 1, opcode == OP_DECRYPT, length,
                         nonce, input, tag_in, output, tag_out);
    if (result != RESP_OK) {
        /* No candidate plaintext is transmitted on an authentication failure. */
        send_response((uint8_t)result, stream, opcode, 0u, output, tag_out);
        return;
    }
    send_response(RESP_OK, stream, opcode, length, output, tag_out);
}

static uint32_t ascon_kat_selftest(void)
{
    uint32_t timeout = 10000u;

    mmio_write(ASCON_CTRL, ASCON_CTRL_KAT);
    while (timeout-- != 0u) {
        uint32_t status = mmio_read(ASCON_STATUS);
        if ((status & ASCON_STATUS_KAT_PASS) != 0u)
            return 0u;
        if ((status & ASCON_STATUS_KAT_FAIL) != 0u)
            return 1u;
    }
    return 2u;
}

void irq_handler(void)
{
    /*
     * RX IRQ remains useful as an observability/wake counter.  Frame intake
     * itself deliberately polls the FIFO below: an edge-only "FIFO became
     * non-empty" interrupt can otherwise be acknowledged immediately before
     * WFI, leaving received bytes queued with no second edge to wake the CPU.
     */
    mmio_write(UART_IRQ_STATUS, 1u << 1);
    rx_wake_count++;
}

extern void trap_handler(void);

int main(void)
{
    uint32_t kat_result;

    /* ECO is the reset default; writing it makes the firmware contract explicit. */
    mmio_write(POWER_CTRL, 1u);

    csr_write_mtvec((uint32_t)trap_handler);
    /* RX IRQ remains available for activity accounting. The CPU uses the
     * separate FIFO-level wake path before it executes WFI. */
    mmio_write(UART_CTRL, 1u << 1);

    // Prove the cryptographic engine before advertising gateway readiness.
    kat_result = ascon_kat_selftest();

#ifdef H3_KAT_ONLY
    if (kat_result == 0u)
        uart_puts("ASCON KAT PASS\r\n");
    else
        uart_puts("ASCON KAT FAIL\r\n");
#else
    // Fits the first boot indication in one peripheral transaction.
    if (kat_result == 0u)
        uart_puts("HELLO KAT PASS\r\n");
    else
        uart_report_kat_failure(kat_result);
#endif

    if (kat_result == 0u)
        provision_demo_keys();

    for (;;) {
        if (uart_rx_empty() != 0u) {
            /* ECO freezes the CPU pipeline between frames. PERF deliberately
             * polls, providing the same functional protocol with a distinct
             * switching workload for counter and Vivado-power comparison. */
            if (eco_mode_enabled() != 0u)
                cpu_wfi();
        } else if (uart_getc_blocking() == FRAME_SOF_REQ) {
            process_frame();
        }
    }
}
