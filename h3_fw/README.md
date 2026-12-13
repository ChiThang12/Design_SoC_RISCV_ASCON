# `h3_fw` — Firmware RISC-V cho EcoSecure Gateway (`h3_gateway.c`)

Chạy `make` trong thư mục này sẽ biên dịch mã nguồn C/Assembly thành ảnh **`build/h3_gateway.hex`** để nạp vào BRAM IMEM thông qua tham số `h3_soc_top.IMEM_INIT_FILE`.

---

## 1. Luồng Khởi động & Hoạt động

1. Thiết lập mặc định chế độ tiết kiệm năng lượng **`ECO`**, bật ngắt nhận `UART RX`.
2. Kích hoạt hardware self-test **NIST ASCON-AEAD128 KAT** qua `CTRL[4]`, chờ cờ `STATUS[11]` (`KAT_PASS`) hoặc `STATUS[12]` (`KAT_FAIL`) và in ra **`HELLO KAT PASS`** qua UART.
3. Trong vòng lặp chính:
   - Ở chế độ **`ECO`**: chỉ thực thi lệnh `WFI` khi `UART RX FIFO` rỗng (nhờ đường wake mức FIFO riêng biệt tránh lost-wake race). Khi có khung gói tin đến, CPU thức dậy, kích hoạt ASCON/DMA xử lý rồi quay về `WFI`.
   - Ở chế độ **`PERF`**: polling trực tiếp trạng thái UART.
4. Hỗ trợ gói tin AEAD trực tiếp (1–16 byte) và gói tin **DMA kích thước lớn (`1 KiB` và `8 KiB`)**.

---

## 2. Giao thức Khung Gói Tin UART (115200 8N1)

- **Request:** `A5 | stream | opcode | length | nonce[16] | data[length] | tag[16 nếu decrypt] | CRC16-CCITT`
- **Response:** `5A | status | stream | opcode | length | data[length] | tag[16 nếu encrypt & OK] | CRC16-CCITT`
  - *CRC16-CCITT:* tính từ `stream` (Request) hoặc `status` (Response), giá trị khởi tạo `0xFFFF`, đa thức `0x1021`, MSB first.
  - *Ngữ cảnh:* `stream 0/1` chọn **Context 0**; `stream 2/3` chọn **Context 1**.

| Opcode | Chức năng |
| :---: | :--- |
| `0` | Mã hóa trực tiếp (1–16 byte) |
| `1` | Giải mã trực tiếp (Fail-Closed: sai Tag trả về `status = 2`, `length = 0`) |
| `2` | Chuyển chế độ nguồn qua `POWER_CTRL[0]` (`1` = ECO, `0` = PERF) |
| `3` | Đọc 4 bộ đếm PPA 32-bit big-endian (`active`, `idle`, `ascon_busy`, `wake`) |
| `4` | Xóa bộ đếm PPA (giữ nguyên chế độ ECO/PERF đang chọn) |
| `5` | Mã hóa **DMA** (`length` 16-bit big-endian: `1024` hoặc `8192` byte) |
| `6` | Giải mã **DMA** (`length` 16-bit big-endian: `1024` hoặc `8192` byte, Fail-Closed) |

| Status | Ý nghĩa |
| :---: | :--- |
| `0` | `OK` |
| `1` | `BAD_FRAME` (sai format, độ dài, stream, opcode hoặc CRC) |
| `2` | `TAG_FAIL` (xác thực thất bại — không xuất bất kỳ byte plaintext nào) |
| `3` | `TIMEOUT` |

---

## 3. Bản đồ Địa chỉ Bộ nhớ Ngoại vi (Memory Map)

| Khối ngoại vi | Địa chỉ nền (Base Address) | Ghi chú |
| :--- | :--- | :--- |
| **ASCON / DMA** | `0x2000_0000` | `CONTEXT_SEL` tại offset `0x008` |
| **SoC Ctrl & Power Monitor** | `0x3000_0000` | `POWER_CTRL = 0x3000_0040`, bộ đếm từ `0x3000_0044` |
| **CLINT (Timer / IRQ)** | `0x4000_0000` | Bộ đếm thời gian & ngắt lõi |
| **UART (115200 8N1)** | `0x5000_0000` | Giao tiếp host / cụm cảm biến |

---

## 4. Lệnh Biên dịch

```bash
# Build ảnh firmware mặc định (build/h3_gateway.hex)
make -C h3_fw clean all

# Build ảnh chỉ chạy KAT-only (dùng cho testbench tb_h3_firmware_kat)
make -C h3_fw clean all CPPFLAGS=-DH3_KAT_ONLY
```
