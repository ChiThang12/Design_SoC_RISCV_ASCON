# BÁO CÁO KỸ THUẬT & HỒ SƠ TÀI NGUYÊN PPA TOÀN DIỆN

## EcoSecure Gateway: A Multi-Context RISC-V SoC with DMA-Enabled ASCON-AEAD Engine for Energy-Efficient Secure Communications
*(SoC RISC-V Đa ngữ cảnh tích hợp Bộ xử lý ASCON-AEAD hỗ trợ DMA cho Truyền thông Bảo mật Tiết kiệm Năng lượng)*

- **Mã dự án nội bộ:** `H3` (`EcoSecure Gateway`)
- **Phạm vi triển khai:** RTL Design (Verilog/SystemVerilog) → Design Verification (Icarus / Verilator / Cadence Xcelium 23.09) → FPGA Prototyping (Xilinx PYNQ-Z2 `xc7z020clg400-1`, Vivado 2021.2) → ASIC Synthesis, Power & Physical Design Handoff (45nm `gpdk045`, Cadence Genus 23.10 & Joules 23.10)
- **Ngày tổng hợp:** 09/12/2026

---

## Mục lục

1. [Tóm tắt Điều hành (Executive Summary)](#1-tóm-tắt-điều-hành-executive-summary)
2. [Bài toán Ứng dụng & Triết lý Thiết kế "Race-to-Idle"](#2-bài-toán-ứng-dụng--triết-lý-thiết-kế-race-to-idle)
3. [Kiến trúc Hệ thống SoC (`h3_soc_top`)](#3-kiến-trúc-hệ-thống-soc-h3_soc_top)
4. [Vi kiến trúc Bộ tăng tốc ASCON-AEAD Đa ngữ cảnh & DMA (`ascon_ip_top`)](#4-vi-kiến-trúc-bộ-tăng-tốc-ascon-aead-đa-ngữ-cảnh--dma-ascon_ip_top)
5. [Kiến trúc Tiết kiệm Năng lượng (`H3_ECO_POWER_SUBSYSTEM`)](#5-kiến-trúc-tiết-kiệm-năng-lượng-h3_eco_power_subsystem)
6. [Quy trình Kiểm chứng Thiết kế (DV) & Giao thức Firmware/Host](#6-quy-trình-kiểm-chứng-thiết-kế-dv--giao-thức-firmwarehost)
7. [Kết quả Hiệu năng Mô phỏng RTL & Đối chứng Đa ngữ cảnh](#7-kết-quả-hiệu-năng-mô-phỏng-rtl--đối-chứng-đa-ngữ-cảnh)
8. [Báo cáo Tài nguyên & PPA trên FPGA PYNQ-Z2 (Vivado 2021.2)](#8-báo-cáo-tài-nguyên--ppa-trên-fpga-pynq-z2-vivado-20212)
9. [Báo cáo Tài nguyên & PPA trên Luồng ASIC 45nm (Genus / Joules / PD Handoff)](#9-báo-cáo-tài-nguyên--ppa-trên-luồng-asic-45nm-genus--joules--pd-handoff)
10. [Ranh giới Bằng chứng Kỹ thuật (Claim Boundaries) & Lộ trình Mở rộng](#10-ranh-giới-bằng-chứng-kỹ-thuật-claim-boundaries--lộ-trình-mở-rộng)
11. [Phụ lục Bản đồ Thanh ghi & Nguồn Trích xuất Dữ liệu](#11-phụ-lục-bản-đồ-thanh-ghi--nguồn-trích-xuất-dữ-liệu)

---

## 1. Tóm tắt Điều hành (Executive Summary)

**EcoSecure Gateway** là một hệ thống vi mạch tích hợp trên chip (SoC) dựa trên kiến trúc vi xử lý mở **RISC-V (RV32IM)** kết hợp bộ tăng tốc mật mã hạng nhẹ chuẩn NIST SP 800-232 **ASCON-128 AEAD** đa ngữ cảnh và bộ điều khiển **DMA AXI4**. Hệ thống được thiết kế chuyên biệt cho các nút **Gateway IoT tại biên (Edge Gateway)** trong đô thị thông minh, nơi thiết bị phải thu thập, xác thực và mã hóa dữ liệu rời rạc từ nhiều cụm cảm biến khác nhau trên một ngân sách tài nguyên và năng lượng chặt chẽ.

Thay vì chỉ tối ưu tốc độ hoán vị của một lõi mật mã đứng lẻ, dự án giải quyết đồng thời **ba bài toán cấp hệ thống**:
1. **Giảm chi phí chuyển phiên đa luồng (Multi-Context Switching):** Tích hợp **Context Register File (CRF)** gồm 2 bank cấu hình bảo mật phần cứng độc lập kết hợp cơ chế chốt ngữ cảnh giao dịch (**Active-Context Latch & Transaction Snapshot**), giúp giảm **12.0×** chi phí chu kỳ điều khiển khi đổi luồng cảm biến (từ tối thiểu `432` chu kỳ nạp lại qua MMIO xuống còn `36` chu kỳ ở mức firmware, `1` chu kỳ ở mức RTL).
2. **An toàn giải mã tuyệt đối ở mức giao thức (Fail-Closed Authenticated Decryption):** Toàn bộ dữ liệu giải mã được cô lập trong bộ đệm tạm (`reg_plain_pending` cho CPU-Direct và `h3_auth_stage_sram` 8 KiB cho DMA) và chỉ được giải phóng ra thanh ghi/bộ nhớ khi Tag xác thực 128-bit khớp 100%; nếu phát hiện giả mạo, phần cứng xóa sạch dữ liệu tạm và trả trạng thái `TAG_FAIL` với payload `0 byte`.
3. **Đồng tối ưu Thông lượng & Năng lượng chờ (Race-to-Idle / `ECO` Mode):** Tách bạch pha xử lý tải nặng (giữ nguyên xung nhịp cao cho ASCON + DMA để hoàn thành gói tin nhanh nhất) và pha chờ rời rạc (đưa CPU vào lệnh ngủ `WFI`, kết hợp mạch đánh thức AON UART không mất byte và cổng khóa xung nhịp không nhiễu **Latch-ICG**).

### Bảng 1.1 — Tổng hợp nhanh các chỉ số PPA & Kiểm chứng nổi bật theo từng miền

| Miền thực nghiệm | Nền tảng / Công cụ | Chỉ số kỹ thuật đạt được | Trạng thái & Nguồn bằng chứng |
| :--- | :--- | :--- | :--- |
| **Kiểm chứng (DV)** | Icarus, Verilator, **Cadence Xcelium 23.09** | **19/19** nhóm regression SoC PASS; **74/74** NIST ASCON boundaries; **76/76** DMA/ATU; **60/60** UART; **68/68** AON/ICG checks | **Đã đóng** (`H3_XCELIUM_PRE_CDC_REGRESSION_20261016.md`) |
| **Mô phỏng Hiệu năng** | RTL Sim (mô hình 100 MHz) | DMA stress `128 B – 8 KiB` đạt **2.844 Gbit/s** (@1 KiB, 288 cycles) và **2.990 Gbit/s** (@8 KiB, 2,192 cycles); tăng tốc đa luồng **1.64× – 4.09×** so với nạp lại không CRF | **Đã đóng** (`results/ascon_dma_pipeline_tput.csv`, `h3_fair_comparison.csv`) |
| **FPGA Prototype** | **PYNQ-Z2** (`xc7z020clg400-1`), Vivado 2021.2 | Chạy thực tế @ **20 MHz** (`WNS +6.150 ns`, `WHS +0.014 ns`; bản R3 FPGA-safe đạt `WNS +25.534 ns`, `0` DRC): `30,075 LUTs` (56.5%), `20,455 FFs` (19.2%), `16 RAMB36` (11.4%), `4 DSPs` (1.8%) | **Đã chạy thực tế trên mạch** (`HELLO KAT PASS`, 2 context, `TAG_FAIL` 0-byte) |
| **ASIC Synthesis (45nm)** | **Cadence Genus 23.10** (`gpdk045`, `slow_vdd1v2`) | Đóng timing **250 MHz** (`4.000 ns`): **`WNS +18.9 ps`**, **`TNS 0.0`**, `0` vi phạm; `70,069` leaf instances (`69,993` std-cells = `230,852 µm²` + `76` SRAM macros = `38.90 mm²`; `41` explicit ICGs) | **Đã đóng băng bàn giao PD** (`h3_asic_pd/reference/genus/reports/qor.rpt`) |
| **ASIC Power (Pre-Layout)** | **Cadence Joules 23.10** + Matched Xcelium VCD | @ 250 MHz: DMA active 1 KiB hoàn tất trong `1,158 cycles` (**1.769 Gbit/s**, `89.66 mW` dynamic, **0.416 µJ/packet**); WFI + CPU-ICG giảm **98.21% CPU0 dynamic power** (`1.468 → 0.026 mW`) và **4.88% SoC dynamic power** trong cửa sổ chờ 500 µs; SRAM-port ICG giảm **94.95%** dynamic power bộ nhớ so với không gate port | **Đã kiểm chứng đối chứng VCD** (`H3_FINAL_ICG_POWER_PERF_FREEZE_20261017.md`) |

> **Lưu ý tính minh bạch học thuật & kỹ thuật:** Các kết quả trên thuộc ba miền độc lập (**RTL Simulation**, **FPGA Board/Vivado**, và **ASIC Pre-Layout Synthesis/Joules**). Mọi con số đều được trích dẫn đúng phạm vi công cụ và điều kiện đo, tuyệt đối không gộp chung hoặc dùng số mô phỏng/pre-layout để tuyên bố là số đo dòng điện trực tiếp trên board FPGA hay chip silicon.

---

## 2. Bài toán Ứng dụng & Triết lý Thiết kế "Race-to-Idle"

### 2.1. Kịch bản ứng dụng mục tiêu (Smart-City Edge Gateway)
Trong mạng cảm biến đô thị thông minh, một Edge Gateway đặt tại hiện trường phải tiếp nhận các luồng gói tin đan xen từ nhiều phân hệ khác nhau, mỗi phân hệ sở hữu khóa bí mật và phiên làm việc riêng:

| Ngữ cảnh (Context) | Cụm cảm biến mục tiêu | Đặc trưng dữ liệu | Yêu cầu bảo mật & vận hành |
| :---: | :--- | :--- | :--- |
| **Context 0** | Quan trắc không khí (PM2.5, CO₂, nhiệt/ẩm) | Chu kỳ đều đặn, gói nhỏ – trung bình | Mã hóa & gắn nhãn toàn vẹn liên tục |
| **Context 1** | Bãi đỗ xe thông minh (Slot ID, trạng thái, timestamp) | Sự kiện rời rạc tần suất cao, gói ngắn | Chuyển phiên tức thời, độ trễ điều khiển thấp |
| *(Mở rộng 2–3)* | Quan trắc nước / Điều khiển đèn đường | Lệnh điều khiển & cảnh báo quan trọng | Chống giả mạo tuyệt đối (Fail-closed `TAG_FAIL`) |

*Nguyên mẫu phần cứng hiện tại hiện thực hóa **2 bank ngữ cảnh vật lý** (`Bank 0` và `Bank 1`) để chứng minh trọn vẹn cơ chế chuyển đổi phần cứng; kiến trúc thanh ghi cho phép mở rộng tuyến tính lên 4–8 ngữ cảnh.*

### 2.2. Giải quyết nghịch lý "Thông lượng cao" vs. "Tiết kiệm năng lượng"
Trong thiết kế truyền thống, việc giảm công suất thường gắn liền với hạ tần số xung nhịp, dẫn đến sụt giảm thông lượng. **EcoSecure Gateway** loại bỏ sự đánh đổi này bằng nguyên lý **Race-to-Idle (Làm nhanh khi có tải — Ngủ sâu khi rảnh)**:

```mermaid
flowchart LR
    subgraph IDLE1["Pha Chờ (Idle Window - Chiếm đa số thời gian)"]
        W1["CPU ở trạng thái WFI\n(ASIC: đóng ICG clk_cpu = 0\nCPU0 Dynamic Power: -98.21%)"]
    end
    subgraph WAKE["Đánh thức AON"]
        U1["UART nhận byte mới\nuart_wake_req / !rx_empty\nMở ICG + giữ 3 chu kỳ"]
    end
    subgraph ACTIVE["Pha Xử Lý Tải (Active Window - Full Speed)"]
        D1["Chọn Context (1 write)\n+ ASCON-DMA chạy toàn tốc\n(1,158 cycles / 1 KiB @ 250 MHz)"]
    end
    subgraph IDLE2["Quay lại Ngủ sâu"]
        W2["TX hoàn tất & RX rỗng\nQuay về WFI tức thời"]
    end
    IDLE1 --> WAKE --> ACTIVE --> IDLE2
```

- **Trong pha Active:** Hệ thống giữ nguyên tần số cao, tận dụng CRF 2 bank để bỏ qua thao tác nạp lại khóa và dùng DMA 64-bit đẩy dữ liệu liên tục qua lõi ASCON. Thời gian hoàn tất gói tin càng ngắn thì cửa sổ tiêu thụ công suất đỉnh càng hẹp.
- **Trong pha Idle:** Giữa các lần cảm biến gửi tin, thay vì để CPU chạy vòng lặp polling thanh ghi UART gây tiêu phí năng lượng chuyển mạch 24/7 (như chế độ `PERF`), chế độ `ECO` đưa CPU vào `WFI` (và khóa tế bào `TLATNTSCAX2` trên nhánh ASIC), triệt tiêu gần như toàn bộ công suất động của CPU mà không ảnh hưởng tới tốc độ DMA.

---

## 3. Kiến trúc Hệ thống SoC (`h3_soc_top`)

### 3.1. Sơ đồ kiến trúc tổng thể
Cấu hình chuẩn (**Canonical Configuration** cho cả FPGA PYNQ-Z2 và gói bàn giao ASIC PD `h3_asic_pd`) sử dụng một lõi CPU RISC-V active (`ENABLE_CPU1 = 0`), kết nối qua ma trận chuyển mạch **AXI4-Full Crossbar 3 Master × 6 Slave** (`axi4_crossbar_3m6s`):

```mermaid
graph TB
    subgraph CPU_SUB["Phân hệ Vi xử lý & Bộ nhớ đệm"]
        CPU0["RISC-V Core 0 (RV32IM, 5-Stage Pipeline)\nForwarding, Hazard Unit, Hardware Multiplier, WFI"]
        IBR["IMEM Fetch Bridge\n(Direct Fetch / Optional ICache M0)"]
        DC0["L1 Data Cache (8 KB, Write-Back)\n+ Selective DMA Snoop/Invalidate (M1)"]
        CPU0 --> IBR
        CPU0 <--> DC0
    end

    subgraph CRYPTO_SUB["Phân hệ Mật mã Đa ngữ cảnh (ascon_ip_top)"]
        SLV["AXI4 Slave MMIO (S2)\n2-Bank CRF + Active-Context Snapshot\nFail-Closed Pending + Watchdog"]
        CORE["Shared ASCON-128 AEAD Core\n320-bit State + Iterative Permutation\nTag Gen & 128-bit Comparator"]
        DMA["ASCON DMA Master 64-bit\nRD_FIFO (64×64b) | WR_FIFO (128×64b)\nAuth-Stage SRAM (1024×64b = 8 KiB) + ATU"]
        WCONV["AXI Width Converter\n64-bit → 32-bit (M2)"]
        SLV --> CORE
        SLV <--> DMA
        DMA <--> CORE
        DMA --> WCONV
    end

    XBAR["AXI4-Full Crossbar Interconnect (3 Masters × 6 Slaves)"]
    IBR -->|"Master M0"| XBAR
    DC0 <-->|"Master M1"| XBAR
    WCONV <-->|"Master M2"| XBAR
    DC0 <-.->|"Sideband Snoop / Invalidate"| DMA

    XBAR --> S0["S0: IMEM\n64 KB (0x0000_0000)"]
    XBAR <--> S1["S1: DMEM\n64 KB (0x1000_0000)"]
    XBAR <-->|"Slave S2 (0x2000_0000)"| SLV
    XBAR <--> S3["S3: SoC Control & Power Manager\n4 KB (0x3000_0000)"]
    XBAR <--> S4["S4: CLINT Timer/IRQ\n64 KB (0x4000_0000)"]
    XBAR <--> S5["S5: UART + AON Wake\n4 KB (0x5000_0000)"]

    AON["AON Clock/Reset & CPU Latch-ICG\n(h3_aon_clock_reset_ctrl)"]
    S5 -.->|"uart_wake_req"| AON
    AON -.->|"clk_cpu (Gated on WFI)"| CPU0
```

*(Ghi chú lịch sử thiết kế: Thư mục `src/` ở cấp gốc lưu giữ nhánh nghiên cứu mở rộng Dual-Core RISC-V + giao thức nhất quán cache MESI 2 chiều và sơ đồ SoC mở rộng ngoại vi GPIO/SPI/PLIC/JTAG. Toàn bộ kết quả FPGA hiện hành và ASIC 250 MHz dưới đây được đo đạc nhất quán trên cây RTL chuẩn hóa một lõi CPU `h3_core/` và `h3_asic_pd/`).*

### 3.2. Bản đồ bộ nhớ hệ thống (System Memory Map)

| Cổng Slave | Khối phần cứng | Địa chỉ Base | Địa chỉ Kết thúc | Dung lượng | Chức năng chính |
| :---: | :--- | :---: | :---: | :---: | :--- |
| **S0** | `inst_mem_axi_slave` (**IMEM**) | `0x0000_0000` | `0x0000_FFFF` | 64 KB | Lưu trữ mã máy firmware RISC-V & vector khởi động |
| **S1** | `data_mem_axi_slave` (**DMEM**) | `0x1000_0000` | `0x1000_FFFF` | 64 KB | Stack, Heap, vùng đệm gói tin UART và buffer nguồn/đích DMA |
| **S2** | `ascon_axi_slave` (**ASCON MMIO**) | `0x2000_0000` | `0x2000_0FFF` | 4 KB | Thanh ghi điều khiển, `CONTEXT_SEL`, 2 bank Key/Nonce/AD/Tag, cấu hình DMA/ATU/WDT |
| **S3** | `soc_ctrl_slave` (**SoC Control**) | `0x3000_0000` | `0x3000_0FFF` | 4 KB | Quản lý chế độ `ECO/PERF`, bộ đếm `h3_power_manager`, thống kê hệ thống, soft-reset |
| **S4** | `clint` (**CLINT**) | `0x4000_0000` | `0x4000_FFFF` | 64 KB | Bộ định thời chuẩn RISC-V (`mtime`, `mtimecmp`) và ngắt phần mềm (`msip`) |
| **S5** | `uart_top` (**UART**) | `0x5000_0000` | `0x5000_0FFF` | 4 KB | Giao tiếp nối tiếp với Host/Sensor (TX FIFO 128B, RX FIFO 64B, phát tín hiệu đánh thức) |

### 3.3. Vi kiến trúc CPU RISC-V & Phân hệ Bộ nhớ đệm
- **Lõi `riscv_cpu_core_v2` (RV32IM, 5 tầng pipeline `IF → ID → EX → MEM → WB`):**
  - Hỗ trợ tập lệnh số nguyên cơ sở `RV32I` và nhân/chia phần cứng `M-extension` (`riscv_multiplier` với cơ chế khóa toán hạng `multiplier-enable v5` giảm chuyển mạch thừa khi không có lệnh `MUL/MULH`).
  - Tối ưu đường găng 250 MHz bằng **nhánh tính nhanh đích nhảy `JALR fast-path` (v3)**, **so sánh rẽ nhánh trực tiếp `branch-compare fast-path` (v7)**, và **tách biệt thanh ghi điều khiển/dữ liệu `ID/EX payload-decouple` (v2)** để tín hiệu `flush` không kích hoạt lật bit trên các bus dữ liệu rộng 32-bit.
  - Hỗ trợ lệnh kiến trúc `WFI` (Wait-For-Interrupt) với tín hiệu báo rảnh bus `cpu_quiescent` và ngõ vào đánh thức mức FIFO riêng biệt (`uart_rx_pending`).
- **L1 D-Cache (`dcache_top`, 8 KB, Write-Back / Write-Allocate) & Selective DMA Coherence:**
  - Tích hợp kênh **Sideband Snoop/Invalidate** kết nối trực tiếp với `ascon_dma`: khi cờ `DMA_COH_CTRL` bật, pha đọc của DMA sẽ snoop trực tiếp các dòng dữ liệu bẩn (dirty lines) đang nằm trong D-Cache mà không bắt CPU phải flush thủ công toàn bộ cache; pha ghi của DMA tự động phát xung invalidate tới các dòng cache trùng địa chỉ đích để ngăn lỗi đọc dữ liệu cũ (stale data).

---

## 4. Vi kiến trúc Bộ tăng tốc ASCON-AEAD Đa ngữ cảnh & DMA (`ascon_ip_top`)

### 4.1. Context Register File (CRF) 2 Bank & Active-Context Snapshot
- Thanh ghi `CONTEXT_SEL` (offset `0x008`, bit `[0]`) cho phép CPU chọn `Bank 0` hoặc `Bank 1` để đọc/ghi các trường: `MODE`, `DATA_LEN`, `KEY[127:0]`, `NONCE[127:0]`, `AD_ADDR`, `AD_LEN`, `AD_DATA[127:0]`, `PTEXT/CTEXT[127:0]`, và `TAG_IN[127:0]`.
- **Cơ chế cô lập giao dịch đang chạy:** Ngay tại sườn lên của xung khởi động (`core_start` hoặc `dma_start` khi lõi rảnh), phần cứng thực hiện đồng thời hai việc:
  1. Chốt cứng ID ngữ cảnh vào `reg_context_active` (`core_context_sel = reg_context_active_valid ? reg_context_active : reg_context_sel`).
  2. Chụp ảnh bất biến toàn bộ tham số phiên vào tập thanh ghi **`core_*_snapshot`** (`core_key_snapshot`, `core_nonce_snapshot`, `core_enc_dec_snapshot`, `core_tag_in_*_snapshot`, cùng các thanh ghi hình học khối DMA `ad_len` và `atu_src_snapshot`).
- **Lợi ích kép:** Vừa cho phép phần mềm đổi `CONTEXT_SEL` để nạp trước cấu hình cho bank còn lại trong lúc lõi đang bận mà không làm hỏng giao dịch hiện hành, vừa **cắt đứt đường tổ hợp fanout lớn** từ bộ MUX chọn bank của AXI Slave tới đường dữ liệu hoán vị sâu của ASCON (giúp đóng timing ở 250 MHz).

### 4.2. Lõi mật mã dùng chung `ascon_CORE` (320-bit Sponge Datapath)
Hệ thống sử dụng **duy nhất 1 lõi `ascon_CORE`** xử lý tuần tự từng giao dịch theo chuẩn **NIST ASCON-AEAD128**:
- **Thanh ghi trạng thái `ascon_STATE_REGISTER`:** Lưu 320-bit trạng thái nội bộ chia thành 5 từ 64-bit ($S = x_0 \| x_1 \| x_2 \| x_3 \| x_4$).
- **Máy trạng thái `ascon_CONTROLLER`:** Điều phối 17 trạng thái chi tiết thuộc 4 pha chuẩn AEAD:
  1. **Initialization:** Nạp $IV \| K \| N$, chạy hoán vị $p^{12}$ ($a = 12$ vòng), sau đó XOR khóa $K$ vào $(x_3, x_4)$.
  2. **Associated Data (AD):** Hấp thụ từng khối AD 128-bit kèm đệm `0x01` (hỗ trợ tự động chèn thêm khối đệm rỗng `PURE_PAD_BLOCK = {8'h01, 120'h0}` khi độ dài AD chia hết chẵn cho rate 16 byte), chạy $p^8$ ($b = 8$ vòng), kết thúc bằng phép tách miền **Domain Separation** ($x_4[63] \leftarrow \neg x_4[63]$).
  3. **Plaintext / Ciphertext Processing:** Xử lý từng khối 128-bit qua `ascon_DATAPATH` (hỗ trợ đảo thứ tự byte `bswap64` chuẩn Big/Little-Endian và tạo mặt nạ `build_dec_mask` / `build_dec_padx` cho khối cuối không tròn 16 byte), lặp hoán vị $p^8$.
  4. **Finalization & Tag Verification:** XOR khóa $K$ vào $(x_2, x_3)$, chạy $p^{12}$, trích xuất Tag 128-bit $T = (x_3, x_4) \oplus K$ qua `ascon_TAG_GENERATOR` và đối chiếu tức thời qua `ascon_TAG_COMPARATOR`.
- **Cấu hình số vòng hoán vị linh hoạt theo nền tảng (`ASCON_ROUNDS_PER_CYCLE`):**
  - **Cấu hình chuẩn ASIC 250 MHz (`iter4`):** Thực hiện lặp **4 vòng tổ hợp mỗi chu kỳ** (`4 × ASCON_ROUND_COMB`: Cộng hằng số vòng $c_r \rightarrow$ 64 hộp thế S-Box 5-bit song song $\rightarrow$ Khuếch tán tuyến tính $\Sigma_0..\Sigma_4$). Khi đó $p^{12}$ mất đúng **3 chu kỳ** và $p^8$ mất **2 chu kỳ**, giảm **36.16%** diện tích standard-cell so với bản trải phẳng 12 vòng tổ hợp mà vẫn giữ nguyên số chu kỳ DMA toàn cục.
  - **Cấu hình tần số cao FPGA PYNQ-Z2:** Tham số hóa xuống **2 vòng/chu kỳ** (cho profile 100–125 MHz) hoặc **1 vòng/chu kỳ** (cho profile 130–150 MHz) để rút ngắn đường găng LUT trên fabric Zynq-7020 mà không thay đổi giao diện hay firmware.

### 4.3. Bộ điều khiển `ascon_dma` & Các cơ chế An toàn Phần cứng
- **Kiến trúc truyền tải:** Gồm `dma_read_engine` (AXI4 Master 64-bit INCR burst), `RD_FIFO` (64×64-bit), `dma_ctrl_fsm` (bơm AD trước, bơm Payload sau, ghép 2 beat 64-bit thành block 128-bit), `WR_FIFO` (128×64-bit), `dma_write_engine`, và khối chuyển đổi bus `axi_width_converter_64to32` ghép vào Crossbar 32-bit. Trên nhánh ASIC v8/Stage-B, `RD_FIFO` và `WR_FIFO` được ánh xạ sang backend SRAM 1R1W chuyên dụng (`MEM2_512X32`) kèm mạch đọc nhìn trước (look-ahead FWFT) duy trì tốc độ 1 beat/chu kỳ và cắt giảm 42.1% số lượng flip-flop tuần tự toàn chip.
- **Giải mã Fail-Closed ở cả 2 đường:**
  - *CPU-Direct:* Bản rõ giải mã tạm thời nằm ở `reg_plain_pending_0..3`, chỉ chốt sang `PTEXT_0..3` khi `core_tag_match == 1`; nếu sai tag, xóa `reg_plain_pending` về `0` và bật bit lỗi dính `STATUS[6]` (`TAG_MISMATCH`).
  - *DMA Mode:* Bản rõ giải mã được giữ toàn bộ trong **Auth-Stage SRAM** (`h3_auth_stage_sram`, dung lượng `1024 × 64-bit = 8 KiB`, tổ chức thành 4 bank chẵn/lẻ cao/thấp `MEM2_512X32`). Chỉ sau khi khối cuối cùng hoàn tất kiểm tra `core_tag_match == 1`, FSM mới xả dữ liệu từ Auth-Stage SRAM sang `WR_FIFO` để ghi ra DMEM; nếu tag sai, toàn bộ dữ liệu bị hủy bỏ tại chỗ, không một byte bản rõ chưa xác thực nào xuất hiện trên bus AXI.
- **Zeroization (`CTRL[3]`):** Xóa cưỡng bức toàn bộ Key, Nonce, Tag của cả 2 bank và hủy giao dịch đang chạy ngay trong 1 chu kỳ xung nhịp.
- **Watchdog Timer (`ascon_watchdog`) & ATU (`dma_atu`):** Giám sát chống treo phần cứng (tự động phát xung `watchdog_abort_pulse` reset an toàn core/DMA khi quá hạn `WDT_CFG`) và giới hạn cửa sổ địa chỉ DMA hợp lệ (`ATU_BASE`, `ATU_WINDOW`), kèm thanh ghi chốt địa chỉ lỗi `DMA_ERR_ADDR`.

---

## 5. Kiến trúc Tiết kiệm Năng lượng (`H3_ECO_POWER_SUBSYSTEM`)

Hệ thống quản lý năng lượng được thiết kế xuyên suốt từ RTL đến thư viện cell chuẩn `gpdk045` qua hai khối phần cứng chuyên trách:

### 5.1. Điều khiển Đánh thức Always-On & Khóa Xung Nhịp Không Nhiễu (`h3_aon_clock_reset_ctrl`)
- **Tách miền Reset độc lập:** `aon_rst_n` chỉ chịu tác động của Power-On Reset / External Reset, trong khi `fabric_rst_n` nhận thêm xung `soft_rst_pulse` từ phần mềm, bảo đảm trạng thái đánh thức AON không bị xóa nhầm khi khởi động lại fabric.
- **Giao thức đánh thức UART không mất byte (Lossless Wake Handshake):**
  - Mạch dò ở miền AON phát hiện dữ liệu đến (`uart_wake_req` / `!rx_fifo_empty`), lập tức bật chốt ưu tiên `wake_pending_r = 1` và trả về đúng 1 xung xác nhận `uart_wake_ack` để giải phóng bộ dò.
  - Tín hiệu `uart_wake_req` luôn có quyền ưu tiên cao hơn `cpu_wake_ack_i` để không bỏ sót start-bit mới. Sau khi CPU rời khỏi trạng thái `WFI`, bộ đếm `wake_hold_r` duy trì trạng thái mở clock tối thiểu **3 chu kỳ xung nhịp gốc**, đảm bảo pipeline CPU hoàn tất lệnh rẽ nhánh sau `WFI` trước khi có thể ngủ lại.
- **Điều kiện đóng cổng Clock CPU an toàn & Tế bào `TLATNTSCAX2`:**
  - Tín hiệu mở cổng clock được định nghĩa chặt chẽ:
    $$\text{cpu\_clock\_enable} = \neg\text{enable\_cpu\_gate} \lor \neg\text{cpu\_sleep (WFI)} \lor \neg\text{cpu\_quiescent} \lor \text{cpu\_wake}$$
  - Nghĩa là `clk_cpu` **chỉ được phép dừng** khi chế độ gate được bật, CPU đã vào kiến trúc `WFI`, không còn giao dịch D-Cache nào đang treo trên bus (`cpu_quiescent = 1`), và không có bất kỳ nguồn đánh thức nào.
  - Trên nhánh ASIC `gpdk045`, mạch được ánh xạ tường minh vào tế bào thư viện **`TLATNTSCAX2`** (chốt mức enable ở nửa chu kỳ thấp của `CK`, tích hợp sẵn chân `SE` cho DFT/ATPG scan), triệt tiêu hoàn toàn hiện tượng xung kim (glitch).
- **40 Cổng Clock-Gating Cấp Cổng Bộ Nhớ (`40 × TLATNCAX2`):**
  - Toàn bộ các bank SRAM của `IMEM`, `DMEM`, `Auth-Stage SRAM`, `RD_FIFO` và `WR_FIFO` đều được bọc qua wrapper tích hợp tế bào **`TLATNCAX2`** điều khiển bởi tín hiệu truy cập thực tế (`CE`), cắt hoàn toàn công suất chuyển mạch cây clock nội bộ của các macro không được truy cập trong chu kỳ đó (giảm **94.95%** dynamic power khối nhớ so với khi để clock SRAM chạy tự do).

### 5.2. Bộ giám sát hoạt động phần cứng (`h3_power_manager`)
Đặt tại không gian `SoC Control` (`0x3000_0000`), module cung cấp 4 thanh ghi đếm 32-bit phần cứng (tự động đóng băng ngoài cửa sổ đo để không gây nhiễu công suất):
- `active_cycles`: Số chu kỳ hệ thống thực sự hoạt động (`!eco_mode || !cpu_wfi || uart_active || ascon_busy`).
- `idle_cycles`: Số chu kỳ hệ thống ngủ tiết kiệm năng lượng (`eco_idle = 1`).
- `ascon_busy_cycles`: Số chu kỳ lõi mật mã ASCON bận xử lý.
- `wake_count`: Số lần hệ thống chuyển trạng thái từ ngủ sang thức dậy theo sự kiện ngắt/UART.

---

## 6. Quy trình Kiểm chứng Thiết kế (DV) & Giao thức Firmware/Host

### 6.1. Giao thức Khởi động & Khung truyền UART Bảo mật
1. **Khởi động & Tự kiểm tra (Boot Self-Test):** Ngay khi cấp xung và nhả reset, CPU nạp firmware từ BRAM (`h3_gateway.hex`), kích hoạt bài kiểm tra tự động **NIST ASCON-AEAD128 Known-Answer Test (KAT)** bằng phần cứng qua `CTRL[4]` và xuất chuỗi xác nhận `HELLO KAT PASS` ở tốc độ `115200 8N1`.
2. **Giao thức gói tin có kiểm tra lỗi CRC16:** Host Python (`h3_host/gateway_client.py`) trao đổi các khung lệnh đóng gói kèm mã kiểm tra **CRC16-CCITT**, hỗ trợ chọn luồng cảm biến (`stream 0/1 → Context 0`, `stream 2/3 → Context 1`), mã hóa, giải mã xác thực fail-closed, chuyển đổi `ECO/PERF`, truy xuất/xóa bộ đếm năng lượng, và truyền tải khối lớn DMA `1 KiB / 8 KiB`.

### 6.2. Ma trận Kiểm chứng Thiết kế Đa Tầng (Design Verification Matrix)
Thiết kế vượt qua hệ thống bài kiểm tra hồi quy nghiêm ngặt trên cả trình mô phỏng mã nguồn mở (**Icarus Verilog, Verilator**) và trình mô phỏng công nghiệp **Cadence Xcelium 23.09-s001**:

| Tầng kiểm chứng | Tên bộ kiểm tra / Testbench | Công cụ thực thi | Quy mô / Số lượng test | Kết quả | Nội dung xác minh cốt lõi |
| :--- | :--- | :--- | :---: | :---: | :--- |
| **Unit — Crypto** | `tb_ascon_nist_boundary` (cả bản comb & `iter4`) | Icarus & Xcelium | **74 cases** | **74/74 PASS** | Vector chuẩn NIST SP 800-232, độ dài biên AD/Data `0, 1, 15, 16, 17, 32 B`, khối đệm phụ `0x01`, từ chối tag sai |
| **Unit — DMA/ATU** | `tb_ascon_dma` & ATU non-zero window | Icarus & Xcelium | **76 cases** | **76/76 PASS** | Đọc/ghi burst AXI 64b, dịch địa chỉ ATU, backpressure, FIFO overflow, soft-reset, active-context latch, fail-closed |
| **Unit — DMA Stress** | `tb_ascon_dma_pipeline_tput` | Icarus & Xcelium | **7 mốc tải** | **7/7 PASS** | Stress liên tục từ `128 B` đến `8 KiB` (`128, 256, 512, 1024, 2048, 4096, 8192 B`), kiểm chứng gap 4 chu kỳ |
| **Unit — UART** | `tb_uart_peripheral` | Icarus | **60 cases** | **60/60 PASS** | Chia baud, tràn/rỗng TX/RX FIFO, cờ ngắt và mức đánh thức `uart_rx_pending` |
| **Unit — AXI/Cache** | `tb_axi_crossbar` & `tb_dcache` | Icarus | **161 + 59 checks** | **220/220 PASS** | Phân xử 3M×6S, phản hồi `DECERR`, cache hit/miss/refill/write-back, snoop/invalidate với DMA |
| **Unit — AON/ICG** | `tb_clk_reset_ctrl` | Xcelium 23.09 | **68 checks** | **68/68 PASS** | POR, soft-reset isolation, đóng/mở ICG không nhiễu, bypass `test_en`, bắt sườn wake và `wake_ack` |
| **Unit — CPU RV32IM** | Directed CPU & Branch/MUL suites | Icarus & Xcelium | **13+ suites** | **100% PASS** | `JAL/JALR`, call/return dưới fetch-stall, toàn bộ nhánh có dấu/không dấu kèm forwarding `MEM/WB`, load-use hazard, `MUL/MULH` operand-hold, `WFI` dừng đúng cạnh clock |
| **SoC — Firmware** | `tb_h3_firmware_uart_packet` | Icarus & Xcelium | Toàn diện | **PASS** | Giao thức UART CRC16 end-to-end, chuyển đổi Context 0/1, encrypt/decrypt, tamper `TAG_FAIL`, đổi `ECO/PERF`, đọc counter |
| **SoC — Large DMA** | `tb_h3_firmware_dma_packet` (1 KiB & 8 KiB) | Icarus, Verilator, Xcelium | **1 KiB & 8 KiB** | **PASS** | Nạp gói dài qua UART → lưu DMEM → ASCON DMA @ 100/200/250 MHz → kiểm chứng bản mã/bản rõ & chặn hoàn toàn gói 8 KiB bị sửa 1 bit tag |
| **SoC — Consolidated** | `run_xcelium_h3_pre_cdc_regression.csh` (`xrun_pre_cdc_20261021_143402`) | **Cadence Xcelium 23.09** | **19/19 groups** | **19/19 PASS** | Hồi quy tổng thể bản đóng băng CPU-ICG Stage-B khớp mã băm SHA-256 giữa máy trạm và server ASIC |

---

## 7. Kết quả Hiệu năng Mô phỏng RTL & Đối chứng Đa ngữ cảnh

*(Tất cả số liệu trong Mục 7 được trích xuất trực tiếp từ thư mục `results/*.csv` ở tần số mô hình tham chiếu **100 MHz**).*

### 7.1. Thông lượng đường truyền ASCON-DMA theo kích thước gói tin (`results/ascon_dma_pipeline_tput.csv`)
Đo thuần túy trên datapath phần cứng từ xung `DMA_START` tới khi hoàn tất giao dịch ghi cuối cùng ra bộ nhớ (không bao gồm độ trễ truyền chuỗi UART nối tiếp):

| Kích thước Payload (Bytes) | Chu kỳ xử lý công bằng (`fair_cycles`) | Chu kỳ hoàn tất (`done_cycles`) | Số khối xuất Core (`16B/block`) | Khoảng cách trung bình giữa 2 khối (`avg_gap`) | Thông lượng mô phỏng @ 100 MHz (Mbps) | Thông lượng mô phỏng @ 100 MHz (Gbit/s) |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **128 B** | 50 | 52 | 8 | 4.00 cycles | 2,048.00 Mbps | **2.048 Gbit/s** |
| **256 B** | 84 | 86 | 16 | 4.00 cycles | 2,438.10 Mbps | **2.438 Gbit/s** |
| **512 B** | 152 | 154 | 32 | 4.00 cycles | 2,694.74 Mbps | **2.695 Gbit/s** |
| **1,024 B (1 KiB)** | 288 | 290 | 64 | 4.00 cycles | 2,844.44 Mbps | **2.844 Gbit/s** |
| **2,048 B (2 KiB)** | 560 | 562 | 128 | 4.00 cycles | 2,925.71 Mbps | **2.926 Gbit/s** |
| **4,096 B (4 KiB)** | 1,104 | 1,106 | 256 | 4.00 cycles | 2,968.12 Mbps | **2.968 Gbit/s** |
| **8,192 B (8 KiB)** | 2,192 | 2,194 | 512 | 4.00 cycles | 2,989.78 Mbps | **2.990 Gbit/s** |

*Nhận xét:* Nhờ hàng đợi FIFO kết hợp cơ chế nạp nhìn trước (read-ahead/skid buffer), khoảng cách xuất dữ liệu giữa hai khối 128-bit liên tiếp đạt mức lý tưởng **4.00 chu kỳ** (`max_core_out_gap = 4`), đưa thông lượng tiệm cận trần lý thuyết **~3.0 Gbit/s** ở gói 8 KiB (@ 100 MHz).

### 7.2. Hiệu quả tối ưu hóa kiến trúc DMA qua các bước (`results/ascon_dma_optimized_sweep.csv`)

| Payload | Trước tối ưu (Cycles / Mbps) | Ghép kênh DMA 128b / WR 64b (Cycles / Mbps) | Bổ sung Read-Ahead RD16 (Cycles / Mbps) | Mức cải thiện (`Gain`) |
| ---: | :---: | :---: | :---: | :---: |
| **128 B** | 100 cycles / 1,024.00 Mbps | 94 cycles / 1,089.36 Mbps | **77 cycles / 1,329.87 Mbps** | **1.299×** |
| **256 B** | 170 cycles / 1,204.71 Mbps | 163 cycles / 1,256.44 Mbps | **128 cycles / 1,600.00 Mbps** | **1.328×** |

### 7.3. Đối chứng công bằng: Đa ngữ cảnh `EcoSecure (2-Bank CRF)` vs. `Không có CRF (Reload Lower-Bound)`
*(Nguồn: `results/h3_fair_comparison.csv` & `results/h3_energy_proxy.csv` — đo toàn trình từ CPU chuyển phiên + kích hoạt DMA trên hệ thống SoC ở 100 MHz).*

Khi không có CRF, mỗi lần chuyển đổi giữa các luồng cảm biến khác nhau, CPU bắt buộc phải thực hiện tối thiểu **12 lần ghi MMIO** (nạp lại 4 từ Key, 4 từ Nonce, Mode, cấu hình AD/chiều dài...), tiêu tốn cận dưới **432 chu kỳ** điều khiển. Với CRF của EcoSecure Gateway, CPU chỉ thực hiện **1 lần ghi MMIO** vào `CONTEXT_SEL` (`36` chu kỳ ở mức hàm C firmware, `1` chu kỳ chốt phần cứng):

| Kích thước gói tin | Chu kỳ DMA thuần | EcoSecure (+Context Select `36 cyc`) | Thông lượng hiệu dụng EcoSecure | Không có CRF (+Reload `432 cyc`) | Thông lượng Không có CRF | Hệ số tăng tốc toàn trình (`Speedup`) | Số lần ghi Bus MMIO (`Eco` vs `No-CRF`) | Giảm chi phí năng lượng giao dịch (`Green Cost Speedup`) |
| ---: | ---: | ---: | ---: | ---: | ---: | :---: | :---: | :---: |
| **128 B** | 92 | **128 cycles** | **800.00 Mbps** | 524 cycles | 195.42 Mbps | **4.09×** | **1** vs. 12 | **4.59×** (`136` vs `624`) |
| **256 B** | 160 | **196 cycles** | **1,044.90 Mbps** | 592 cycles | 345.95 Mbps | **3.02×** | **1** vs. 12 | **3.39×** (`204` vs `692`) |
| **512 B** | 312 | **348 cycles** | **1,177.01 Mbps** | 744 cycles | 550.54 Mbps | **2.14×** | **1** vs. 12 | **2.37×** (`356` vs `844`) |
| **1,024 B** | 584 | **620 cycles** | **1,321.29 Mbps** | 1,016 cycles | 806.30 Mbps | **1.64×** | **1** vs. 12 | **1.78×** (`628` vs `1,116`) |

*Ý nghĩa thực tiễn:* Với các gói tin IoT điển hình có kích thước nhỏ và vừa (`128 B – 256 B`), việc tránh nạp lại ngữ cảnh giúp tăng thông lượng hiệu dụng toàn hệ thống lên **3.02× – 4.09×** và giảm **91.7%** lưu lượng ghi cấu hình trên bus AXI4 MMIO.

---

## 8. Báo cáo Tài nguyên & PPA trên FPGA PYNQ-Z2 (Vivado 2021.2)

- **Thiết bị đích:** Xilinx Zynq-7000 SoC `xc7z020clg400-1` (Board **PYNQ-Z2**, triển khai thuần trên miền Programmable Logic `PL-only`, xung đầu vào 125 MHz qua khối `MMCME2_ADV`).
- **Tổng quỹ tài nguyên chip `xc7z020clg400-1`:** `53,200` Slice LUTs (`17,400` LUTRAMs), `106,400` Flip-Flops, `140` khối RAMB36 (tương đương `280` RAMB18 = 4.9 Mb), `220` khối DSP48E1.

### 8.1. Tổng hợp Timing, DRC & Công suất ước lượng của Bản chạy thật trên mạch (20 MHz)
*(Nguồn: `h3_fpga/reports/fpga_bringup_20261012_20mhz_uartpoll_14jobs/` và bản sạch DRC `phase0_fpga_safe_r3_20mhz_20261025/`)*

| Chỉ số đánh giá | Bản đã nạp & chạy thật trên PYNQ-Z2 (`uartpoll_14jobs`) | Bản tối ưu chuẩn hóa BRAM Reset (`fpga_safe_r3_20mhz`) | Ghi chú kỹ thuật |
| :--- | :--- | :--- | :--- |
| **Tần số vận hành SoC** | **20.0 MHz** (chu kỳ `50.0 ns`, UART `115200 8N1`) | **20.0 MHz** (chu kỳ `50.0 ns`) | Chia từ 125 MHz qua MMCM (`6 / 37.5`) |
| **Post-Route Setup (`WNS` / `TNS`)** | **`+6.150 ns`** / **`0.000 ns`** (`0` failing endpoints / `60,461`) | **`+25.534 ns`** / **`0.000 ns`** (`0` failing) | Đạt 100% ràng buộc thời gian |
| **Post-Route Hold (`WHS` / `THS`)** | **`+0.014 ns`** / **`0.000 ns`** (`0` failing endpoints / `60,461`) | **`+0.039 ns`** / **`0.000 ns`** (`0` failing) | Không có vi phạm giữ mẫu ở cả 2 góc Slow/Fast |
| **Pulse Width (`WPWS` / `TPWS`)** | **`+2.000 ns`** / **`0.000 ns`** (`0` failing / `23,159`) | Đạt chuẩn (`0` failing) | Cây clock MMCM sạch |
| **Kiểm tra DRC & RAMB Async** | `0` Errors (còn cảnh báo `REQP-1839` trên reset bất đồng bộ BRAM) | **`0` Errors, `0` vi phạm `REQP-1839 / 1840`** | Đã xử lý triệt để bằng cờ `FPGA_SYNC_RESET` |
| **Vivado Vectorless Power Estimate** | **0.663 W** Total (`0.547 W` Dynamic + `0.116 W` Static) | Chờ đo SAIF theo workload thực tế | *Chỉ là ước lượng vectorless của tool, không phải công suất đo nguồn mạch* |
| **Kiểm thử phần cứng thực tế** | **PASS 100% trên COM6** (`HELLO KAT PASS`, Context 0 & 1, Encrypt/Decrypt, Tamper `TAG_FAIL` 0-byte) | Sẵn sàng nạp regression vòng cuối | Bitstream SHA256: `7b901c22...0374dc` |

### 8.2. Bảng Phân bổ Tài nguyên FPGA Chi tiết theo Cây Phân cấp Module (Post-Route Hierarchical Utilization)
*(Trích xuất nguyên bản từ `h3_fpga/reports/fpga_bringup_20261012_20mhz_uartpoll_14jobs/utilization_impl.rpt`)*

| Phân cấp Instance | Tên Module RTL | Total LUTs | Logic LUTs | LUTRAMs | Flip-Flops (FFs) | RAMB36 | DSP48 | Tỷ lệ LUT trên Zynq-7020 (`53,200`) |
| :--- | :--- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **`h3_pynq_z2_top` (Toàn chip)** | **(Top Wrapper + MMCM + Debounce)** | **30,075** | **27,409** | **2,666** | **20,455** | **16** | **4** | **56.53%** *(FF: 19.22%, BRAM: 11.43%, DSP: 1.82%)* |
| ├─ `(wrapper logic)` | `h3_pynq_z2_top` | 42 | 42 | 0 | 69 | 0 | 0 | 0.08% |
| └─ **`u_soc`** | **`h3_soc_top`** | **30,033** | **27,367** | **2,666** | **20,386** | **16** | **4** | **56.45%** |
|  ├─ **`u_ascon` (Tổng IP Mật mã + DMA)** | **`ascon_ip_top`** | **17,962** | **17,704** | **258** | **10,600** | **0** | **0** | **33.76%** |
|  │ ├─ `u_core_cpu` *(Lõi ASCON)* | `ascon_CORE` | 6,973 | 6,973 | 0 | 1,746 | 0 | 0 | 13.11% |
|  │ │ ├─ `u_perm` *(Hoán vị)* | `ascon_PERMUTATION` | 5,704 | 5,704 | 0 | 645 | 0 | 0 | 10.72% |
|  │ │ ├─ `u_ctrl` *(FSM 17 trạng thái)* | `ascon_CONTROLLER` | 1,011 | 1,011 | 0 | 7 | 0 | 0 | 1.90% |
|  │ │ ├─ `u_dp` *(XOR & Padding)* | `ascon_DATAPATH` | 192 | 192 | 0 | 129 | 0 | 0 | 0.36% |
|  │ │ ├─ `u_init` *(Khởi tạo)* | `ascon_INITIALIZATION` | 0 | 0 | 0 | 514 | 0 | 0 | 0.00% |
|  │ │ ├─ `u_state_reg` *(320-bit)* | `ascon_STATE_REGISTER` | 0 | 0 | 0 | 320 | 0 | 0 | 0.00% |
|  │ │ ├─ `u_tag_gen` | `ascon_TAG_GENERATOR` | 65 | 65 | 0 | 129 | 0 | 0 | 0.12% |
|  │ │ └─ `u_tag_cmp` | `ascon_TAG_COMPARATOR` | 1 | 1 | 0 | 2 | 0 | 0 | <0.01% |
|  │ ├─ `u_dma` *(Bộ điều khiển DMA)* | `ascon_dma` | 7,476 | 7,218 | 258 | 6,086 | 0 | 0 | 14.05% |
|  │ │ ├─ `u_ctrl_fsm` *(FSM + Auth Buf)* | `dma_ctrl_fsm` | 6,252 | 6,252 | 0 | 5,294 | 0 | 0 | 11.75% |
|  │ │ ├─ `u_rd_engine` | `dma_read_engine` | 501 | 501 | 0 | 423 | 0 | 0 | 0.94% |
|  │ │ ├─ `u_wr_engine` | `dma_write_engine` | 274 | 274 | 0 | 302 | 0 | 0 | 0.52% |
|  │ │ ├─ `u_wr_fifo` | `sync_fifo` | 232 | 60 | 172 | 16 | 0 | 0 | 0.44% |
|  │ │ ├─ `u_rd_fifo` | `sync_fifo` | 166 | 80 | 86 | 14 | 0 | 0 | 0.31% |
|  │ │ └─ `u_atu` + `err_latch` + `snoop` | `dma_atu / err / snoop` | 52 | 52 | 0 | 37 | 0 | 0 | 0.10% |
|  │ ├─ `u_slave` *(2-Bank CRF + MMIO)* | `ascon_axi_slave` | 3,498 | 3,498 | 0 | 2,733 | 0 | 0 | 6.58% |
|  │ └─ `u_wdt` *(Watchdog Timer)* | `ascon_watchdog` | 45 | 45 | 0 | 33 | 0 | 0 | 0.08% |
|  ├─ **`u_cpu0` (Vi xử lý RISC-V RV32IM)** | **`riscv_cpu_core`** | **3,764** | **3,764** | **0** | **3,238** | **0** | **4** | **7.08%** |
|  │ ├─ `id_ex_reg` *(kèm ALU/MUX tổ hợp)* | `PIPELINE_REG_ID_EX` | 1,841 | 1,841 | 0 | 241 | 0 | 0 | 3.46% |
|  │ ├─ `register_file` *(32×32-bit)* | `reg_file` | 577 | 577 | 0 | 992 | 0 | 0 | 1.08% |
|  │ ├─ `lsu_unit` *(Load/Store Unit)* | `LSU` | 561 | 561 | 0 | 696 | 0 | 0 | 1.05% |
|  │ ├─ `if_id / ex_mem / mem_wb / IFU` | Các tầng Pipeline & CSR | 708 | 708 | 0 | 1,210 | 0 | 0 | 1.33% |
|  │ └─ `multiplier_unit` *(RV32M)* | `riscv_multiplier` | 81 | 81 | 0 | 99 | 0 | **4** | 0.15% *(4 DSP48)* |
|  ├─ **`u_dcache0` (L1 Data Cache 8 KB)** | **`dcache_top`** | **2,991** | **2,735** | **256** | **3,289** | **0** | **0** | **5.62%** |
|  │ ├─ `controller_inst` *(Flush + Snoop)* | `dcache_controller` | 1,631 | 1,631 | 0 | 1,443 | 0 | 0 | 3.07% |
|  │ ├─ `tag_array_inst` | `dcache_tag_array` | 529 | 529 | 0 | 1,562 | 0 | 0 | 0.99% |
|  │ ├─ `data_array_inst` | `dcache_data_array` | 256 | 0 | 256 | 0 | 0 | 0 | 0.48% |
|  │ └─ `axi_interface` + top glue | `dcache_axi_interface` | 583 | 583 | 0 | 284 | 0 | 0 | 1.10% |
|  ├─ **`u_imem` (Bộ nhớ lệnh 64 KB)** | **`inst_mem_axi_slave`** | **2,415** | **263** | **2,152** | **120** | **0** | **0** | **4.54%** *(suy diễn LUTRAM)* |
|  ├─ **`u_dmem` (Bộ nhớ dữ liệu 64 KB)** | **`data_mem_axi4_slave`** | **234** | **234** | **0** | **87** | **16** | **0** | **0.44%** *(16 khối RAMB36)* |
|  ├─ **`u_crossbar` + `width_conv` + `snoop`** | **Hệ thống Bus AXI4 3M×6S** | **1,233** | **1,233** | **0** | **582** | **0** | **0** | **2.32%** |
|  ├─ **`u_uart` (UART TX128 / RX64)** | **`uart_top`** | **737** | **737** | **0** | **1,690** | **0** | **0** | **1.39%** |
|  ├─ **`u_soc_ctrl` + `u_clint`** | **Điều khiển & Timer** | **561** | **561** | **0** | **575** | **0** | **0** | **1.05%** |
|  └─ **`u_power_manager`** | **`h3_power_manager`** | **129** | **129** | **0** | **129** | **0** | **0** | **0.24%** |

### 8.3. Nhật ký Toàn bộ các Lần chạy Khảo sát & Đóng Tần số FPGA (Vivado Frequency Ladder)
*(Tổng hợp đầy đủ từ `h3_fpga/reports/` và `docs/11_FPGA_200MHZ_CLOSURE.md`)*

| Mã lần chạy (Run ID) | Tần số đích | Số vòng ASCON / chu kỳ | Kết quả Timing (`WNS` / `WHS`) | Trạng thái & Phân tích kỹ thuật |
| :--- | :---: | :---: | :---: | :--- |
| `fpga_eval_20261011_initial` & `reset_fix` | 100 MHz | 12 (trải phẳng) | Fail timing & nghẽn định tuyến | Phát hiện & sửa triệt để lỗi multi-driver trong D-Cache; chuỗi 12 vòng tổ hợp quá sâu cho FPGA |
| `fpga_eval_20261011_linecache_10jobs` | 100 MHz | 12 (trải phẳng) | Fail setup | Suy diễn thành công RAM cho D-Cache, giảm LUT; đường găng chuyển sang điều khiển ASCON-DMA |
| **`fpga_bringup_20261012_20mhz_uartpoll`** | **20 MHz** | 4 | **`+6.150 ns` / `+0.014 ns`** | **ĐÃ NẠP & CHẠY THÀNH CÔNG TRÊN PYNQ-Z2** (Baseline demo hiện hành) |
| **`fmax_closure_20261025_bringup_20` (R3)** | **20 MHz** | 4 | **`+25.534 ns` / `+0.039 ns`** | **PASSED OFFLINE** — Xóa sạch 18 cảnh báo `REQP-1839/1840` trên BRAM (`memory DRC = 0`) |
| **`fmax_closure_20261025_bringup_625`** | **62.5 MHz** | 4 | **`+1.199 ns` / `+0.044 ns`** | **PASSED** — Đóng sạch timing post-route & memory DRC ở 62.5 MHz |
| **`fmax_closure_20261025_bringup_75`** | **75.0 MHz** | 4 | **`+0.089 ns` / `+0.045 ns`** | **PASSED** — Trần tối đa của cấu hình 4 vòng/chu kỳ trên Zynq-7020 speed grade `-1` |
| `fmax_closure_20261025_perf_100` | 100 MHz | 4 | `-1.264 ns` / `+0.017 ns` | Bị từ chối theo quy chuẩn chất lượng (chuỗi 4 vòng ASCON vượt chu kỳ 10 ns trên LUT FPGA) |
| `phase3b..3f_20261025_perf_125` | 125 MHz | 2 | `-0.989 → -0.577 ns` | Tối ưu tuần tự: retime cầu IMEM, thêm `core_snapshot` và chụp hình học DMA (giảm TNS từ `-615 ns` xuống `-221 ns`) |
| `phase3g_20261025_perf_125_bramauth` & `100/150 MHz` | 100 / 125 / 150 MHz | 2 (@100–125) & 1 (@150) | Đang hoàn tất post-route | Chuyển Auth-Stage SRAM sang 2 bank BRAM đồng bộ để đóng mốc Release **100 MHz (2 rpc)** và **150 MHz (1 rpc)** |

---

## 9. Báo cáo Tài nguyên & PPA trên Luồng ASIC 45nm (Genus / Joules / PD Handoff)

- **Công nghệ & Thư viện:** Cadence Generic **45nm PDK (`gpdk045` / `gsclib045`)**, góc timing/power Max `slow_vdd1v2` (`PVT_1P08V_125C`, $1.08\text{ V}, 125^\circ\text{C}$) & Min `fast_vdd1v2` (`PVT_1P32V_0C`, $1.32\text{ V}, 0^\circ\text{C}$), kèm thư viện SRAM macro cứng (`MEM1_256X32`, `MEM2_512X32`, `MEM2_1024X32`, `MEM2_4096X32`).
- **Bộ công cụ:** **Cadence Genus Synthesis Solution 23.10-p004_1**, **Cadence Joules 23.10-p104_1**, mô phỏng tạo sóng hoạt động bằng **Cadence Xcelium 23.09-s001**.

### 9.1. QoR Tổng thể của Gói Đóng Băng Bàn Giao Physical Design (`h3_asic_pd`)
*(Nguồn: `h3_asic_pd/reference/genus/reports/qor.rpt` — Run ID chuẩn: `h3_250mhz_cpu_icg_stageb_20261017_081231`)*

| Hạng mục QoR | Giá trị đạt được | Ý nghĩa & Trạng thái |
| :--- | :--- | :--- |
| **Module Top & Số file RTL đóng băng** | `h3_soc_top` (82 file RTL kiểm chứng SHA-256) | Không còn module rỗng hay tham chiếu chưa phân giải (`0 unresolved`) |
| **Tần số & Chu kỳ xung nhịp đích** | **250.0 MHz** (`clk = 4000.0 ps`) | Tăng **2.5×** so với mốc baseline 100 MHz ban đầu |
| **Setup Critical Path Slack (`WNS`)** | **`+18.9 ps`** | Đạt yêu cầu dương (`>= 0 ps`) ở góc chậm nhất `1.08V, 125°C` |
| **Total Negative Slack (`TNS`) & Violating Paths** | **`0.0 ps`** / **`0` đường vi phạm** | Toàn bộ các nhóm đường truyền trong SoC đóng kín timing |
| **Tổng số phần tử lá (`Leaf Instance Count`)** | **`70,069` instances** | Bao gồm `69,993` standard cells + `76` SRAM macros |
| **Diện tích phần tử (`Total Cell Area`)** | **`39,127,066.634 µm²`** (`39.127 mm²`) | Trong đó **Standard-Cell Logic chỉ chiếm `230,852.052 µm²` (`0.231 mm²`, 0.59%)**; 76 macro SRAM chiếm `38.896 mm²` (99.41%) |
| **Diện tích dây nối ước lượng (`Net Area`)** | **`95,173.294 µm²`** | Chế độ `global` interconnect |
| **Tổng diện tích Pre-Layout (`Total Area`)** | **`39,222,239.928 µm²`** (`39.222 mm²`) | Bàn giao netlist `.vg` và SDC sang Cadence Innovus P&R |

### 9.2. Thống kê Chi tiết Phân loại Cell Chuẩn, Macro SRAM & Tế bào Clock-Gating
*(Trích xuất trực tiếp từ `h3_asic_pd/reference/genus/reports/gates.rpt`)*

| Phân nhóm linh kiện (`Type / Library`) | Số lượng Instances | Diện tích (`µm²`) | Tỷ trọng diện tích | Chi tiết cấu thành trong kiến trúc |
| :--- | ---: | ---: | ---: | :--- |
| **SRAM Macro `MEM2_4096X32`** (16 KB/macro) | 48 | `36,656,116.481` | 93.68% | `IMEM` (32 macros cho 2 cổng đọc 64 KB) + `DMEM` (16 macros cho 64 KB) |
| **SRAM Macro `MEM2_512X32`** (2 KB/macro) | 8 | `1,264,781.952` | 3.23% | `Auth-Stage SRAM` (4 macros = 8 KiB) + `DMA RD_FIFO` (2 macros) + `DMA WR_FIFO` (2 macros) |
| **SRAM Macro `MEM1_256X32`** (1 KB/macro) | 20 | `975,316.150` | 2.49% | `L1 D-Cache Data Array` (`dcache0`: 5 cụm × 4 bank = 20 macros) |
| *Cộng nhóm Bộ nhớ cứng (`timing_model`)* | ***76*** | ***38,896,214.582*** | ***99.41%*** | *Toàn bộ bộ nhớ lớn & FIFO sâu được ánh xạ sang SRAM cứng* |
| **Sequential Flip-Flops** (`SDFF*`, `DFF*`) | 16,579 | `123,995.178` | 0.32% | Thanh ghi pipeline CPU, 2-bank CRF, 320-bit ASCON state, Tag array, UART FIFO |
| **Combinational Logic Gates** (`AOI`, `XNOR`, `NAND`...) | 49,618 | `102,285.360` | 0.26% | 4 vòng hoán vị ASCON, ALU/Multiplier RV32IM, bộ giải mã AXI4 Crossbar |
| **Inverters & Buffers** (`INV*`, `BUF*`, `CLK*`) | 3,755 | `4,346.136` | 0.01% | Đệm tải và đảo pha logic (`3,511` inverters + `244` buffers) |
| **Integrated Clock-Gating (`ICG`)** | **41** | **`225.378`** | **<0.01%** | **`40 × TLATNCAX2`** (`218.880 µm²`, khóa clock cổng SRAM) + **`1 × TLATNTSCAX2`** (`6.498 µm²`, khóa clock `CPU0` khi `WFI` có chân `SE`) |
| *Cộng nhóm Standard Cells (`slow_vdd1v2`)* | ***69,993*** | ***230,852.052*** | ***0.59%*** | *Tương đương khoảng ~169k cổng chuẩn NAND2X1 — cực kỳ nhỏ gọn* |
| **TỔNG TOÀN CHIP (`h3_soc_top`)** | **70,069** | **39,127,066.634** | **100.00%** | *(Chưa cộng `95,173.294 µm²` net area)* |

### 9.3. Bảng Phân bổ Diện tích & Số lượng Cell ASIC theo Cây Phân cấp Module
*(Trích xuất trực tiếp từ `h3_asic_pd/reference/genus/reports/area.rpt`)*

| Phân cấp Instance | Module chức năng | Số lượng Cell (`Cell-Count`) | Cell Area (`µm²`) | Net Area (`µm²`) | Total Area (`µm²`) | Ghi chú cấu trúc (Logic vs. SRAM) |
| :--- | :--- | ---: | ---: | ---: | ---: | :--- |
| **`h3_soc_top` (Toàn SoC)** | **Top-level SoC** | **70,069** | **39,127,066.63** | **95,173.29** | **39,222,239.93** | **76 SRAM macros + 69,993 std-cells** |
| ├─ **`u_ascon` (Tổng IP Mật mã + DMA)** | **`ascon_ip_top` (`4-rnd/cyc`)** | **33,704** | **1,365,467.78** | **43,364.72** | **1,408,832.50** | **Gồm 8× `MEM2_512X32` (`1.265 mm²`) + ~`100,686 µm²` std-cells** |
| │ ├─ `u_core_cpu` *(Lõi ASCON)* | `ascon_CORE` | 13,707 | 36,795.44 | 16,091.38 | **52,886.82** | 100% Standard Cells (`0.053 mm²`) |
| │ │ ├─ `u_perm` *(4 vòng tổ hợp)* | `ascon_PERMUTATION` | 8,886 | 21,660.23 | 9,867.30 | 31,527.53 | Mỗi vòng `ASCON_ROUND_COMB` chỉ ~`5,250 µm²` |
| │ │ ├─ `u_dp` *(XOR & Padding)* | `ascon_DATAPATH` | 1,850 | 3,708.31 | 1,896.86 | 5,605.17 | Xử lý rate 128-bit & mask giải mã |
| │ │ ├─ `u_init` *(Khởi tạo)* | `ascon_INITIALIZATION` | 556 | 4,298.26 | 496.32 | 4,794.58 | Ghép IV, Key, Nonce |
| │ │ ├─ `u_state_reg` *(320-bit)* | `ascon_STATE_REGISTER` | 341 | 2,660.08 | 130.76 | 2,790.84 | 320 Flip-Flops trạng thái |
| │ │ ├─ `u_tag_gen` + `u_tag_cmp` | Sinh & So khớp Tag 128b | 436 | 1,810.89 | 272.30 | 2,083.19 | So khớp phần cứng 128-bit |
| │ │ └─ `u_ctrl` *(FSM chính)* | `ascon_CONTROLLER` | 145 | 274.63 | 163.15 | 437.77 | Máy trạng thái cực gọn |
| │ ├─ `u_dma` *(DMA + Auth SRAM + FIFOs)* | `ascon_dma` | 10,490 | 1,295,249.71 | 12,535.67 | **1,307,785.37** | Chứa 8× `MEM2_512X32` + 16× `TLATNCAX2` |
| │ │ ├─ `u_auth_stage_sram` *(8 KiB)* | `h3_auth_stage_sram` | 242 | 632,999.05 | 305.65 | 633,304.71 | 4× `MEM2_512X32` + 8× port-ICG (Fail-closed) |
| │ │ ├─ `u_rd_fifo` + `u_wr_fifo` | SRAM-backed 64b FIFOs | 454 | 634,448.79 | 573.54 | 635,022.33 | 4× `MEM2_512X32` + 8× port-ICG |
| │ │ └─ `rd/wr_engine` + `fsm` + `atu` | Logic điều khiển DMA | 9,794 | 27,801.87 | 11,656.48 | 39,458.33 | Thuần logic điều khiển burst & ATU |
| │ ├─ `u_slave` *(2-Bank CRF + Snapshot)* | `ascon_axi_slave` | 9,035 | 32,228.71 | 11,741.87 | **43,970.58** | Lưu 2 bank ngữ cảnh + snapshot + fail-closed reg |
| │ └─ `u_wdt` | `ascon_watchdog` | 164 | 466.49 | 191.60 | 658.09 | Bộ đếm bảo vệ treo |
| ├─ **`u_cpu0` (Vi xử lý RISC-V RV32IM)** | **`riscv_cpu_core`** | **16,008** | **52,571.90** | **22,007.91** | **74,579.81** | **100% Standard Cells (`0.075 mm²`)** |
| │ ├─ `register_file` *(32×32b)* | `reg_file` | 3,498 | 14,606.14 | 4,404.00 | 19,010.14 | Tập thanh ghi đa cổng |
| │ ├─ `multiplier_unit` *(RV32M)* | `riscv_multiplier` | 2,888 | 7,674.82 | 3,959.48 | 11,634.30 | Có khóa toán hạng `mul_enable v5` |
| │ ├─ `lsu_unit` *(Load/Store)* | `LSU` | 2,037 | 7,743.56 | 2,603.69 | 10,347.26 | Giao tiếp D-Cache |
| │ ├─ `arithmetic_logic_unit` | `alu` | 1,098 | 2,170.33 | 1,297.57 | 3,467.90 | ALU 32-bit |
| │ └─ Pipeline regs, IFU, Hazard, CSR | Các khối điều khiển lõi | 6,487 | 20,377.05 | 9,743.17 | 30,120.21 | Đã tách `ID/EX` control & payload |
| ├─ **`u_dcache0` (L1 D-Cache 8 KB)** | **`dcache_top`** | **9,435** | **1,013,014.81** | **13,092.31** | **1,026,107.12** | **20× `MEM1_256X32` (`0.975 mm²`) + Tag/Snoop logic** |
| ├─ **`u_imem` (Bộ nhớ lệnh 64 KB)** | **`inst_mem_axi_slave`** | **541** | **24,438,805.66** | **814.74** | **24,439,620.41** | **32× `MEM2_4096X32` (2R1W) + 16× port-ICG** |
| ├─ **`u_dmem` (Bộ nhớ dữ liệu 64 KB)** | **`data_mem_axi4_slave`** | **579** | **12,220,196.27** | **853.36** | **12,221,049.64** | **16× `MEM2_4096X32` (1R1W) + 8× port-ICG** |
| ├─ **`u_uart` + `u_uart_boot`** | **Giao tiếp UART & Boot** | **3,940** | **19,030.59** | **5,748.63** | **24,779.22** | TX FIFO 128B, RX FIFO 64B (đã sửa từ 2048B) |
| ├─ **`u_crossbar` + `width_conv` + `snoop_bus`** | **Hạ tầng kết nối AXI4** | **2,775** | **8,323.59** | **2,643.43** | **10,967.02** | Crossbar 3M×6S + đổi độ rộng 64→32b + snoop bus |
| ├─ **`u_soc_ctrl` + `u_clint`** | **Điều khiển SoC & CLINT** | **2,346** | **7,615.31** | **2,875.36** | **10,490.68** | Thanh ghi hệ thống & bộ định thời 64-bit |
| ├─ **`u_power_manager`** | **`h3_power_manager`** | **625** | **1,822.18** | **538.59** | **2,360.77** | 4 bộ đếm PPA 32-bit |
| └─ **`u_aon_clock_reset_ctrl`** | **Mạch AON Wake & CPU ICG** | **26** | **91.31** | **18.80** | **110.11** | **Chi phí diện tích cực nhỏ (`110 µm²`, gồm 1 `TLATNTSCAX2`)** |

### 9.4. Lịch sử Tiến hóa Tối ưu hóa PPA qua các Thế hệ ASIC (100 MHz → 200 MHz → 250 MHz)
*(Tổng hợp đầy đủ từ sổ cái kỹ thuật `h3_asic/PHASE_RUN_LEDGER.md` — minh chứng quá trình đồng tối ưu kiến trúc dựa trên số đo thực nghiệm)*

| Thế hệ / Run ID | Mục tiêu Xung nhịp | Thay đổi Kiến trúc / RTL cốt lõi | Kết quả Timing (`WNS` / `TNS`) | Số lượng Cell / SRAM / ICG | Kết quả Dynamic Power & Energy (Joules VCD) | Đánh giá & Quyết định kỹ thuật |
| :--- | :---: | :--- | :---: | :---: | :--- | :--- |
| **1. Baseline 100 MHz** (`h3_syn_20261013`) | 100 MHz (`10.0 ns`) | Bản gốc 2 CPU / I-Cache, 12 vòng ASCON tổ hợp, chưa ICG | `+511.4 ps` / `0` | 137,804 cells / 100 SRAMs / 0 ICG | Active/KAT Dynamic: **`~961.3 mW`** (SRAM chiếm >95% internal power) | Làm mốc tham chiếu ban đầu; phát hiện SRAM mở clock liên tục gây tốn điện |
| **2. AuthStage-512 + Cache Prune** (`20261014_154336`) | 100 MHz (`10.0 ns`) | Thu gọn Auth-Stage về `MEM2_512X32` + cắt bỏ cache thừa cho cấu hình 1 CPU (`ENABLE_CPU1=0, USE_ICACHE=0`) | `+511.4 ps` / `0` | Giảm **28 SRAM macros** (100 → **72 SRAMs**), giảm ~4.2% diện tích | Active 1-KiB DMA (`11.59 µs`): Dynamic `956.86 mW`, Energy `11.090 µJ/pkt` | Chốt cấu trúc bộ nhớ gọn (72 macros) làm nền tảng tối ưu năng lượng |
| **3. SRAM-Port ICG** (`h3_sram_port_icg_20261014`) | 100 MHz (`10.0 ns`) | Chèn tường minh **32 tế bào `TLATNCAX2`** khóa clock từng cổng SRAM theo tín hiệu `CE` | `+511.4 ps` / `0` | 72 SRAMs / **32 ICGs** (`+184 µm²`, chỉ +0.0005% area) | Active 1-KiB DMA Dynamic giảm **`956.86 → 48.36 mW` (-94.95%!)**; Energy giảm **`11.090 → 0.561 µJ/pkt`** | **Bước ngoặt năng lượng số 1:** Xóa bỏ lãng phí clock nội bộ trên các bank SRAM rảnh |
| **4. Iterative 4-Round & Mode0** (`h3_200mhz_iter4_20261015`) | **200 MHz** (`5.0 ns`) | Đổi ASCON từ 12 vòng phẳng sang **lặp 4 vòng/chu kỳ** + đưa UART RX FIFO từ `2048B` (sim) về `64B` (hw) | **`+208.6 ps`** / `0` | 72 SRAMs / 32 ICGs; **giảm 36.16% diện tích std-cell** | Active 1-KiB DMA (`5.795 µs`, **1.415 Gbit/s**): Dynamic `69.68 mW`, Energy giảm tiếp **`0.561 → 0.404 µJ/pkt` (-27.96%)** (`49.29 pJ/bit`) | **Bước ngoặt PPA số 2:** Tăng gấp đôi thông lượng, giảm 36% logic và giảm 28% năng lượng/gói |
| **5. Chuỗi đóng Timing 250 MHz v1 → v7** (`20261015–1016`) | **250 MHz** (`4.0 ns`) | v1: khóa counter + giữ payload flush (`+6.4 ps`) → v2: tách `ID/EX` (`+0.6 ps`) → v3: `JALR` fast-path (`+13.7 ps`) → v4: DMA cfg snapshot → v5: `MUL` enable (`+25.3 ps`) → v6: `ATU` src snapshot (`+37.3 ps`) → **v7: Branch-compare fast-path** | **`+44.4 ps`** / `0` | 72 SRAMs / 32 ICGs (`38.605 mm²`) | Active 1-KiB DMA (`4.636 µs`, **1.769 Gbit/s**): Dynamic `87.17 mW`, Energy **`0.404 µJ/pkt`** | Đóng thành công 250 MHz (+25% thông lượng so với 200 MHz với cùng mức năng lượng/gói `~0.404 µJ`) |
| **6. DMA SRAM-FIFO v8** (`20261016_210747`) | **250 MHz** (`4.0 ns`) | Chuyển `RD_FIFO` & `WR_FIFO` từ flip-flop sang 4 macro `MEM2_512X32` + look-ahead FWFT | **`+44.4 ps`** / `0` | **70,043 cells (-24.1%)**, FFs giảm **-42.1%**; **76 SRAMs / 40 ICGs** | Active 1-KiB DMA Dynamic giảm nhẹ `87.17 → 86.05 mW`, Energy **`0.399 µJ/pkt` (-1.29%)** | Cắt giảm mạnh mật độ thanh ghi tuần tự và cây clock flip-flop cho Physical Design |
| **7. CPU-Only WFI ICG Stage-B (Bản Đóng Băng PD)** (`20261017_081231`) | **250 MHz** (`4.0 ns`) | Tích hợp `h3_aon_clock_reset_ctrl` + **1 tế bào `TLATNTSCAX2`** khóa `clk_cpu` khi `WFI & quiescent` + giữ 3 chu kỳ wake | **`+18.9 ps`** / `0` | **70,069 cells** (`+161 µm²`); **76 SRAMs / 41 ICGs** | Active DMA giữ nguyên **1.769 Gbit/s** (`0.416 µJ/pkt`); **Idle WFI giảm 98.21% CPU0 dynamic power** (`1.468 → 0.026 mW`) | **Bản chuẩn bàn giao PD (`h3_asic_pd`)**: Đạt trọn vẹn mục tiêu *Race-to-Idle* |

### 9.5. Bảng Phân tích Công suất & Năng lượng Đối chứng trên Cadence Joules (@ 250 MHz)
*(Nguồn: `h3_asic/reports/H3_CPU_ICG_STAGEB_RESULT_20261017.md` & `H3_FINAL_ICG_POWER_PERF_FREEZE_20261017.md` — sử dụng cùng cơ sở dữ liệu Genus 250 MHz và sóng VCD Xcelium khớp chính xác từng chu kỳ)*

#### A. Đối chứng Pha Chờ Nhàn Rỗi (Matched 50,000-cycle / `500 µs` WFI Idle Window: `#148385000–#648375000`)
*(Cấu hình đối chứng `Ungated Reference` giữ nguyên toàn bộ 76 SRAM, 40 SRAM ICG và bản thân tế bào `TLATNTSCAX2` của CPU nhưng buộc chân enable `ENABLE_CPU_WFI_ICG=0`, đảm bảo cô lập chính xác 100% hiệu quả của việc dừng xung nhịp `clk_cpu`)*:

| Thành phần đo lường (Cửa sổ Idle `500 µs`) | Tham chiếu Không Gate CPU (`ENABLE_CPU_WFI_ICG = 0`) | Bản Chuẩn Có Gate CPU (`CPU ICG Stage-B = 1`) | Mức Tiết kiệm Tuyệt đối & Phần trăm |
| :--- | ---: | ---: | ---: |
| **Công suất động của Vi xử lý `CPU0` (Internal + Switching)** | `1.468107 mW` | **`0.026274 mW`** (`26.27 µW`) | **`-1.441833 mW` (-98.2103%)** |
| **Chi phí công suất động của chính tế bào `CPU ICG`** | ~`0.40 µW` | **`0.000401 mW`** (`0.401 µW`) | Chi phí tiêu thụ không đáng kể |
| **Năng lượng động tiêu thụ của `CPU0` trong `500 µs`** | `0.734053 µJ` | **`0.013137 µJ`** | **`-0.720916 µJ` (-98.2103%)** |
| **Công suất động toàn chip SoC (`Whole-Chip Dynamic`)** | `29.540688 mW` | **`28.098659 mW`** | **`-1.442029 mW` (-4.8815%)** |
| **Năng lượng động toàn chip SoC trong `500 µs`** | `14.770344 µJ` | **`14.049329 µJ`** | **`-0.721015 µJ` (-4.8815%)** |

*(Độ khớp tuyệt đối giữa mức tiết kiệm của riêng `CPU0` `0.720916 µJ` và mức tiết kiệm của toàn SoC `0.721015 µJ` chứng minh con số cải thiện đến hoàn toàn từ việc ngắt cây clock CPU trong trạng thái WFI, không có sai số nhiễu giữa hai lần chạy).*

#### B. Chi phí Năng lượng Pha Xử lý Tải Nặng (Active 1-KiB ASCON-DMA Window @ 250 MHz)

| Chế độ tải (Workload) | Thời gian cửa sổ | Số chu kỳ thực thi | Thông lượng Datapath | Công suất động SoC (`Dynamic Power`) | Năng lượng động trên gói / bit |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Mã hóa & Xác thực 1 KiB qua ASCON-DMA** | `4.636 µs` | **1,158 cycles** *(không đổi)* | **1.768566 Gbit/s** | **`89.660390 mW`** | **`0.415666 µJ / packet`** (`50.74 pJ / bit`) |

> **Ghi chú bắt buộc về rò tĩnh SRAM (`Leakage Caveat`):** Qua kiểm toán sâu file Liberty PDK (`H3_SRAM_COLLATERAL_AUDIT_20261014.md`), cả 4 họ macro SRAM trong gói thư viện học thuật đều gán hằng số rò mặc định `cell_leakage_power = 100 mW / macro` bất kể dung lượng (khiến 76 macro cộng thành hằng số placeholder `~7.600 W`). Do đó, tổng công suất báo cáo (`~7.628 W`) **không được sử dụng làm số liệu signoff rò tĩnh**; mọi đánh giá tối ưu hóa ở giai đoạn pre-layout đều dựa chuẩn xác trên **Dynamic Power** và **Dynamic Energy per Workload**.

### 9.6. Hồ sơ Đóng gói Bàn giao Physical Design (`h3_asic_pd/`) & Kiểm tra Preflight Cadence Innovus
Gói bàn giao độc lập tại `h3_asic_pd/` đã vượt qua bước kiểm tra tương thích vật lý (`H3_INNOVUS_PREFLIGHT_20261015.md`):
- **Toàn vẹn mã nguồn & Netlist:** Lưu trữ 82 file RTL đóng băng (`SOURCE_SHA256SUMS.txt`), netlist cổng chuẩn đã ánh xạ `reference/genus/outputs_synth/h3_soc_top.vg`, ràng buộc `h3_soc_top_250mhz_cpu_icg.sdc` và script tái tạo `tcl/run_genus_pd_handoff.tcl`.
- **Kiểm tra thư viện vật lý LEF/QRC:** Toàn bộ **176 loại standard-cell masters** được ánh xạ trong netlist và cả **3 họ SRAM macro** (`MEM1_256X32`, `MEM2_512X32`, `MEM2_4096X32`) đều có đầy đủ định nghĩa hình học chân pin, kích thước `SIZE` hợp lệ trong `gsclib045_macro.lef` / SRAM `.lef` và bảng trích xuất ký sinh `gpdk045.tch`, sẵn sàng cho Floorplan, đặt 76 macro SRAM, tổng hợp cây xung nhịp (CTS kiểm toán nhánh `TLATNTSCAX2`), định tuyến và phân tích STA/Voltus sau định tuyến trên **Cadence Innovus**.

---

## 10. Ranh giới Bằng chứng Kỹ thuật (Claim Boundaries) & Lộ trình Mở rộng

Để đảm bảo tính chuẩn mực tuyệt đối khi báo cáo trước hội đồng chuyên môn, đối tác hoặc phản biện học thuật, dự án phân định rõ ranh giới giữa các kết quả đã chứng minh và các hạng mục tiếp theo:

| Hạng mục | Khẳng định ĐƯỢC PHÉP công bố (Có log/report gốc đối chứng) | Khẳng định KHÔNG công bố khi chưa đo bổ sung |
| :--- | :--- | :--- |
| **Chức năng & Bảo mật trên FPGA** | Board **PYNQ-Z2 chạy thật ở 20 MHz**: tự kiểm tra `HELLO KAT PASS`, giao thức UART CRC16, chuyển đổi 2 bank Context 0/1, mã hóa/giải mã đúng chuẩn NIST, sửa 1 bit tag trả `TAG_FAIL` với payload `0 byte`. | Không gọi bản demo 20 MHz hiện tại là bản đã đo tiết kiệm điện trên board; không gọi tốc độ truyền khung UART là tốc độ của DMA. |
| **Thông lượng DMA & Đa ngữ cảnh** | Trong mô phỏng RTL @ 100 MHz: datapath DMA đạt **2.844 Gbit/s** (1 KiB) và **2.990 Gbit/s** (8 KiB); chọn context qua CRF nhanh hơn **1.64× – 4.09×** so với cận dưới nạp lại cấu hình không có CRF. Trong mô phỏng toàn SoC @ 250 MHz ASIC: cửa sổ DMA 1 KiB đạt **1.769 Gbit/s** (`1,158 cycles`). | Không tuyên bố con số `2.99 Gbit/s` là tốc độ đã đo trực tiếp bên ngoài cổng vật lý của board PYNQ-Z2. |
| **Tần số FPGA** | Đã đóng kín timing post-route sạch DRC (`REQP-1839/1840 = 0`) từ **20 MHz đến 75 MHz** cho bản 4 vòng/chu kỳ (`WNS +25.534 ns` @ 20 MHz, `+0.089 ns` @ 75 MHz). | Các mốc **100 MHz (2 rpc)** và **150 MHz (1 rpc)** chỉ công bố thành bản chạy board sau khi hoàn tất post-route `WNS/WHS >= 0` và vượt qua hồi quy phần cứng 100 gói tin. |
| **ASIC 45nm & Năng lượng `ECO/WFI`** | Đã hoàn tất tổng hợp **Genus 250 MHz** (`WNS +18.9 ps`, `TNS 0`, `76 SRAMs`, `41 ICGs`) và phân tích **Joules VCD đối chứng** ở mức **pre-layout**: SRAM-port ICG giảm **94.95%** dynamic power bộ nhớ; CPU WFI ICG giảm **98.21%** dynamic power của CPU0 (`-4.88%` toàn SoC) trong cửa sổ chờ 500 µs. | Không gọi số liệu Joules pre-layout là số đo hậu định tuyến (post-route SPEF), số đo chip silicon thực tế, hay công suất tiêu thụ của board FPGA; không dùng số rò tĩnh SRAM placeholder (`7.6 W`) để so sánh tổng công suất. |

### Lộ trình hoàn thiện tiếp theo
1. **Trên FPGA PYNQ-Z2:** Nạp bản rebuild mới chứa luồng `WFI/ECO` mức FIFO + DMA 1 KiB/8 KiB lên mạch thực tế; đóng mốc timing release **100 MHz / 150 MHz**; xuất báo cáo công suất Vivado dựa trên sóng hoạt động SAIF khớp kịch bản và đo dòng tiêu thụ thực tế bên ngoài board.
2. **Trên nhánh ASIC Physical Design:** Hoàn tất luồng Place & Route, Clock-Tree Synthesis (kiểm tra setup/hold trên chân enable `TLATNTSCAX2`), trích xuất ký sinh `SPEF` trên Cadence Innovus và ký duyệt công suất post-route trên Cadence Voltus với thư viện SRAM được đặc trưng hóa dòng rò thật.
3. **Tích hợp hệ thống đầu cuối:** Ghép nối trực tiếp các nút cảm biến vi điều khiển (ESP32) và giao diện Dashboard giám sát thời gian thực.

---

## 11. Phụ lục Bản đồ Thanh ghi & Nguồn Trích xuất Dữ liệu

### 11.1. Bản đồ Thanh ghi MMIO Khối ASCON Đa ngữ cảnh (Base: `0x2000_0000`)

| Địa chỉ Offset | Tên Thanh ghi | Quyền | Ngân hàng hóa (Banked?) | Mô tả chức năng |
| :---: | :--- | :---: | :---: | :--- |
| `0x000` | `MODE` | R/W | **Có (Bank 0/1)** | Chọn chế độ ASCON-128 / 128a (`bit[0]`) và hướng Encrypt `0` / Decrypt `1` (`bit[1]`) |
| `0x004` | `STATUS` | RO / W1C | Chung | Trạng thái `core_busy`, `done`, `dma_busy`, `dma_done`, **`tag_mismatch` (`bit[6]`)**, `wdt_timeout`, lỗi đọc/ghi/tràn FIFO, cờ KAT |
| `0x008` | `CONTEXT_SEL` | R/W | Chung | Chọn bank ngữ cảnh hiện hành (`0`: Bank 0, `1`: Bank 1) |
| `0x00C` | `IRQ_EN` | R/W | Chung | Cho phép phát ngắt khi hoàn tất hoặc có lỗi bảo mật/DMA |
| `0x010 – 0x01C` | `KEY_0 .. KEY_3` | WO | **Có (Bank 0/1)** | Khóa bí mật 128-bit (chỉ cho ghi, đọc về `0` để chống lộ khóa; bị xóa khi `ZEROIZE`) |
| `0x020` | `CTRL` | WO | Chung | `bit[0]`: `core_start`, `bit[1]`: `soft_rst`, `bit[2]`: `dma_en`, **`bit[3]`: `zeroize`**, `bit[4]`: `kat_start` |
| `0x024 – 0x030` | `NONCE_0 .. NONCE_3` | R/W | **Có (Bank 0/1)** | Vector khởi tạo Nonce 128-bit theo từng phiên cảm biến |
| `0x034` | `DATA_LEN` | R/W | **Có (Bank 0/1)** | Số byte dữ liệu hợp lệ trong chế độ CPU-Direct (`0..16`) |
| `0x040 – 0x04C` | `PTEXT_0 .. PTEXT_3` | R/W | **Có (Bank 0/1)** | Ngõ vào bản rõ (Encrypt) hoặc ngõ ra bản rõ đã xác thực Fail-Closed (Decrypt) |
| `0x050 – 0x05C` | `CTEXT_0 .. CTEXT_3` | R/W | **Có (Bank 0/1)** | Ngõ ra bản mã (Encrypt) hoặc ngõ vào bản mã (Decrypt) |
| `0x060 – 0x06C` | `TAG_0 .. TAG_3` | RO | **Có (Bank 0/1)** | Mã xác thực Tag 128-bit sinh ra sau pha Finalization |
| `0x070 – 0x07C` | `TAG_IN_0 .. TAG_IN_3` | R/W | **Có (Bank 0/1)** | Mã xác thực Tag 128-bit nhận kèm bản mã để đối chiếu khi giải mã |
| `0x080 – 0x08C` | `AD_DATA_0 .. AD_DATA_3` | R/W | **Có (Bank 0/1)** | Dữ liệu liên kết (Associated Data) trực tiếp 128-bit |
| `0x100 / 0x104 / 0x108` | `DMA_SRC / DST / LEN` | R/W | Chung | Địa chỉ nguồn, địa chỉ đích trong DMEM và tổng độ dài byte truyền DMA |
| `0x10C / 0x110` | `DMA_CTRL / BURST_LEN` | R/W | Chung | Kích hoạt `dma_start`, `dma_soft_rst` và cấu hình độ dài burst AXI |
| `0x120 / 0x124` | `AD_ADDR / AD_LEN` | R/W | **Có (Bank 0/1)** | Địa chỉ nguồn và độ dài Associated Data trong bộ nhớ cho chế độ DMA |
| `0x140 / 0x144` | `WDT_CFG / WDT_CTRL` | R/W | Chung | Ngưỡng chu kỳ tối đa và bật/tắt bộ giám sát chống treo Watchdog |
| `0x150 / 0x154 / 0x158` | `ATU_BASE / WINDOW / COH` | R/W | Chung | Cửa sổ dịch/bảo vệ địa chỉ DMA và bật chế độ Snoop/Invalidate với L1 D-Cache |
| `0x160` | `DMA_ERR_ADDR` | RO | Chung | Địa chỉ AXI gây lỗi gần nhất bị bắt giữ bởi `dma_err_latch` |

### 11.2. Danh mục Hồ sơ Báo cáo & Log Gốc Đối chiếu trong Dự án
Toàn bộ số liệu trong tài liệu này có thể kiểm tra chéo trực tiếp tại các đường dẫn sau trong kho mã nguồn:
1. **Nguồn chân lý & Trạng thái các Phase:** `docs/00_PROJECT_SOURCE_OF_TRUTH.md`, `docs/08_CURRENT_PHASE_STATUS.md`, `docs/11_FPGA_200MHZ_CLOSURE.md`.
2. **Đặc tả phần cứng chi tiết (7 tập):** `specs/00_SPEC_SOC_TOP.md` đến `specs/06_SPEC_PERIPHERALS_AND_MEMORY.md`.
3. **Dữ liệu CSV Benchmark Mô phỏng:** `results/ascon_dma_pipeline_tput.csv`, `results/ascon_dma_optimized_sweep.csv`, `results/h3_fair_comparison.csv`, `results/h3_energy_proxy.csv`.
4. **Báo cáo Vivado Post-Route & Kết quả Mạch PYNQ-Z2:** `h3_fpga/reports/fpga_bringup_20261012_20mhz_uartpoll_14jobs/{RUN_SUMMARY.md, timing_impl.rpt, utilization_impl.rpt, power_vectorless_impl.rpt, drc_impl.rpt}`.
5. **Báo cáo Kiểm chứng Xcelium & Sổ cái ASIC PPA:** `h3_asic/PHASE_RUN_LEDGER.md`, `h3_asic/reports/H3_XCELIUM_PRE_CDC_REGRESSION_20261016.md`, `h3_asic/reports/H3_200MHZ_ITER4_RESULT_20261015.md`, `h3_asic/reports/H3_CPU_ICG_STAGEB_RESULT_20261017.md`, `h3_asic/reports/H3_FINAL_ICG_POWER_PERF_FREEZE_20261017.md`.
6. **Báo cáo Gốc Cadence Genus 250 MHz (Gói Bàn giao PD):** `h3_asic_pd/README.md`, `h3_asic_pd/reference/genus/reports/{qor.rpt, area.rpt, gates.rpt, timing.rpt, timing_lint.rpt}`.
