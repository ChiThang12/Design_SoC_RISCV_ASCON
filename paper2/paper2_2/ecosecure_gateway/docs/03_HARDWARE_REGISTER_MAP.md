# 03 - TẬP THANH GHI PHẦN CỨNG & HƯỚNG DẪN LẬP TRÌNH (REGISTER MAP & DRIVER API)

## 1. Bản Đồ Thanh Ghi Bộ Tăng Tốc ASCON (Base: `0x2000_0000`)

Toàn bộ thanh ghi điều khiển, chọn ngữ cảnh, khóa và cấu hình DMA được ánh xạ vào vùng nhớ 4 KB từ `0x2000_0000`:

| Offset | Tên Thanh Ghi | Thuộc Tính | Bitfields / Giá Trị Mặc Định | Mô Tả Chức Năng |
| :---: | :--- | :---: | :--- | :--- |
| `0x000` | **`ASCON_CTRL`** | R/W | `[0]`: Core Start<br>`[1]`: Core Reset<br>`[2]`: DMA Enable (1=DMA, 0=CPU Direct)<br>`[3]`: Zeroize All Contexts | Thanh ghi điều khiển chính của IP |
| `0x004` | **`ASCON_STATUS`** | RO | `[0]`: Core Ready<br>`[1]`: Core Busy<br>`[2]`: Core Done<br>`[3]`: Tag Match (1=Hợp lệ, 0=Giả mạo)<br>`[4]`: DMA Busy<br>`[5]`: DMA Done<br>`[6]`: DMA Error | Trạng thái hoạt động và cờ hoàn thành |
| `0x008` | **`ASCON_CONTEXT_SEL`** | R/W | `[1:0]`: Context ID (`0`, `1`, `2`, `3`) | **Thanh ghi chọn Security Context phần cứng** |
| `0x00C` | **`ASCON_MODE`** | R/W | `[0]`: ASCON-128a profile<br>`[1]`: 0=Encrypt, 1=Decrypt<br>`[2]`: Có Associated Data (AD) | Chế độ mã hóa / giải mã |
| `0x010` | **`ASCON_MSG_LEN`** | R/W | `[31:0]`: Chiều dài bản tin (Bytes) | Độ dài payload (ví dụ 128, 256, 1024...) |
| `0x014` | **`ASCON_AD_LEN`** | R/W | `[31:0]`: Chiều dài Associated Data (Bytes) | Độ dài dữ liệu xác thực kèm theo (AD) |
| `0x020` | **`ASCON_KEY_0`** | WO | `[31:0]`: Key[31:0] | Khóa mật mã Word 0 (Write-Only, Read trả về 0) |
| `0x024` | **`ASCON_KEY_1`** | WO | `[31:0]`: Key[63:32] | Khóa mật mã Word 1 |
| `0x028` | **`ASCON_KEY_2`** | WO | `[31:0]`: Key[95:64] | Khóa mật mã Word 2 |
| `0x02C` | **`ASCON_KEY_3`** | WO | `[31:0]`: Key[127:96] | Khóa mật mã Word 3 |
| `0x030` | **`ASCON_NONCE_0`** | R/W | `[31:0]`: Nonce[31:0] | Số ngẫu nhiên Nonce Word 0 |
| `0x034` | **`ASCON_NONCE_1`** | R/W | `[31:0]`: Nonce[63:32] | Nonce Word 1 |
| `0x038` | **`ASCON_NONCE_2`** | R/W | `[31:0]`: Nonce[95:64] | Nonce Word 2 |
| `0x03C` | **`ASCON_NONCE_3`** | R/W | `[31:0]`: Nonce[127:96] | Nonce Word 3 |
| `0x040` | **`ASCON_TAG_0`** | RO | `[31:0]`: Tag[31:0] | Authentication Tag đầu ra Word 0 |
| `0x044` | **`ASCON_TAG_1`** | RO | `[31:0]`: Tag[63:32] | Tag Word 1 |
| `0x048` | **`ASCON_TAG_2`** | RO | `[31:0]`: Tag[95:64] | Tag Word 2 |
| `0x04C` | **`ASCON_TAG_3`** | RO | `[31:0]`: Tag[127:96] | Tag Word 3 |
| `0x080` | **`ASCON_DMA_SRC`** | R/W | `[31:0]`: Địa chỉ RAM nguồn | Địa chỉ buffer đọc Plaintext / Ciphertext |
| `0x084` | **`ASCON_DMA_DST`** | R/W | `[31:0]`: Địa chỉ RAM đích | Địa chỉ buffer ghi kết quả |
| `0x088` | **`ASCON_DMA_LEN`** | R/W | `[31:0]`: Số byte truyền DMA | Độ dài truyền qua DMA |
| `0x08C` | **`ASCON_DMA_CTRL`** | R/W | `[0]`: DMA Start<br>`[1]`: DMA Interrupt Enable<br>`[2]`: Coherent Snoop Enable | Kích hoạt truyền dữ liệu DMA |

---

## 2. Bản Đồ Thanh Ghi SoC Controller (Base: `0x3000_0000`)

Dùng để đọc thống kê hiệu năng phần cứng cho bài báo và báo cáo kỹ thuật:

