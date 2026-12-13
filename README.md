# EcoSecure Gateway (`H3`) — SoC RISC-V Đa Ngữ Cảnh Tích Hợp ASCON-AEAD, DMA 64-bit & Tối Ưu Năng Lượng

> **Đội thi:** VKU - CipherGate | **SBD:** `VM3.SV085`  
> **Cuộc thi:** Thiết kế Vi mạch cho Đô thị Thông minh lần 3 — Năm 2026 (Vòng Bán kết)  
> **Tên nghiên cứu nội bộ:** `H3` (các tiền tố `h3_*` trong RTL, firmware, script được giữ nguyên để tương thích toolchain)  
> **Tài liệu nguồn chuẩn:** [docs/00_PROJECT_SOURCE_OF_TRUTH.md](docs/00_PROJECT_SOURCE_OF_TRUTH.md) và [docs/08_CURRENT_PHASE_STATUS.md](docs/08_CURRENT_PHASE_STATUS.md)

---

## 1. Tổng quan Dự án

**EcoSecure Gateway** là hệ thống trên chip (**SoC**) đặt tại **tầng Edge/Gateway** của mạng Đô thị Thông minh (quan trắc môi trường, giao thông thông minh, lưới điện/chiếu sáng). Dữ liệu đã được tiền xử lý từ nhiều cụm cảm biến tập trung về Gateway sẽ được **mã hóa và xác thực tốc độ cao** bằng chuẩn mật mã nhẹ **NIST SP 800-232 (ASCON-AEAD128)** trước khi đẩy lên Cloud, đồng thời kiểm tra xác thực chặt chẽ các lệnh điều khiển chiều xuống.

### Ba điểm nhấn kỹ thuật cốt lõi
1. **ASCON Đa ngữ cảnh (2-Bank CRF + Active-Context Latch):**
   - Lưu sẵn **2 bộ cấu hình bảo mật** (Context 0 & Context 1: `Key[127:0]`, `Nonce[127:0]`, `Mode`, `Data_Len`, `AD`, `Tag`) ngay trong phần cứng.
   - Chuyển luồng chỉ bằng 1 lần ghi `CONTEXT_SEL` (`0x2000_0008`), khóa cứng ngữ cảnh đang chạy bằng thanh ghi `SNAPSHOT` khi phát `START` — **giảm 12× thao tác ghi MMIO** (`1 vs. 12`) và **tăng tốc 4.09×** ở gói tin 128 B trên 1 engine ASCON dùng chung xử lý tuần tự.
2. **Giải mã Fail-Closed (`Auth-Stage SRAM 8 KiB`):**
   - Toàn bộ dữ liệu giải mã được giữ kín trong bộ đệm xác thực nội bộ `h3_auth_stage_sram`.
   - Chỉ khi bộ so khớp phần cứng xác nhận **Tag 128-bit hợp lệ 100%**, DMA mới được phép xả Plaintext ra DMEM/UART; nếu sai Tag (`TAG_FAIL`), bộ đệm bị xóa và trả ra **0 byte plaintext**.
3. **Tiết kiệm Năng lượng theo triết lý Race-to-Idle (`AON Wake + Glitch-Free Latch-ICG`):**
   - Khi có gói tin: DMA 64-bit và lõi Sponge 320-bit (`4 rounds/cycle`) chạy toàn tốc để rút ngắn thời gian xử lý.
   - Khi rảnh: CPU vào lệnh `WFI`, tế bào **Latch-ICG (`TLATNTSCAX2`)** cắt hoàn toàn `clk_cpu` (giảm **98.21%** Dynamic Power CPU0) và **40× `TLATNCAX2`** khóa cổng các khối SRAM rảnh (giảm **94.95%** Dynamic Power bộ nhớ). Khối **Always-On (AON)** luôn thức bắt sườn `UART RX` giữ 3 chu kỳ đánh thức giúp **không mất byte đầu tiên**.

---

## 2. Kiến trúc SoC (`h3_soc_top`)

Hệ thống sử dụng ma trận kết nối **AXI4-Full Crossbar (3 Masters × 6 Slaves — 32-bit Interconnect)**:

