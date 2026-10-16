# EcoSecure Gateway SoC Top-Level — Design Specification

**Phiên bản:** 1.0  |  **Ngày:** 12/10/2026  |  **Tác giả:** EcoSecure Gateway Architecture Team  |  **Trạng thái:** Release  
**Mã nguồn tham chiếu:** `src/soc_top.v`, `src/soc_hs.v`

---

## 1. Lịch sử phiên bản

| Phiên bản | Ngày | Nội dung thay đổi |
|---|---|---|
| 1.0 | 12/10/2026 | Khởi tạo tài liệu đặc tả chuẩn thiết kế mức hệ thống SoC Top-Level dựa trên RTL `soc_top.v`. |

---

## 2. Tổng quan

### 2.1. Mục đích và phạm vi
- **Mục đích:** `soc_top` là vi mạch tích hợp hệ thống (SoC Top-Level) hoàn chỉnh cho EcoSecure Gateway. Module kết hợp cụm xử lý lõi kép RISC-V RV32IM, bộ nhớ đệm L1 riêng biệt (ICache, DCache đồng bộ MESI), bộ tăng tốc phần cứng ASCON-128 AEAD đa ngữ cảnh với DMA selective coherent, cùng hệ thống liên kết bus chuẩn AXI4 (3 Masters x 6 Slaves) và các ngoại vi cơ bản (CLINT, UART, SoC Control).
- **Phạm vi:** Tài liệu này đặc tả các tín hiệu cổng I/O ngoài của SoC, các tham số cấu hình mức hệ thống, kiến trúc phân bổ bản đồ địa chỉ, cơ chế phân phối xung nhịp và reset, cùng ma trận liên kết giữa các hệ thống con bên trong `soc_top`.

### 2.2. Thuật ngữ và định nghĩa

| Thuật ngữ | Định nghĩa |
|---|---|
| **SoC** | System-on-Chip (Hệ thống vi mạch trên một chip) |
| **AXI4** | Advanced eXtensible Interface phiên bản 4 (Giao thức bus hiệu năng cao của ARM AMBA) |
| **MESI** | Modified, Exclusive, Shared, Invalid (Giao thức duy trì tính nhất quán bộ nhớ đệm) |
| **CRF** | Context Register File (Tập thanh ghi ngữ cảnh độc lập phần cứng của ASCON IP) |
| **CLINT** | Core Local Interruptor (Bộ điều khiển ngắt nội bộ lõi RISC-V: timer và software interrupt) |
| **Hart** | Hardware Thread (Lõi/Luồng xử lý phần cứng trong kiến trúc RISC-V) |
| **POR** | Power-On Reset (Reset khi khởi động nguồn) |

### 2.3. Tài liệu tham chiếu
- ARM AMBA® AXI and ACE Protocol Specification (ARM IHI 0022E).
- The RISC-V Instruction Set Manual, Volume II: Privileged Architecture v1.12.
- NIST Special Publication 800-232: ASCON-Based Lightweight Cryptography.

---

## 3. Tính năng

### 3.1. Tính năng hỗ trợ
- Hỗ trợ cụm xử lý 2 lõi RISC-V RV32IM (Core 0 / Hart 0 và Core 1 / Hart 1 có thể bật/tắt qua tham số `ENABLE_CPU1`).
- Hệ thống L1 Cache độc lập cho từng Hart: ICache (1 KB, line 32B), DCache Write-Back Write-Allocate (8 KB, line 16B).
- Cơ chế nhất quán bộ nhớ đệm L1 DCache phần cứng qua Snoop Bus 2-Way và Snoop Arbiter 3-to-1 (MESI protocol).
- Tích hợp bộ tăng tốc mã hóa xác thực ASCON-128 AEAD với 2 bank ngữ cảnh độc lập (CRF) và DMA 64-bit có chuyển đổi bus 64-bit sang 32-bit.
- Ma trận chuyển mạch bus AXI4 non-blocking 3 Masters x 6 Slaves với cơ chế phân xử Round-Robin.
- Bộ điều khiển xung nhịp Prescaler chia tần số hệ thống 100 MHz thành nhịp chuẩn 1 MHz cung cấp cho bộ đếm `mtime` của CLINT.
- Cơ chế reset 2 tầng: Reset ngoại vi vật lý (`por_n`, `ext_rst_n`) đồng bộ 2 tầng flop kết hợp xung Soft Reset phát ra từ phần mềm qua thanh ghi SoC Control.
- Giao diện ngoại vi UART có hỗ trợ ngắt và truyền thông Tx/Rx.

