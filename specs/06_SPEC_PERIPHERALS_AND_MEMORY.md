# SoC System Peripherals & Memory Subsystem — Design Specification

**Phiên bản:** 1.0  |  **Ngày:** 12/10/2026  |  **Tác giả:** EcoSecure Gateway SoC Team  |  **Trạng thái:** Release  
**Mã nguồn tham chiếu:** `src/peripherals/clint.v`, `src/peripherals/soc_ctrl_slave.v`, `src/peripherals/uart/uart_top.v`, `src/memory/inst_mem_axi_slave.v`, `src/memory/data_mem_axi_slave.v`

---

## 1. Lịch sử phiên bản

| Phiên bản | Ngày | Nội dung thay đổi |
|---|---|---|
| 1.0 | 12/10/2026 | Khởi tạo tài liệu đặc tả chuẩn thiết kế các khối ngoại vi hệ thống (CLINT, SoC Control, UART) và phân hệ bộ nhớ RAM (IMEM, DMEM). |

---

## 2. Tổng quan

### 2.1. Mục đích và phạm vi
- **Mục đích:** Tài liệu này đặc tả chi tiết toàn bộ các khối ngoại vi cơ bản và các phân hệ bộ nhớ nội vi được tích hợp trong SoC EcoSecure Gateway. Bao gồm:
  1. **CLINT (Core Local Interruptor):** Cung cấp bộ đếm thời gian thực 64-bit (`mtime`), thanh ghi so sánh ngắt timer (`mtimecmp`), và ngắt phần mềm (`msip`) chuẩn kiến trúc RISC-V.
  2. **SoC Control Slave (`soc_ctrl_slave`):** Cung cấp nhận diện chip (`SYS_ID`), bộ đếm hiệu năng phần cứng (chu kỳ, lệnh, độ trễ kẹt pipeline, số lần trúng/trượt cache), mạch mặt nạ ngắt mở rộng, và cơ chế phát xung Reset mềm (Soft Reset).
  3. **UART Controller (`uart_top`):** Điều khiển truyền nhận dữ liệu nối tiếp không đồng bộ với máy tính chủ hoặc thiết bị ngoại vi qua 2 chân `uart_tx` và `uart_rx`.
  4. **Phân hệ Bộ Nhớ IMEM & DMEM:** Bộ nhớ RAM lệnh 64 KB và RAM dữ liệu 64 KB tích hợp trực tiếp trên bus AXI4 của SoC.
- **Phạm vi:** Mô tả bản đồ thanh ghi MMIO, các trường bit điều khiển, giao diện tín hiệu AXI4, và kịch bản vận hành chi tiết của từng khối.

### 2.2. Thuật ngữ và định nghĩa

| Thuật ngữ | Định nghĩa |
|---|---|
| **CLINT** | Core Local Interruptor (Bộ điều khiển ngắt nội bộ lõi chuẩn RISC-V) |
| **Baud Rate** | Tốc độ truyền bit trên đường truyền nối tiếp UART (ví dụ 115200 bps) |
| **IMEM / DMEM** | Instruction Memory (RAM Lệnh) / Data Memory (RAM Dữ liệu) |
| **W1C** | Write-1-to-Clear (Ghi bit 1 để xóa cờ trạng thái về 0) |
| **Atomic Commit** | Thao tác ghi đồng thời/nguyên tử đảm bảo không bị sai lệch số liệu 64-bit |

### 2.3. Tài liệu tham chiếu
- The RISC-V Instruction Set Manual, Volume II: Privileged Architecture v1.12 (§3.1.9 SiFive CLINT Specification).
- ARM AMBA® AXI and ACE Protocol Specification.
- Quy chuẩn viết đặc tả thiết kế phần cứng: [README_standard_write_spec.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/docs/README_standard_write_spec.md).

---

## 3. Tính năng

### 3.1. Tính năng hỗ trợ
- **CLINT:**
  - Bộ đếm thời gian thực `mtime` 64-bit tăng đều theo xung nhịp chuẩn 1 MHz từ bộ chia tần Prescaler.
  - Thanh ghi so sánh `mtimecmp` 64-bit hỗ trợ cơ chế ghi bóng (Shadow Write) nguyên tử để tránh ngắt giả.
  - Cơ chế chụp nhanh (Snapshot) khi đọc `mtime_lo` đảm bảo tính nhất quán của giá trị 64-bit khi đọc qua bus 32-bit.
  - Ngắt phần mềm `msip` kích hoạt độc lập cho nhân xử lý.