| Thành phần | Vai trò chính |
| :--- | :--- |
| **Master M0 / M1** | Lõi **RV32IM RISC-V 5-stage pipeline** (`IF/ID/EX/MEM/WB`), `IMEM Bridge` và **8 KB L1 D-Cache** hỗ trợ **Selective DMA Snoop / Invalidate**. |
| **Master M2** | **64-bit ASCON DMA** (`64↔32b AXI Width Converter`, SRAM FIFO đọc/ghi, **8 KiB Auth-Stage SRAM**, ATU & Error Address Latch). |
| **Slave S0 / S1** | **64 KB IMEM** (`0x0000_0000`) & **64 KB DMEM** (`0x1000_0000`). |
| **Slave S2** | **ASCON MMIO & 2-Bank CRF** (`0x2000_0000`) nối tới **1 Shared ASCON-128 Engine** (`4 vòng/chu kỳ`, `Controller FSM 17 trạng thái`, `DMA Release FSM`, `Watchdog`, `Zeroize`). |
| **Slave S3 / S4 / S5** | **SoC Ctrl & Hardware PPA Monitor** (`0x3000_0000`), **CLINT Timer/IRQ** (`0x4000_0000`), **UART 115200 8N1** (`0x5000_0000`). |
| **AON & Clock Gating** | `h3_aon_clock_reset_ctrl` + `TLATNTSCAX2` (CPU0) + `40× TLATNCAX2` (SRAM ports). |

---

## 3. Cấu trúc Thư mục (Nhánh `ecosecure_gateway`)

| Thư mục | Nội dung & Vai trò | Tài liệu chi tiết |
| :--- | :--- | :--- |
| **`h3_core/`** | RTL chuẩn hóa của SoC `h3_soc_top`, testbench Icarus/Verilator và bộ kiểm chứng Phase 0 | [h3_core/README.md](h3_core/README.md) |
| **`h3_uvm/`** | Môi trường kiểm chứng **UVM 1.2** trên **Cadence Xcelium 23.09** cho IP `ASCON_IP_TOP` (Golden-Ref Scoreboard, Coverage, Throughput) | [h3_uvm/README.md](h3_uvm/README.md) |
| **`h3_fw/`** | Firmware C (`h3_gateway.c`), `start.S`, `linker.ld` biên dịch bằng RISC-V GNU Toolchain ra `h3_gateway.hex` | [h3_fw/README.md](h3_fw/README.md) |
| **`h3_host/`** | Chương trình Python (`gateway_client.py`) giao tiếp UART với board PYNQ-Z2 và đối chiếu chuẩn ASCON-AEAD128 | [h3_host/README.md](h3_host/README.md) |
| **`h3_fpga/`** | Flow build, XDC, report và bring-up thực tế trên board **PYNQ-Z2 (`xc7z020`)** bằng Vivado 2021.2 | [h3_fpga/README.md](h3_fpga/README.md) |
| **`h3_asic/`** | Flow tổng hợp & phân tích công suất ASIC 45nm (`gpdk045`) bằng **Cadence Genus / Xcelium / Joules** | [h3_asic/README.md](h3_asic/README.md) |
| **`h3_asic_pd/`** | Gói bàn giao (Handoff Package) đóng băng ở **250 MHz CPU-ICG Stage-B** cho **Physical Design (Cadence Innovus)** | [h3_asic_pd/README.md](h3_asic_pd/README.md) |
| **`docs/`** | Tài liệu kiến trúc, ranh giới tuyên bố kỹ thuật, báo cáo PPA đầy đủ và slide bảo vệ (`VM085.pdf`) | [docs/README.md](docs/README.md) |

---

## 4. Kết quả Kiểm chứng & Đo đạc Chính

> **Nguyên tắc minh bạch:** Tách bạch rõ 3 hệ quy chiếu: mô phỏng RTL (`100 MHz`), chạy mạch thật FPGA (`20 MHz`) và tổng hợp/công suất ASIC 45nm (`250 MHz` pre-layout + `100 MHz` P&R Innovus).

