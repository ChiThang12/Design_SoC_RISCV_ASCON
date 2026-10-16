# 02 - KIẾN TRÚC VI MẠCH HỆ THỐNG (SYSTEM ARCHITECTURE)

## 1. Sơ Đồ Khối Toàn Hệ Thống SoC (System Block Diagram)

SoC được thiết kế theo kiến trúc chuẩn AXI4 với 3 Master chính và 6 Slave ngoại vi/bộ nhớ:

```mermaid
graph TD
    subgraph Core_Subsystem [Dual-Core Processing Cluster]
        CPU0[RISC-V Core 0 - Hart 0]
        CPU1[RISC-V Core 1 - Hart 1]
        IC0[L1 ICache 0]
        IC1[L1 ICache 1]
        DC0[L1 DCache 0 - MESI]
        DC1[L1 DCache 1 - MESI]
        SNP_ARB[Snoop Arbiter 3-to-1]
        SNP_BUS[Snoop Bus 2-Way]
    end

    subgraph ASCON_Subsystem [Multi-Context ASCON AEAD Accelerator]
        ASCON_IP[ASCON Core + CRF Registers]
        ASCON_DMA[Selective Coherent DMA Engine]
        CONV64[AXI 64-to-32 Width Converter]
    end

    subgraph Interconnect [AXI4 Crossbar 3M x 6S]
        XBAR[axi4_crossbar_3m6s]
    end

    subgraph Memory_And_Peripherals [Memory & Peripheral Slaves]
        S0[S0: IMEM - 64 KB]
        S1[S1: DMEM - 64 KB]
        S2[S2: ASCON MMIO - 4 KB]
        S3[S3: SoC Ctrl / Stats - 4 KB]
        S4[S4: CLINT - 64 KB]
        S5[S5: UART - 4 KB]
    end

    CPU0 --> IC0
    CPU0 --> DC0
    CPU1 --> IC1
    CPU1 --> DC1

    DC0 <--> SNP_BUS
    DC1 <--> SNP_BUS
    SNP_BUS <--> SNP_ARB

    IC0 & IC1 -->|ICache Mux| M0[M0: ICache Master]
    DC0 & DC1 -->|DCache Mux| M1[M1: DCache Master]
    ASCON_DMA -->|64-bit Master| CONV64 --> M2[M2: ASCON DMA Master]
    ASCON_DMA <-->|DC_SNOOP| SNP_ARB

    M0 --> XBAR
    M1 --> XBAR
    M2 --> XBAR

    XBAR --> S0
    XBAR --> S1
    XBAR --> S2
    XBAR --> S3
    XBAR --> S4
    XBAR --> S5
```

---

## 2. Bản Đồ Bộ Nhớ Hệ Thống (Memory Map)

Hệ thống phân bổ không gian địa chỉ 32-bit rõ ràng, hỗ trợ đầy đủ các vùng nhớ và thanh ghi ngoại vi:

| Slave Port | Tên Khối | Địa Chỉ Bắt Đầu (Base) | Kích Thước (Size) | Mask AXI | Mô Tả Chức Năng |
| :---: | :--- | :---: | :---: | :---: | :--- |
| **S0** | **IMEM (Instruction RAM)** | `0x0000_0000` | 64 KB | `0xFFFF_0000` | Chứa mã thực thi (Text segment) của chương trình RISC-V |
| **S1** | **DMEM (Data RAM)** | `0x1000_0000` | 64 KB | `0xFFFF_0000` | Chứa Data, BSS, Heap, Stack và Buffer dữ liệu Plaintext/Ciphertext |
| **S2** | **ASCON MMIO** | `0x2000_0000` | 4 KB | `0xFFFF_F000` | Thanh ghi điều khiển ASCON, chọn Context, Key, Nonce, DMA Control |
| **S3** | **SoC Controller** | `0x3000_0000` | 4 KB | `0xFFFF_F000` | Bộ đếm chu kỳ hiệu năng, thống kê Cache Hit/Miss, Soft Reset |
| **S4** | **CLINT** | `0x4000_0000` | 64 KB | `0xFFFF_0000` | Bộ đếm thời gian chuẩn RISC-V (`mtime`, `mtimecmp`), Timer/SW IRQ |
| **S5** | **UART** | `0x5000_0000` | 4 KB | `0xFFFF_F000` | Giao tiếp truyền nhận nối tiếp Tx/Rx với Host/Laptop |