| Offset | Tên Thanh Ghi | Thuộc Tính | Mô Tả |
| :---: | :--- | :---: | :--- |
| `0x000` | **`SOC_SYS_ID`** | RO | Trả về `0xA5C0_CAFE` (Định danh chip ASCON SoC) |
| `0x004` | **`SOC_SOFT_RST`** | WO | Ghi `1` để kích hoạt 1 chu kỳ xung reset mềm toàn hệ thống |
| `0x010` | **`SOC_ICACHE_HITS`** | RO | Tổng số lần truy xuất trúng L1 ICache (Core 0 + Core 1) |
| `0x014` | **`SOC_ICACHE_MISSES`**| RO | Tổng số lần trượt L1 ICache |
| `0x018` | **`SOC_DCACHE_HITS`** | RO | Tổng số lần trúng L1 DCache |
| `0x01C` | **`SOC_DCACHE_MISSES`**| RO | Tổng số lần trượt L1 DCache |
| `0x020` | **`SOC_DCACHE_WRITES`**| RO | Tổng số lần ghi vào L1 DCache |
| `0x030` | **`SOC_PERF_CYCLES`** | RO | Bộ đếm tổng chu kỳ hoạt động từ lúc khởi động |
| `0x034` | **`SOC_PERF_STALLS`** | RO | Số chu kỳ CPU bị stall đường ống (pipeline stall) |

---

## 3. Thư Viện Lập Trình Driver Mẫu (C Driver API)

Dưới đây là mã nguồn C chuẩn dùng để điều khiển ASCON SoC trong firmware:

```c
#ifndef ASCON_SOC_H
#define ASCON_SOC_H

#include <stdint.h>

#define ASCON_BASE      0x20000000UL
#define SOC_CTRL_BASE   0x30000000UL

// Định nghĩa con trỏ thanh ghi ASCON
#define REG_ASCON_CTRL       (*(volatile uint32_t *)(ASCON_BASE + 0x000))
#define REG_ASCON_STATUS     (*(volatile uint32_t *)(ASCON_BASE + 0x004))
#define REG_ASCON_CTX_SEL    (*(volatile uint32_t *)(ASCON_BASE + 0x008))
#define REG_ASCON_MODE       (*(volatile uint32_t *)(ASCON_BASE + 0x00C))
#define REG_ASCON_MSG_LEN    (*(volatile uint32_t *)(ASCON_BASE + 0x010))
#define REG_ASCON_AD_LEN     (*(volatile uint32_t *)(ASCON_BASE + 0x014))

#define REG_ASCON_KEY(i)     (*(volatile uint32_t *)(ASCON_BASE + 0x020 + ((i)*4)))
#define REG_ASCON_NONCE(i)   (*(volatile uint32_t *)(ASCON_BASE + 0x030 + ((i)*4)))
#define REG_ASCON_TAG(i)     (*(volatile uint32_t *)(ASCON_BASE + 0x040 + ((i)*4)))

#define REG_ASCON_DMA_SRC    (*(volatile uint32_t *)(ASCON_BASE + 0x080))
#define REG_ASCON_DMA_DST    (*(volatile uint32_t *)(ASCON_BASE + 0x084))
#define REG_ASCON_DMA_LEN    (*(volatile uint32_t *)(ASCON_BASE + 0x088))
#define REG_ASCON_DMA_CTRL   (*(volatile uint32_t *)(ASCON_BASE + 0x08C))

/**
 * @brief Chuyển đổi Security Context tức thì (1 cycle RTL / 36 cycles FW)
 */
static inline void ascon_select_context(uint8_t context_id) {
    REG_ASCON_CTX_SEL = (uint32_t)(context_id & 0x03);
}

/**
 * @brief Cấu hình Khóa và Nonce cho một Context cụ thể
 */
static inline void ascon_init_context_keys(uint8_t context_id, const uint32_t key[4], const uint32_t nonce[4]) {
    ascon_select_context(context_id);
    for (int i = 0; i < 4; i++) {
        REG_ASCON_KEY(i)   = key[i];
        REG_ASCON_NONCE(i) = nonce[i];
    }
}

/**
 * @brief Thực hiện mã hóa gói tin bằng Coherent DMA
 */
static inline int ascon_encrypt_packet_dma(uint8_t context_id, void *src_buf, void *dst_buf, uint32_t length) {
    ascon_select_context(context_id);
    
    REG_ASCON_MODE    = 0x01; // Encrypt mode, ASCON-128a
    REG_ASCON_MSG_LEN = length;
    REG_ASCON_DMA_SRC = (uint32_t)(uintptr_t)src_buf;
    REG_ASCON_DMA_DST = (uint32_t)(uintptr_t)dst_buf;
    REG_ASCON_DMA_LEN = length;
    
    // Bật DMA Start + Coherent Snoop Enable
    REG_ASCON_DMA_CTRL = 0x05; 

    // Polling cờ hoàn thành
    while (REG_ASCON_STATUS & (1 << 4)) { /* Chờ DMA hoàn thành */ }
    
    return (REG_ASCON_STATUS & (1 << 6)) ? -1 : 0; // Trả về 0 nếu thành công
}

/**
 * @brief Xóa sạch toàn bộ khóa trong phần cứng (Zeroize)
 */
static inline void ascon_zeroize_all(void) {
    REG_ASCON_CTRL = (1 << 3); // Ghi cờ ZEROIZE
}

#endif // ASCON_SOC_H
```
