# EcoSecure Gateway — Bộ Tài Liệu Đặc Tả Thiết Kế Phần Cứng (Hardware Design Specifications)

> **Dự án:** EcoSecure Gateway — High-Throughput Selective Coherent Multi-Context ASCON Accelerator SoC  
> **Phiên bản chuẩn:** 1.0  |  **Ngày hoàn thiện:** 12/10/2026  |  **Trạng thái:** Release  
> **Quy chuẩn định dạng:** Tuân thủ 100% hướng dẫn tại [README_standard_write_spec.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/docs/README_standard_write_spec.md)

---

## 1. Mục lục bộ tài liệu đặc tả (Specifications Suite)

Bộ tài liệu này được trích xuất, phân tích và chuẩn hóa trực tiếp từ toàn bộ mã nguồn RTL tại thư mục [`src/`](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/src), bao gồm 7 tài liệu đặc tả kỹ thuật chi tiết:

| STT | File Tài Liệu | Tên Đặc Tả Hệ Thống | Module RTL Nguồn |
|:---:|:---|:---|:---|
| **00** | [00_SPEC_SOC_TOP.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/specs/00_SPEC_SOC_TOP.md) | **Đặc tả Tích Hợp Hệ Thống SoC Top-Level** | `soc_top.v`, `soc_hs.v` |
| **01** | [01_SPEC_ASCON_ACCELERATOR.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/specs/01_SPEC_ASCON_ACCELERATOR.md) | **Đặc tả Bộ Tăng Tốc ASCON-128 AEAD Đa Ngữ Cảnh** | `ascon_top.v`, `ascon_axi_slave.v`, `ascon_CORE.v`, `ascon_CONTROLLER.v`, `ascon_datapath.v` |
| **02** | [02_SPEC_ASCON_DMA_CONTROLLER.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/specs/02_SPEC_ASCON_DMA_CONTROLLER.md) | **Đặc tả Bộ Điều Khiển DMA Coherent & Chuyển Đổi Bus 64/32b** | `ascon_dma.v`, `axi_width_converter_64to32.v`, `dma_ctrl_fsm.v`, `dma_atu.v` |
| **03** | [03_SPEC_AXI4_INTERCONNECT.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/specs/03_SPEC_AXI4_INTERCONNECT.md) | **Đặc tả Ma Trận Chuyển Mạch AXI4 Crossbar 3M x 6S** | `axi4_crossbar_3m6s.v`, `axi4_addr_decoder_3m6s.v`, `axi4_master_mux_3m.v`, `axi4_decerr_slave.v` |
| **04** | [04_SPEC_L1_CACHE_AND_COHERENCE.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/specs/04_SPEC_L1_CACHE_AND_COHERENCE.md) | **Đặc tả Phân Hệ L1 Cache & Giao Thức Nhất Quán MESI Snoop** | `icache_top.v`, `dcache_top.v`, `dcache_snoop_bus_2way.v`, `dcache_snoop_arb_3to1.v` |
| **05** | [05_SPEC_RISCV_CPU_CORE.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/specs/05_SPEC_RISCV_CPU_CORE.md) | **Đặc tả Vi Kiến Trúc CPU Lõi Kép RISC-V RV32IM Pipeline** | `riscv_cpu_core_v2.v`, `src/cpu/core/*` |
| **06** | [06_SPEC_PERIPHERALS_AND_MEMORY.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/specs/06_SPEC_PERIPHERALS_AND_MEMORY.md) | **Đặc tả Ngoại Vi Hệ Thống (CLINT, UART, SoC Ctrl) & RAM** | `clint.v`, `soc_ctrl_slave.v`, `uart_top.v`, `inst_mem_axi_slave.v`, `data_mem_axi_slave.v` |

---

## 2. Bảng Tóm Tắt Bản Đồ Bộ Nhớ Hệ Thống (System Memory Map Cheat Sheet)

Hệ thống phân bổ toàn bộ không gian địa chỉ 32-bit theo chuẩn AXI4:

| Cổng Bus | Khối Phần Cứng | Địa Chỉ Bắt Đầu (Base) | Địa Chỉ Kết Thúc | Kích Thước | Mặt Nạ Mask | Quyền Truy Cập | Chức Năng Chính |
|:---:|:---|:---:|:---:|:---:|:---:|:---:|:---|
| **S0** | **IMEM** | `0x0000_0000` | `0x0000_FFFF` | 64 KB | `0xFFFF_0000` | R/W | Chứa mã thực thi nhị phân của chương trình |
| **S1** | **DMEM** | `0x1000_0000` | `0x1000_FFFF` | 64 KB | `0xFFFF_0000` | R/W | Vùng nhớ dữ liệu, Stack, Heap, và Buffer DMA |
| **S2** | **ASCON MMIO** | `0x2000_0000` | `0x2000_0FFF` | 4 KB | `0xFFFF_F000` | R/W | Khóa, Nonce, CRF Context Bank, Điều khiển DMA |
| **S3** | **SoC Control** | `0x3000_0000` | `0x3000_0FFF` | 4 KB | `0xFFFF_F000` | R/W | Bộ đếm hiệu năng, thống kê Cache, Soft Reset |
| **S4** | **CLINT** | `0x4000_0000` | `0x4000_FFFF` | 64 KB | `0xFFFF_0000` | R/W | Ngắt Timer (`mtime`, `mtimecmp`) và ngắt phần mềm |
| **S5** | **UART** | `0x5000_0000` | `0x5000_0FFF` | 4 KB | `0xFFFF_F000` | R/W | Cổng giao tiếp nối tiếp Tx/Rx với Host |

---

## 3. Kiến Trúc Bus AXI4 (3 Masters x 6 Slaves)

```mermaid
graph LR
    M0["Master 0: L1 ICache (Mux Core 0/1)"] --> XBAR["AXI4 Crossbar 3Mx6S"]
    M1["Master 1: L1 DCache (Mux Core 0/1)"] --> XBAR
    M2["Master 2: ASCON DMA (64b -> 32b)"] --> XBAR

    XBAR --> S0["Slave 0: IMEM (64 KB)"]
    XBAR --> S1["Slave 1: DMEM (64 KB)"]
    XBAR --> S2["Slave 2: ASCON MMIO (4 KB)"]
    XBAR --> S3["Slave 3: SoC Control (4 KB)"]
    XBAR --> S4["Slave 4: CLINT (64 KB)"]
    XBAR --> S5["Slave 5: UART (4 KB)"]
```

---

## 4. Các Điểm Nhấn Kiến Trúc Độc Đáo (Key Technical Innovations)
1. **Multi-Context Cryptographic Hardware (CRF):** Hỗ trợ 2 bank độc lập lưu khóa và trạng thái kèm chốt ngữ cảnh tức thời (`Active-Context Latch`), cho phép vi điều khiển phục vụ nhiều cảm biến IoT đồng thời mà không bị tráo đổi dữ liệu.
2. **Fail-Closed Authenticated Decryption:** Toàn bộ bản rõ khi giải mã được giấu trong bộ đệm nội bộ và chỉ xuất ra thanh ghi khi mã xác thực Tag 128-bit khớp 100%.
3. **Selective Coherent Snooping & Cache-to-Cache Transfer:** L1 DCache hỗ trợ giao thức MESI, kết nối kênh Snoop đường bên với ASCON DMA và hỗ trợ chuyển giao trực tiếp dữ liệu giữa 2 bộ đệm L1 DCache (C2C Forwarding) chỉ trong 3–4 chu kỳ clock.
4. **Deep Pipelined DMA Engine:** Hàng đợi FIFO sâu (512 từ đọc, 1024 từ ghi) kết hợp Skid Buffer 2-entry giúp giảm khoảng cách xuất khối liên tiếp xuống chỉ còn 4 chu kỳ xung nhịp.