- **SoC Control:**
  - Nhận dạng phần cứng: `SYS_ID = 32'hA5C0_0001`.
  - Bộ đếm chu kỳ hệ thống 64-bit (`CYCLE_CNT` + `CYCLE_HI`).
  - Bộ đếm số lệnh hoàn tất 64-bit (`INSTR_LO` + `INSTR_HI`).
  - Bộ đếm số chu kỳ stall pipeline 32-bit (`STALL_CNT`).
  - Bộ đếm thống kê tổng hợp cache: Hits/Misses ICache và Hits/Misses/Writes DCache.
  - Thanh ghi trạng thái ngắt 6 nguồn hỗ trợ W1C: ASCON, UART, GPIO, SPI, Timer, WDT.
- **UART Controller:**
  - Hỗ trợ đầy đủ bộ đệm FIFO truyền (Tx) và nhận (Rx).
  - Tự động tạo tốc độ baud khả trình cấu hình qua thanh ghi ước số (Divisor).
- **IMEM & DMEM:**
  - Hỗ trợ nạp trước mã nhị phân hex từ file khởi tạo (`IMEM_INIT_FILE`).
  - Hỗ trợ đầy đủ các giao dịch burst AXI4 và mặt nạ ghi byte `wstrb[3:0]`.

---

## 4. Kiến trúc và Bản đồ địa chỉ (Memory Map)

Các khối ngoại vi được phân bổ trong không gian địa chỉ 32-bit của SoC:

```
0x0000_0000 ┌─────────────────────────────────────────┐
            │  Slave S0: IMEM (RAM Lệnh) — 64 KB       │
0x0000_FFFF └─────────────────────────────────────────┘
            │  ... Trống ...                          │
0x1000_0000 ┌─────────────────────────────────────────┐
            │  Slave S1: DMEM (RAM Dữ liệu) — 64 KB    │
0x1000_FFFF └─────────────────────────────────────────┘
            │  ... Trống ...                          │
0x3000_0000 ┌─────────────────────────────────────────┐
            │  Slave S3: SoC Control & Stats — 4 KB   │
0x3000_0FFF └─────────────────────────────────────────┘
0x4000_0000 ┌─────────────────────────────────────────┐
            │  Slave S4: CLINT (Timer / SW IRQ) — 64 KB│
0x4000_FFFF └─────────────────────────────────────────┘
0x5000_0000 ┌─────────────────────────────────────────┐
            │  Slave S5: UART Controller — 4 KB       │
0x5000_0FFF └─────────────────────────────────────────┘
```

---

## 5. Đặc tả chi tiết từng khối ngoại vi

### 5.1. Khối CLINT (Core Local Interruptor - Slave S4 @ `0x4000_0000`)

#### Bảng thanh ghi chi tiết

| Offset | Tên thanh ghi | Quyền | Reset Value | Mô tả chức năng |
|:---:|:---|:---:|:---:|:---|
| `0x0000` | `msip` | RW | `0x0000_0000` | **[0]:** Machine Software Interrupt Pending. Khi ghi `1`, kích hoạt `sw_irq = 1`. |
| `0x4000` | `mtimecmp_lo` | RW | `0xFFFF_FFFF` | 32-bit thấp của ngưỡng so sánh thời gian. Ghi vào thanh ghi bóng (Shadow register). |
| `0x4004` | `mtimecmp_hi` | RW | `0xFFFF_FFFF` | 32-bit cao của ngưỡng so sánh thời gian. Ghi vào thanh ghi này sẽ commit đồng thời cả 64-bit của `mtimecmp`. |
| `0xBFF8` | `mtime_lo` | RO | `0x0000_0000` | 32-bit thấp của bộ đếm thời gian. Khi đọc thanh ghi này, 32-bit cao được tự động chụp nhanh (latch snapshot). |
| `0xBFFC` | `mtime_hi` | RO | `0x0000_0000` | 32-bit cao của bộ đếm thời gian lấy từ giá trị chụp nhanh. |

#### Hoạt động và nguyên tắc an toàn
- **Tạo ngắt Timer:** Khi giá trị đếm `mtime >= mtimecmp`, tín hiệu `timer_irq` được kéo lên mức cao (`1`). Tín hiệu này duy trì cho đến khi phần mềm cập nhật giá trị `mtimecmp` mới lớn hơn `mtime`.
- **Nguyên tắc ghi 64-bit nguyên tử:** Để tránh ngắt giả do thay đổi giá trị trung gian, phần mềm bắt buộc phải ghi `mtimecmp_lo` trước, sau đó ghi `mtimecmp_hi`. Mạch chỉ chốt giá trị 64-bit mới khi có lệnh ghi vào `mtimecmp_hi`.