---

## 3. Kiến Trúc Bộ Tăng Tốc ASCON Đa Ngữ Cảnh (ASCON-CRF IP)

### 3.1. Context Register File (CRF) & Active-Context Latch
* **Context Register File:** Tích hợp các bank thanh ghi độc lập phần cứng (Key 128b, Nonce 128b, Mode, State 320b, AD Metadata).
* **Active-Context Latch:** Khi CPU hoặc DMA phát lệnh `START`, chỉ số Context ID hiện tại sẽ được chốt (latched) vào thanh ghi nội bộ của ASCON Core.
  * *Lợi ích:* Đảm bảo tính toàn vẹn dữ liệu (Race condition free). Nếu firmware chuyển đổi `CONTEXT_SEL` sang cảm biến khác khi Core đang bận mã hóa, phiên mã hóa hiện tại hoàn toàn không bị ảnh hưởng hay xáo trộn dữ liệu.

### 3.2. Đường Ống Tăng Tốc DMA Read-Ahead & 64-bit FIFO
* **2-Entry 128-bit Read-Ahead Skid Buffer:** Khi DMA đọc dữ liệu từ RAM, dữ liệu được nạp trước vào Skid Buffer; khi Core hoàn thành 1 block, block tiếp theo được bơm vào ngay lập tức trong **0 chu kỳ chờ**.
* **64-bit Write Path:** Tránh điểm nghẽn tuần tự hóa 32-bit, cho phép ghép 2 nhịp 64-bit thành 1 khối ASCON 128-bit hoàn chỉnh.
* **Độ trễ xuất khối (Block Output Gap):** Chỉ mất **4 chu kỳ** giữa các khối dữ liệu liên tiếp.

---

## 4. Giao Thức Cache Coherency MESI & Selective Coherent DMA

```text
               +-------------------+
               |  CPU 0 (Core 0)   |
               +---------+---------+
                         |
                 +-------v-------+
                 | L1 DCache 0   | <-----+
                 | (MESI Protocol|       |
                 +-------+-------+       | Direct C2C Forwarding
                         |               | (8 cycles fill)
                 +-------v-------+       |
                 | 2-Way Snoop   | <-----+
                 | Bus & Arbiter |
                 +-------+-------+
                         |
                 +-------v-------+
                 | L1 DCache 1   |
                 | (MESI Protocol|
                 +-------+-------+
                         |
               +---------+---------+
               |  CPU 1 (Core 1)   |
               +-------------------+
```

1. **4 Trạng thái MESI:**
   * **M (Modified):** Dữ liệu trong cache đã sửa đổi, bộ nhớ chính chưa cập nhật.
   * **E (Exclusive):** Dữ liệu duy nhất trong cache này, khớp với bộ nhớ chính.
   * **S (Shared):** Dữ liệu có mặt ở cả 2 cache CPU.
   * **I (Invalid):** Dòng cache không hợp lệ.
2. **Direct Cache-to-Cache (C2C) Forwarding:**
   * Khi Core 1 hoặc DMA cần đọc một địa chỉ đang nằm ở trạng thái `M` trong DCache 0, Snoop Bus kích hoạt chuyển trực tiếp dữ liệu từ DCache 0 sang (chỉ mất **8 chu kỳ**) thay vì phải xả về RAM rồi nạp lại (**tốn 20-30 chu kỳ**).
3. **Selective Coherent DMA:**
   * ASCON DMA phát tín hiệu snoop read/invalidate trực tiếp vào Snoop Arbiter, đảm bảo không bao giờ đọc phải dữ liệu cũ (stale data) do CPU vừa ghi vào cache.