### 3.2. Tính năng không hỗ trợ
- Chưa hỗ trợ bus AXI-Stream độc lập (đã lược bỏ để tối ưu diện tích cho vi xử lý nhúng).
- Không hỗ trợ truy cập bộ nhớ không căn chỉnh (unaligned memory access) trên bus hệ thống.
- Core 1 không hỗ trợ khởi động độc lập nếu `ENABLE_CPU1 = 0`.

---

## 4. Kiến trúc và sơ đồ khối

### 4.1. Sơ đồ khối cấp cao

```mermaid
graph TD
    subgraph External_IO [Giao Diện Cổng Ngoài]
        CLK[clk - Xung nhịp hệ thống 100MHz]
        POR[por_n - Power-on Reset]
        EXT_RST[ext_rst_n - Reset cứng bên ngoài]
        URX[uart_rx]
        UTX[uart_tx]
    end

    subgraph Reset_Gen [Khối Đồng Bộ & Tạo Reset]
        RST_SYNC[Synchronizer Flops & Soft Reset Mux]
    end

    subgraph CPU_Cluster [Cụm Vi Xử Lý Lõi Kép RISC-V]
        CPU0[RISC-V Core 0 / Hart 0]
        CPU1[RISC-V Core 1 / Hart 1]
        IC0[L1 ICache Core 0]
        IC1[L1 ICache Core 1]
        DC0[L1 DCache Core 0]
        DC1[L1 DCache Core 1]
        IC_MUX[axi4_master_mux_2m: ICache Mux]
        DC_MUX[axi4_master_mux_2m: DCache Mux]
        SNP_ARB[dcache_snoop_arb_3to1]
        SNP_BUS[dcache_snoop_bus_2way]
    end

    subgraph Crypto_Engine [Bộ Tăng Tốc ASCON]
        ASCON_IP[ascon_ip_top: Core + Slave + DMA 64b]
        WIDTH_CONV[axi_width_converter_64to32]
    end

    subgraph Interconnect [Ma Trận Chuyển Mạch AXI4]
        XBAR[axi4_crossbar_3m6s]
    end

    subgraph Memory_Slaves [Bộ Nhớ & Ngoại Vi Slaves]
        S0[S0: IMEM - 64 KB]
        S1[S1: DMEM - 64 KB]
        S2[S2: ASCON MMIO - 4 KB]
        S3[S3: SoC Ctrl - 4 KB]
        S4[S4: CLINT - 64 KB]
        S5[S5: UART - 4 KB]
    end

    CLK --> RST_SYNC
    POR --> RST_SYNC
    EXT_RST --> RST_SYNC

    CPU0 <--> IC0
    CPU0 <--> DC0
    CPU1 <--> IC1
    CPU1 <--> DC1

    IC0 & IC1 --> IC_MUX -->|Master M0: ICache| XBAR
    DC0 & DC1 --> DC_MUX -->|Master M1: DCache| XBAR
    DC0 & DC1 <--> SNP_BUS <--> SNP_ARB <--> ASCON_IP

    ASCON_IP -->|64-bit Master| WIDTH_CONV -->|Master M2: DMA 32b| XBAR

    XBAR -->|Slave S0| S0
    XBAR -->|Slave S1| S1
    XBAR -->|Slave S2| S2
    XBAR -->|Slave S3| S3
    XBAR -->|Slave S4| S4
    XBAR -->|Slave S5| S5

    URX --> S5
    S5 --> UTX
```