### 4.1. Kiểm chứng Chức năng (DV & UVM)
- **Unit & NIST (Icarus / Xcelium):** `74/74` ASCON NIST, `76/76` DMA/ATU, `60/60` UART, `68/68` AON/ICG (**PASS 100%**).
- **SoC Regression (Cadence Xcelium 23.09):** **`19/19 PASS`** (DMA 1–8 KiB, WFI/Wake, Context 0/1, Fail-Closed `TAG_FAIL`).
- **UVM IP ASCON (Cadence Xcelium 23.09 / UVM 1.2):** **`17/17 PASS`**, `0 UVM_ERROR`, `0 UVM_FATAL`, Functional Coverage **`92.86%`**.

### 4.2. Hiệu năng Datapath & Đa ngữ cảnh (RTL Sim @ 100 MHz)
- **Thông lượng đỉnh Datapath (8 KiB DMA):** **`2.990 Gbit/s`** (`avg_gap = 4.00 cycles`).
- **Thông lượng chân Core (`ascon_CORE`):** **`4.23 Gbit/s`** @ 100 MHz (`36.06 kGE` trên 45nm).
- **Lợi ích đa ngữ cảnh (128 B):** Rút từ `524` chu kỳ (No-CRF, `12` lần ghi MMIO = `432` chu kỳ) xuống `128` chu kỳ (`1` lần ghi `CONTEXT_SEL` = `36` chu kỳ) → **tăng tốc `4.09×`**.

### 4.3. Thực thi FPGA PYNQ-Z2 (`xc7z020`, Vivado 2021.2 @ 20 MHz)
- **Tài nguyên:** `30,075` LUTs (`56.5%`), `20,455` FFs (`19.2%`), `16` BRAM36 (`11.4%`), `4` DSP (`1.8%`).
- **Timing:** **`WNS +6.150 ns`**, `TNS = 0`, 0 vi phạm Setup/Hold; xác thực UART thực tế với `gateway_client.py` **PASS 100%** (`HELLO KAT PASS`, Context 0/1, `TAG_FAIL` 0 byte).

### 4.4. ASIC 45nm (`gpdk045` @ 250 MHz) & Physical Design (`Innovus`)
- **Synthesis (Cadence Genus 23.10 @ 250 MHz):** **`WNS +18.9 ps`**, `TNS = 0`, `70,069` instances (`76` SRAM macros + `41` ICG cells), diện tích `39.22 mm²` (std-cell logic `0.231 mm²`).
- **Công suất (Cadence Joules + Xcelium VCD @ 250 MHz):**
  - **Active 1-KiB DMA (`1,158` chu kỳ):** **`1.769 Gbit/s`**, năng lượng **`0.416 µJ/pkt`** (giảm **26.6×** so với mốc `11.090 µJ/pkt` @ 100 MHz No-ICG).
  - **Idle (WFI + ICG):** CPU0 Dynamic Power giảm **`-98.21%`** (`1.468 → 0.026 mW`), SRAM Dynamic Power giảm **`-94.95%`**.
- **Physical Design (Cadence Innovus @ 100 MHz P&R flow):** `107,698` instances, Die `62.665 mm²`, `Setup WNS +0.136 ns`, `Hold WNS 0.000 ns` (`0` vi phạm), `Verify Connectivity` & `checkPlace` **0 lỗi**, còn `3` lỗi DRC nhỏ (`2 MetSpc` Metal1, `1 MinCut` Metal9) trên 8.084 vùng quét.

---

## 5. Hướng dẫn Chạy nhanh

```bash
# 1. Chạy bộ kiểm chứng nhanh bằng Icarus Verilog (từ thư mục ecosecure_gateway)
bash h3_core/scripts/run_phase0_regression.sh

# 2. Biên dịch lại Firmware RISC-V (tùy chọn, yêu cầu riscv64-unknown-elf-gcc)
make -C h3_fw clean all

# 3. Kiểm thử giao tiếp board PYNQ-Z2 qua UART (hoặc chạy --dry-run không cần board)
python3 h3_host/gateway_client.py --dry-run
python3 h3_host/gateway_client.py --port /dev/ttyUSB0
```