---

### 5.2. Khối SoC Control & Performance Counters (Slave S3 @ `0x3000_0000`)

#### Bảng thanh ghi chi tiết

| Offset | Tên thanh ghi | Quyền | Reset Value | Mô tả chức năng |
|:---:|:---|:---:|:---:|:---|
| `0x000` | `SYS_ID` | RO | `0xA5C0_0001` | Mã định danh phần cứng hệ thống SoC EcoSecure Gateway. |
| `0x004` | `SYS_CTRL` | WO | `0x0000_0000` | **[0]:** Ghi `1` để phát xung Soft Reset toàn hệ thống (`soft_rst_pulse`). |
| `0x008` | `IRQ_STATUS` | W1C | `0x0000_0000` | Cờ trạng thái ngắt 6 nguồn: **[0]:** ASCON, **[1]:** UART, **[2]:** GPIO, **[3]:** SPI, **[4]:** Timer, **[5]:** WDT. (Ghi 1 để xóa). |
| `0x00C` | `IRQ_MASK` | RW | `0x0000_0000` | Mặt nạ cho phép phát ngắt tương ứng 6 nguồn trên. |
| `0x010` | `ICACHE_HITS` | RO | `0x0000_0000` | Tổng số lần trúng L1 ICache của cả 2 CPU core. |
| `0x014` | `ICACHE_MISS` | RO | `0x0000_0000` | Tổng số lần trượt L1 ICache của cả 2 CPU core. |
| `0x018` | `DCACHE_HITS` | RO | `0x0000_0000` | Tổng số lần trúng L1 DCache của cả 2 CPU core. |
| `0x01C` | `DCACHE_MISS` | RO | `0x0000_0000` | Tổng số lần trượt L1 DCache của cả 2 CPU core. |
| `0x020` | `DCACHE_WR` | RO | `0x0000_0000` | Tổng số lần thực hiện lệnh ghi vào L1 DCache. |
| `0x024` | `CYCLE_CNT` | RO | `0x0000_0000` | 32-bit thấp của bộ đếm chu kỳ xung nhịp chạy tự do. |
| `0x028` | `HART_ID` | RO | `0x0000_0000` | Trả về hằng số 0. |
| `0x02C` | `PERF_CTRL` | RW | `0x0000_0000` | **[0]:** Bật bộ đếm hiệu năng (`perf_en`). **[1]:** Tự động reset bộ đếm khi đọc `INSTR_HI`. |
| `0x030` | `CYCLE_HI` | RO | `0x0000_0000` | 32-bit cao của bộ đếm chu kỳ xung nhịp. |
| `0x034` | `INSTR_LO` | RO | `0x0000_0000` | 32-bit thấp của bộ đếm lệnh hoàn tất (Retired Instructions). |
| `0x038` | `INSTR_HI` | RO | `0x0000_0000` | 32-bit cao của bộ đếm lệnh hoàn tất. |
| `0x03C` | `STALL_CNT` | RO | `0x0000_0000` | Số chu kỳ đường ống pipeline bị kẹt (Stall cycles). |

---

### 5.3. Khối UART Controller (Slave S5 @ `0x5000_0000`)

- **Cổng kết nối:** `uart_tx` (Truyền), `uart_rx` (Nhận).
- **Thanh ghi chính:**
  - `0x000`: `UART_DATA` (RW: Ghi dữ liệu vào TX FIFO / Đọc dữ liệu từ RX FIFO).
  - `0x004`: `UART_STATUS` (RO: Bit `[0]` TX FIFO Full, Bit `[1]` TX FIFO Empty, Bit `[2]` RX FIFO Valid, Bit `[3]` RX FIFO Full).
  - `0x008`: `UART_BAUD_DIV` (RW: Ước số chia tần baud rate: $\text{Divisor} = \frac{f_{clk}}{16 \times \text{Baud}}$).
  - `0x00C`: `UART_CTRL` (RW: Bật/tắt truyền nhận và ngắt).

---

### 5.4. Phân hệ Bộ Nhớ IMEM & DMEM (Slaves S0 & S1)