### 4.2. Các thành phần chính và vai trò
1. **CPU 0 & CPU 1 (`riscv_cpu_core`):** Hai nhân xử lý 32-bit RV32IM dạng pipeline 5 tầng. Core 0 luôn hoạt động; Core 1 được kích hoạt khi `ENABLE_CPU1 = 1`.
2. **Hệ thống L1 Cache (`icache_top`, `dcache_top`):** Giảm thiểu độ trễ nạp lệnh và nạp/ghi dữ liệu. DCache tích hợp bộ điều khiển MESI duy trì tính toàn vẹn bộ nhớ cache giữa 2 CPU và DMA.
3. **Master Mux 2M (`axi4_master_mux_2m`):** Ghép kênh truy cập AXI4 giữa 2 lõi CPU cho luồng ICache thành Master M0, và luồng DCache thành Master M1.
4. **Bộ tăng tốc ASCON (`ascon_ip_top`):** Module tăng tốc phần cứng ASCON-128 AEAD, vừa đóng vai trò Slave S2 để nhận lệnh/cấu hình từ CPU, vừa là Master M2 (qua bộ chuyển đổi 64 sang 32-bit) để DMA tự động đẩy/kéo dữ liệu từ DMEM.
5. **AXI4 Crossbar 3M6S (`axi4_crossbar_3m6s`):** Bộ chuyển mạch trung tâm liên kết 3 Master với 6 Slave, tích hợp bộ giải mã địa chỉ và bộ xử lý phản hồi lỗi DECERR.
6. **Bộ nhớ nội vi IMEM & DMEM:** 64 KB RAM lệnh (S0) và 64 KB RAM dữ liệu (S1) phục vụ thực thi phần mềm nhúng.
7. **Khối ngoại vi CLINT, UART, SoC Control:** Cung cấp ngắt định thời chuẩn RISC-V, ngắt phần mềm, giao tiếp nối tiếp UART, và các bộ đếm hiệu năng chu kỳ/lệnh.

### 4.3. Quan hệ giữa các thành phần
- Luồng nạp lệnh của CPU đi qua ICache $\rightarrow$ Mux ICache $\rightarrow$ M0 $\rightarrow$ Crossbar $\rightarrow$ S0 (IMEM).
- Luồng dữ liệu của CPU đi qua DCache $\rightarrow$ Mux DCache $\rightarrow$ M1 $\rightarrow$ Crossbar $\rightarrow$ S1 (DMEM) hoặc các slave ngoại vi S2–S5.
- Luồng dữ liệu DMA của ASCON xuất 64-bit $\rightarrow$ Bộ chuyển đổi độ rộng 64-to-32 $\rightarrow$ M2 $\rightarrow$ Crossbar $\rightarrow$ S1 (DMEM).
- Luồng Snoop tín hiệu đồng bộ giữa ASCON DMA và L1 DCache truyền qua đường kênh bên (Sideband channel) thông qua `dcache_snoop_arb_3to1` và `dcache_snoop_bus_2way`.

---

## 5. Giao diện (Interface)

### 5.1. Danh sách tín hiệu chuẩn ngoài chíp

| Tín hiệu | Hướng | Nguồn | Độ rộng | Active | Mô tả |
|---|---|---|---|---|---|
| `clk` | In | Nguồn dao động ngoài | 1 | Cạnh lên | Xung nhịp đồng bộ chính toàn bộ SoC (danh định 100 MHz) |
| `por_n` | In | Khối nguồn hệ thống | 1 | Thấp (0) | Tín hiệu Power-On Reset khi cấp nguồn ban đầu |
| `ext_rst_n` | In | Nút bấm / Debugger ngoài | 1 | Thấp (0) | Tín hiệu Reset cứng bất đồng bộ từ bên ngoài hệ thống |
| `uart_rx` | In | Host / Cổng UART ngoài | 1 | – | Tín hiệu nhận dữ liệu nối tiếp của bộ điều khiển UART |
| `uart_tx` | Out | UART Controller | 1 | – | Tín hiệu truyền dữ liệu nối tiếp của bộ điều khiển UART |

### 5.2. Tham số (Parameters) cấu hình

| Tên tham số | Giá trị mặc định | Định dạng | Mô tả chức năng |
|---|---|---|---|
| `ENABLE_CPU1` | `1` | Integer | Bật (`1`) hoặc tắt (`0`) nhân CPU 1 |
| `DATA_WIDTH` | `32` | Integer | Độ rộng bus dữ liệu AXI nội bộ (bit) |
| `ADDR_WIDTH` | `32` | Integer | Độ rộng bus địa chỉ AXI (bit) |
| `ID_WIDTH` | `4` | Integer | Độ rộng trường AXI Transaction ID |
| `IMEM_SIZE` | `65536` | Integer | Dung lượng bộ nhớ RAM lệnh IMEM (Byte, 64 KB) |
| `DMEM_SIZE` | `65536` | Integer | Dung lượng bộ nhớ RAM dữ liệu DMEM (Byte, 64 KB) |
| `IMEM_INIT_FILE` | `"memory/program.hex"` | String | Đường dẫn nạp dữ liệu chương trình khởi tạo cho IMEM |
| `SIM_MODE` | `1` | Integer | Cờ chế độ mô phỏng |
| `S0_BASE` / `S0_MASK` | `32'h0000_0000` / `32'hFFFF_0000` | Hex | Địa chỉ cơ sở và mặt nạ giải mã cho Slave S0 (IMEM) |
| `S1_BASE` / `S1_MASK` | `32'h1000_0000` / `32'hFFFF_0000` | Hex | Địa chỉ cơ sở và mặt nạ giải mã cho Slave S1 (DMEM) |
| `S2_BASE` / `S2_MASK` | `32'h2000_0000` / `32'hFFFF_F000` | Hex | Địa chỉ cơ sở và mặt nạ giải mã cho Slave S2 (ASCON IP) |
| `S3_BASE` / `S3_MASK` | `32'h3000_0000` / `32'hFFFF_F000` | Hex | Địa chỉ cơ sở và mặt nạ giải mã cho Slave S3 (SoC Control) |
| `S4_BASE` / `S4_MASK` | `32'h4000_0000` / `32'hFFFF_0000` | Hex | Địa chỉ cơ sở và mặt nạ giải mã cho Slave S4 (CLINT) |
| `S5_BASE` / `S5_MASK` | `32'h5000_0000` / `32'hFFFF_F000` | Hex | Địa chỉ cơ sở và mặt nạ giải mã cho Slave S5 (UART) |

### 5.3. Quy ước tín hiệu
- **Clock:** Toàn bộ thanh ghi logic chuyển trạng thái tại cạnh lên (`posedge clk`).
- **Reset:** Các tín hiệu đầu vào `ext_rst_n` và `por_n` tích cực mức thấp (`0`). Bên trong sinh ra `fabric_rst_n` (tích cực mức thấp) điều khiển fabric và ngoại vi, và `cpu_rst` (tích cực mức cao) cấp cho CPU cores.

---

## 6. Mô tả chức năng chi tiết

### 6.1. Khối tạo xung Reset đồng bộ
- **Chức năng:** Chuyển đổi tín hiệu reset bất đồng bộ ngoài thành xung reset đồng bộ với xung nhịp hệ thống, đồng thời tích hợp lệnh Reset mềm (Soft Reset) từ CPU.
- **Hành vi logic:**
  - Tín hiệu `rst_sync` là thanh ghi dịch 2-bit đồng bộ hóa tín hiệu `por_n` theo cạnh lên của `clk`.
  - Tín hiệu Reset hệ thống: `fabric_rst_n = rst_sync[1] & ~soft_rst_reg`.
  - Tín hiệu Reset cho CPU 0: `cpu_rst = ~fabric_rst_n`.
  - Tín hiệu Reset cho CPU 1: `cpu1_rst = cpu_rst | ~ENABLE_CPU1`.

### 6.2. Bộ chia tần CLINT Prescaler
- **Chức năng:** Tạo xung nhịp tick 1 MHz cấp cho bộ đếm thời gian thực `mtime` của CLINT từ nguồn xung hệ thống 100 MHz.
- **Hành vi logic:**
  - Bộ đếm 7-bit `prescaler_cnt` tăng mỗi chu kỳ xung nhịp `clk`.
  - Khi `prescaler_cnt == 7'd99`, bộ đếm được đặt về `0` và kích hoạt xung `mtime_tick = 1` trong đúng 1 chu kỳ clock.