- **IMEM (`inst_mem_axi_slave.v`):**
  - Địa chỉ cơ sở: `0x0000_0000`, dung lượng 64 KB (16384 từ x 32-bit).
  - Chức năng: Lưu trữ mã lệnh thực thi nhị phân. Khi khởi động, nạp dữ liệu từ file hex thông qua cấu hình `IMEM_INIT_FILE`. Hỗ trợ cổng ghi nạp boot (`boot_we`, `boot_addr`, `boot_wdata`).
- **DMEM (`data_mem_axi_slave.v`):**
  - Địa chỉ cơ sở: `0x1000_0000`, dung lượng 64 KB (16384 từ x 32-bit).
  - Chức năng: Lưu trữ vùng dữ liệu, biến toàn cục, Stack, Heap, và các buffer truyền thông của DMA.
  - Hỗ trợ thao tác ghi theo từng byte riêng lẻ nhờ tín hiệu `wstrb[3:0]`.

---

## 6. Giao diện Tín hiệu chuẩn AXI4

Mọi module ngoại vi và bộ nhớ trong phân hệ đều tuân thủ chuẩn giao tiếp AXI4-Full Slave:
- **Write Channels:** `S_AXI_AWID`, `S_AXI_AWADDR`, `S_AXI_AWLEN`, `S_AXI_AWSIZE`, `S_AXI_AWBURST`, `S_AXI_AWVALID`, `S_AXI_AWREADY`, `S_AXI_WDATA`, `S_AXI_WSTRB`, `S_AXI_WLAST`, `S_AXI_WVALID`, `S_AXI_WREADY`, `S_AXI_BID`, `S_AXI_BRESP`, `S_AXI_BVALID`, `S_AXI_BREADY`.
- **Read Channels:** `S_AXI_ARID`, `S_AXI_ARADDR`, `S_AXI_ARLEN`, `S_AXI_ARSIZE`, `S_AXI_ARBURST`, `S_AXI_ARVALID`, `S_AXI_ARREADY`, `S_AXI_RID`, `S_AXI_RDATA`, `S_AXI_RRESP`, `S_AXI_RLAST`, `S_AXI_RVALID`, `S_AXI_RREADY`.

---

## 7. Xử lý lỗi và trường hợp biên

| Tình huống lỗi | Hành vi của thiết kế | Kết quả |
|---|---|---|
| Ghi địa chỉ thanh ghi không tồn tại trong ngoại vi | Module bỏ qua thao tác ghi và trả về phản hồi `OKAY = 2'b00` | Không làm treo bus AXI |
| Đọc thanh ghi ngoài dải offset của ngoại vi | Module trả về giá trị mặc định `32'h0000_0000` | Đảm bảo tính toàn vẹn bus |
| Ghi dữ liệu vào RX FIFO hoặc đọc từ TX FIFO | Bị bỏ qua hoặc trả về giá trị rỗng | Ngăn ngừa xung đột logic |

---

## 8. Ràng buộc và quy tắc sử dụng (Constraints)
1. **Trình tự cập nhật Timer:** Luôn ghi `mtimecmp_lo` trước `mtimecmp_hi` để đảm bảo giá trị 64-bit được cập nhật nguyên tử.
2. **Kích hoạt Soft Reset:** Thao tác ghi vào `SYS_CTRL` sẽ reset toàn bộ chip; phần mềm phải lưu trạng thái cần thiết trước khi phát lệnh.
3. **Căn chỉnh địa chỉ:** Các truy cập thanh ghi ngoại vi phải căn chỉnh theo từ 32-bit (địa chỉ chia hết cho 4).

---

## 9. Phụ lục

### 9.1. Cheat Sheet tra cứu nhanh
- **Base CLINT:** `0x4000_0000`.
- **Base SoC Control:** `0x3000_0000`.
- **Base UART:** `0x5000_0000`.
- **Tần số tick Timer:** 1 MHz (mỗi tick ứng với 1 microsecond).

### 9.2. Từ điển viết tắt
- **MSIP:** Machine Software Interrupt Pending.
- **MTIME:** Machine Timer.
- **MTIMECMP:** Machine Timer Compare.

### 9.3. Vấn đề cần làm rõ trong mã nguồn
| Vị trí | Mô tả vấn đề | Đề xuất xử lý | Trạng thái |
|---|---|---|---|
| `clint.v:19` | Cơ chế ghi shadow `mtimecmp` phụ thuộc vào việc ghi lần lượt `lo` rồi `hi` | Đã tài liệu hóa rõ ràng trong hướng dẫn lập trình driver | Đã xác nhận |