### 6.3. Khối định tuyến ngắt (Interrupt Matrix)
- `external_irq`: Kết nối trực tiếp từ đường ngắt hoàn tất/lỗi `ascon_irq` của bộ tăng tốc ASCON tới cổng ngắt ngoài của cả hai CPU cores.
- `timer_irq`: Kết nối từ cổng phát ngắt Timer của CLINT tới cổng ngắt định thời của cả hai CPU cores.
- `sw_irq`: Kết nối từ cổng phát ngắt phần mềm của CLINT tới cổng ngắt phần mềm của cả hai CPU cores.

---

## 7. Máy trạng thái (FSM)
Module `soc_top` là tầng tích hợp kết nối cấu trúc (structural top-level), không chứa FSM điều khiển tuần tự độc lập. Các FSM điều khiển được đặt bên trong các module con chuyên trách (`riscv_cpu_core`, `axi4_crossbar_3m6s`, `ascon_ip_top`, `dcache_controller`, `clint`, `uart_top`).

---

## 8. Bản đồ địa chỉ hệ thống (Memory Map)

| Cổng Slave | Khối đích | Địa chỉ bắt đầu (Base) | Địa chỉ kết thúc | Kích thước | Mask giải mã | Chức năng chính |
|:---:|:---|:---:|:---:|:---:|:---:|:---|
| **S0** | **IMEM** | `0x0000_0000` | `0x0000_FFFF` | 64 KB | `0xFFFF_0000` | Vùng nhớ chứa mã thực thi chương trình của CPU |
| **S1** | **DMEM** | `0x1000_0000` | `0x1000_FFFF` | 64 KB | `0xFFFF_0000` | Vùng nhớ dữ liệu, Stack, Heap, và Buffer cho DMA |
| **S2** | **ASCON MMIO** | `0x2000_0000` | `0x2000_0FFF` | 4 KB | `0xFFFF_F000` | Thanh ghi cấu hình CRF, Khóa, Nonce, và Điều khiển DMA |
| **S3** | **SoC Control** | `0x3000_0000` | `0x3000_0FFF` | 4 KB | `0xFFFF_F000` | Bộ đếm hiệu năng, bộ đếm chu kỳ, và kích hoạt Soft Reset |
| **S4** | **CLINT** | `0x4000_0000` | `0x4000_FFFF` | 64 KB | `0xFFFF_0000` | Bộ điều khiển ngắt Timer (`mtime`, `mtimecmp`) và SW IRQ |
| **S5** | **UART** | `0x5000_0000` | `0x5000_0FFF` | 4 KB | `0xFFFF_F000` | Cổng giao tiếp truyền nhận dữ liệu nối tiếp |

---

## 9. Hoạt động hệ thống (Operation & Timing)

### 9.1. Quá trình khởi động và giải trừ Reset (Power-On Sequence)

| Chu kỳ | `por_n` | `ext_rst_n` | `rst_sync` | `soft_rst_reg` | `fabric_rst_n` | `cpu_rst` | Trạng thái hệ thống |
|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---|
| 0 | 0 | 0 | `2'b00` | 0 | 0 | 1 | Nguồn cấp chưa ổn định, toàn bộ SoC bị giữ trong trạng thái Reset |
| 1 | 1 | 1 | `2'b01` | 0 | 0 | 1 | Tín hiệu POR và ngoài nhả mức cao, nhịp đồng bộ thứ 1 |
| 2 | 1 | 1 | `2'b11` | 0 | 1 | 0 | Nhịp đồng bộ thứ 2 hoàn thành, `fabric_rst_n` lên cao, giải phóng CPU 0 |
| 3 | 1 | 1 | `2'b11` | 0 | 1 | 0 | CPU 0 bắt đầu nạp lệnh đầu tiên tại địa chỉ `0x0000_0000` qua ICache |

### 9.2. Kịch bản kích hoạt Soft Reset từ phần mềm
1. Phần mềm phát lệnh ghi AXI4 vào địa chỉ `0x3000_0004` (thanh ghi `SYS_CTRL` của Slave S3).
2. Module `soc_ctrl_slave` phát xung `soft_rst_pulse = 1` trong đúng 1 chu kỳ clock.
3. Thanh ghi `soft_rst_reg` tại `soc_top` chốt giá trị xung này $\rightarrow$ kéo `fabric_rst_n = 0` và `cpu_rst = 1`.
4. Toàn bộ logic nội vi và thanh ghi trạng thái CPU được trả về trạng thái khởi tạo mà không làm mất nguồn cung cấp.

---

## 10. Xử lý lỗi và trường hợp biên

| Tình huống lỗi | Hành vi của hệ thống | Tín hiệu / Cơ chế cảnh báo |
|---|---|---|
| Truy cập địa chỉ không thuộc bất kỳ Slave nào (ví dụ: `0x6000_0000`) | Bộ giải mã địa chỉ kích hoạt `decerr_slave` | Trả về phản hồi AXI `RRESP = 2'b11` hoặc `BRESP = 2'b11` (DECERR) cho Master |
| Tranh chấp bus đồng thời từ 3 Master vào cùng Slave S1 (DMEM) | Khối trọng tài `axi4_master_mux_3m` phân xử theo thuật toán Round-Robin | Không xảy ra nghẽn (starvation); cấp quyền luân phiên cho M0, M1, M2 |
| Truy cập bộ nhớ khi `por_n` chưa nhả | Toàn bộ giao dịch AXI bị vô hiệu hóa | Các thanh ghi AXI giữ giá trị mặc định |
| Core 1 bị vô hiệu hóa (`ENABLE_CPU1 = 0`) nhưng có lệnh đánh thức | Tín hiệu `cpu1_rst` luôn bị ghim ở mức `1` | Core 1 bị cô lập hoàn toàn khỏi bus, không tiêu thụ động năng logic |

---

## 11. Ràng buộc và quy tắc sử dụng (Constraints)
1. Xung nhịp hệ thống `clk` phải ổn định trước khi tín hiệu `ext_rst_n` được kéo lên mức cao (`1`).
2. Tín hiệu `por_n` phải được giữ ở mức thấp (`0`) tối thiểu 2 chu kỳ xung nhịp để mạch đồng bộ hóa `rst_sync` hoạt động chính xác.
3. Phần mềm thực thi phải đảm bảo vùng nhớ ngăn xếp (Stack) của CPU nằm trong phạm vi địa chỉ của DMEM (`0x1000_0000` đến `0x1000_FFFF`).
4. Khi giao tiếp với bộ tăng tốc ASCON, CPU phải cấu hình đầy đủ Khóa và Nonce trước khi phát xung lệnh khởi động mã hóa.

---

## 12. Phụ lục

### 12.1. Cheat Sheet tra cứu nhanh
- **Xung nhịp chuẩn:** 100 MHz.
- **Tần số tick CLINT:** 1 MHz (chu kỳ 100 xung nhịp hệ thống).
- **Cấu hình Master AXI4:** M0 (ICache CPU0/1), M1 (DCache CPU0/1), M2 (ASCON DMA 64-to-32).
- **Không gian địa chỉ ngoại vi:** Kích thước phân vùng 4 KB hoặc 64 KB căn chỉnh theo mặt nạ `0xFFFF_F000` hoặc `0xFFFF_0000`.

### 12.2. Từ điển viết tắt
- **DECERR:** Decode Error (Mã phản hồi lỗi giải mã địa chỉ của bus AXI).
- **MMIO:** Memory-Mapped Input/Output (Vào/ra ánh xạ qua bộ nhớ).
- **WFI:** Wait For Interrupt (Lệnh dừng chờ ngắt tiết kiệm năng lượng của RISC-V).

### 12.3. Vấn đề cần làm rõ trong mã nguồn
| Vị trí | Mô tả vấn đề | Đề xuất xử lý | Trạng thái |
|---|---|---|---|
| `soc_top.v:512` | Các đường ngắt `uart_irq`, `gpio_irq`, `spi_irq`, `wdt_irq` đang được gán cứng cố định bằng `1'b0` khi nối vào `soc_ctrl_slave` | Khi tích hợp module ngắt ngoại vi đầy đủ (PLIC/UART IRQ), cần kéo chân ngắt thực từ `u_uart.irq_out` vào cổng `uart_irq` | Chưa xác nhận |
