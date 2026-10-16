# L1 Cache Subsystem & MESI Snoop Coherence — Design Specification

**Phiên bản:** 2.0  |  **Ngày:** 12/10/2026  |  **Tác giả:** EcoSecure Memory & Cache Architecture Team  |  **Trạng thái:** Release  
**Mã nguồn tham chiếu:** `src/cache_interface/icache/icache_top.v`, `src/cache_interface/dcache/dcache_top.v`, `src/cache_interface/dcache/dcache_controller.v`, `src/cache_interface/dcache/dcache_snoop_bus_2way.v`, `src/cache_interface/dcache/dcache_snoop_arb_3to1.v`

---

## 1. Lịch sử phiên bản

| Phiên bản | Ngày | Nội dung thay đổi |
|---|---|---|
| 1.0 | 25/05/2026 | Thiết kế L1 ICache (1 KB) và L1 DCache Write-Through đơn lõi. |
| 1.5 | 18/07/2026 | Nâng cấp L1 DCache lên 8 KB với chính sách Write-Back và Write-Allocate. |
| 2.0 | 12/10/2026 | Tích hợp giao thức nhất quán MESI đầy đủ, kênh Snoop 2 chiều giữa 2 Core, chuyển giao Cache-to-Cache (C2C), và kênh kết nối Selective Coherent DMA. |

---

## 2. Tổng quan

### 2.1. Mục đích và phạm vi
- **Mục đích:** Phân hệ bộ nhớ đệm L1 cung cấp tốc độ truy xuất lệnh và dữ liệu tối ưu cho cụm vi xử lý lõi kép RISC-V trong SoC EcoSecure Gateway. Mỗi Hart (Core 0 và Core 1) được trang bị riêng một bộ L1 ICache (1 KB) và L1 DCache (8 KB). Đặc biệt, hệ thống L1 DCache được tích hợp cơ chế nhất quán phần cứng theo giao thức **MESI** kết hợp bộ phân xử Snoop Arbiter 3-to-1 và Snoop Bus 2-Way, đảm bảo tính toàn vẹn dữ liệu đa lõi và hỗ trợ chuyển dữ liệu trực tiếp giữa 2 bộ đệm (Cache-to-Cache Transfer) cũng như bảo vệ tính nhất quán khi ASCON DMA truy xuất bộ nhớ.
- **Phạm vi:** Tài liệu này mô tả chi tiết kiến trúc mảng Tag/Data, máy trạng thái điều khiển cache, biểu đồ chuyển trạng thái MESI, giao thức Snoop đường bên, và cơ chế thực thi lệnh rào bộ nhớ `FENCE`.

### 2.2. Thuật ngữ và định nghĩa

| Thuật ngữ | Định nghĩa |
|---|---|
| **L1 ICache** | Level-1 Instruction Cache (Bộ nhớ đệm lệnh cấp 1) |
| **L1 DCache** | Level-1 Data Cache (Bộ nhớ đệm dữ liệu cấp 1) |
| **MESI** | Giao thức 4 trạng thái: Modified (Đã sửa), Exclusive (Độc quyền), Shared (Chia sẻ), Invalid (Không hợp lệ) |
| **C2C Transfer** | Cache-to-Cache Transfer (Chuyển giao dữ liệu trực tiếp giữa 2 bộ đệm không qua RAM) |
| **Write-Back** | Chính sách chỉ ghi vào cache khi ghi dữ liệu; chỉ xả ra RAM khi dòng bị thay thế |
| **Write-Allocate**| Khi ghi bị miss, nạp dòng nhớ từ RAM vào cache trước rồi mới thực hiện ghi |

### 2.3. Tài liệu tham chiếu
- Hennessy & Patterson: *Computer Architecture: A Quantitative Approach* (Coherence Protocols).
- The RISC-V Instruction Set Manual, Volume I: Unprivileged ISA (Memory Ordering & FENCE).
- Quy chuẩn viết đặc tả phần cứng: [README_standard_write_spec.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/docs/README_standard_write_spec.md).

---

## 3. Tính năng

### 3.1. Tính năng hỗ trợ
- **L1 ICache:**
  - Dung lượng 1024 Bytes (1 KB), kích thước dòng nhớ (Line size) 32 Bytes (8 từ x 4 Bytes).
  - Chế độ chỉ đọc (Read-only); toàn bộ kênh ghi AXI4 được triệt tiêu an toàn.
  - Hỗ trợ giao dịch nạp dòng AXI4 burst 8-beat tốc độ cao.
  - Hỗ trợ tín hiệu xóa bộ nhớ đệm lệnh (`flush`).
  - Tích hợp bộ đếm thống kê số lần trúng (`stat_hits`) và trượt (`stat_misses`).
- **L1 DCache & Phân hệ Coherence:**
  - Dung lượng 8192 Bytes (8 KB), kích thước dòng nhớ 16 Bytes (128 bits = 4 từ x 4 Bytes).
  - Chính sách ghi: **Write-Back + Write-Allocate**.
  - Triển khai đầy đủ giao thức nhất quán **MESI** 4 trạng thái trên từng dòng nhớ.
  - Cơ chế **Cache-to-Cache (C2C) Direct Forwarding**: Khi một Core đọc bị trượt mà Core còn lại đang giữ dòng ở trạng thái `Modified`, dữ liệu được gửi thẳng sang Core yêu cầu mà không phải chờ ghi và đọc lại từ RAM.
  - Tích hợp bộ phân xử **Snoop Arbiter 3-to-1** kết nối 3 nguồn phát yêu cầu snoop: Yêu cầu trượt từ Core 0, Yêu cầu trượt từ Core 1, và Yêu cầu snoop từ ASCON DMA.
  - Hỗ trợ lệnh rào bộ nhớ RISC-V `FENCE` qua cổng điều khiển `fence_type`:
    - `fence_type[0]`: Flush các dòng bẩn (dirty) ra RAM.
    - `fence_type[1]`: Vô hiệu hóa (Invalidate) các dòng đọc.
  - Tích hợp bộ đếm hiệu năng mở rộng: `stat_hits`, `stat_misses`, `stat_writes`, `stat_peer_snoop_reqs`, `stat_peer_snoop_hits`, `stat_c2c_forwards`, `stat_c2c_fill_cycles`, `stat_mem_refills`.

### 3.2. Tính năng không hỗ trợ
- Chưa hỗ trợ thay thế ngẫu nhiên hoặc Pseudo-LRU cho cấu trúc đa đường (phiên bản hiện tại sử dụng cấu trúc Direct-Mapped mở rộng theo tập).

---

## 4. Kiến trúc và sơ đồ khối

### 4.1. Sơ đồ khối phân hệ bộ nhớ đệm và Snoop Coherence

```mermaid
graph TD
    subgraph Core0_Domain [Miền Xử Lý Hart 0]
        CPU0[RISC-V Core 0]
        IC0[L1 ICache 0 - 1 KB]
        DC0[L1 DCache 0 - 8 KB MESI]
    end

    subgraph Core1_Domain [Miền Xử Lý Hart 1]
        CPU1[RISC-V Core 1]
        IC1[L1 ICache 1 - 1 KB]
        DC1[L1 DCache 1 - 8 KB MESI]
    end

    subgraph Coherence_Fabric [Khung Nhất Quán Snoop]
        SNP_ARB[dcache_snoop_arb_3to1 - Bộ Phân Xử 3 Nguồn Snoop]
        SNP_BUS[dcache_snoop_bus_2way - Kênh Broadcast 2 Chiều]
    end

    subgraph DMA_Domain [Bộ Tăng Tốc ASCON]
        DMA_SNP[ASCON Coherent DMA Snoop Channel]
    end

    subgraph Bus_Interconnect [Giao Tiếp Bus AXI4 SoC]
        IC_MUX[axi4_master_mux_2m: ICache Mux]
        DC_MUX[axi4_master_mux_2m: DCache Mux]
        M0[Master M0: ICache]
        M1[Master M1: DCache]
    end

    CPU0 -->|Nạp lệnh| IC0
    CPU0 <-->|Đọc/Ghi dữ liệu| DC0
    CPU1 -->|Nạp lệnh| IC1
    CPU1 <-->|Đọc/Ghi dữ liệu| DC1

    IC0 & IC1 --> IC_MUX --> M0
    DC0 & DC1 --> DC_MUX --> M1

    DC0 -->|Miss Snoop Req 0| SNP_ARB
    DC1 -->|Miss Snoop Req 1| SNP_ARB
    DMA_SNP -->|DMA Snoop Req| SNP_ARB

    SNP_ARB <--> SNP_BUS
    SNP_BUS <-->|Snoop Port DC0| DC0
    SNP_BUS <-->|Snoop Port DC1| DC1
```

### 4.2. Các thành phần chính và vai trò
1. **`icache_top`:** Bộ nhớ đệm lệnh gồm mảng Tag (`icache_tag_array`), mảng Data (`icache_data_array`), bộ điều khiển FSM (`icache_controller`), và bộ ghép giao thức AXI (`icache_axi_interface`).
2. **`dcache_top`:** Bộ nhớ đệm dữ liệu gồm mảng Tag kèm bit trạng thái MESI (`dcache_tag_array`), mảng Data 128-bit (`dcache_data_array`), bộ điều khiển FSM đa trạng thái (`dcache_controller`), bộ điều khiển Snoop (`dcache_snoop_ctrl`), và bộ điều khiển xả Flush (`dcache_flush_ctrl`).
3. **`dcache_snoop_arb_3to1`:** Thu nhận các yêu cầu Snoop từ Core 0, Core 1 và DMA, phân xử quyền phát tán yêu cầu theo thứ tự ưu tiên hoặc Round-Robin.
4. **`dcache_snoop_bus_2way`:** Nhận yêu cầu được duyệt từ bộ phân xử và phát đồng thời (Broadcast) đến cổng snoop của cả 2 DCache, thu hồi cờ trúng (`hit`) và dữ liệu chuyển giao (`resp_data 128-bit`).

---

## 5. Giao diện (Interface)

### 5.1. Danh sách tín hiệu chuẩn của `dcache_top`

| Tín hiệu | Hướng | Nguồn | Độ rộng | Active | Mô tả |
|---|---|---|---|---|---|
| `clk` | In | System Clock | 1 | Cạnh lên | Xung nhịp đồng bộ của cache |
| `rst_n` | In | System Reset | 1 | Thấp (0) | Reset hệ thống |
| **CPU Interface** | | | | | |
| `cpu_addr` | In | CPU Core | 32 | – | Địa chỉ truy xuất từ CPU |
| `cpu_wdata` | In | CPU Core | 32 | – | Dữ liệu ghi từ CPU |
| `cpu_wstrb` | In | CPU Core | 4 | Cao | Byte enable ghi từ CPU |
| `cpu_req` | In | CPU Core | 1 | Cao | Báo hiệu CPU yêu cầu truy cập bộ nhớ |
| `cpu_we` | In | CPU Core | 1 | Cao | Cờ ghi (`1`: Ghi / Store, `0`: Đọc / Load) |
| `cpu_rdata` | Out | dcache_top | 32 | – | Dữ liệu đọc trả về cho CPU |
| `cpu_ready` | Out | dcache_top | 1 | Cao | Báo hiệu dữ liệu đọc đã sẵn sàng hoặc lệnh ghi đã nhận |
| `fence_type` | In | CPU Core | 2 | Cao | Điều khiển lệnh rào bộ nhớ: `[0]`=Flush, `[1]`=Invalidate |
| `miss_snoop_enable`| In | SoC Config | 1 | Cao | Bật tính năng phát snoop khi bị trượt cache |
| **AXI4 Master Interface (kết nối ra Bus M1)** | | | | | |
| `mem_arid` | Out | dcache_top | 4 | – | ID yêu cầu đọc AXI |
| `mem_araddr` | Out | dcache_top | 32 | – | Địa chỉ nạp dòng nhớ từ RAM |
| `mem_arlen` | Out | dcache_top | 8 | – | Độ dài burst nạp dòng (`8'd3` = 4 beat x 32-bit = 128-bit) |
| `mem_arsize` | Out | dcache_top | 3 | – | Kích thước beat (`3'b010` = 4 Bytes) |
| `mem_arvalid` | Out | dcache_top | 1 | Cao | Yêu cầu đọc hợp lệ |
| `mem_arready` | In | Interconnect | 1 | Cao | Bus sẵn sàng nhận yêu cầu đọc |
| `mem_rdata` | In | Interconnect | 32 | – | Dữ liệu đọc từ RAM trả về |
| `mem_rlast` | In | Interconnect | 1 | Cao | Beat đọc cuối cùng của dòng |
| `mem_rvalid` | In | Interconnect | 1 | Cao | Dữ liệu đọc hợp lệ |
| `mem_rready` | Out | dcache_top | 1 | Cao | Sẵn sàng nhận dữ liệu đọc |
| `mem_awaddr` | Out | dcache_top | 32 | – | Địa chỉ xả dòng bẩn (Write-back) ra RAM |
| `mem_awlen` | Out | dcache_top | 8 | – | Độ dài burst xả dòng (`8'd3` = 4 beat x 32-bit) |
| `mem_awvalid` | Out | dcache_top | 1 | Cao | Yêu cầu ghi hợp lệ |
| `mem_awready` | In | Interconnect | 1 | Cao | Bus sẵn sàng nhận yêu cầu ghi |
| `mem_wdata` | Out | dcache_top | 32 | – | Dữ liệu xả dòng ghi ra RAM |
| `mem_wlast` | Out | dcache_top | 1 | Cao | Beat ghi cuối cùng của dòng |
| `mem_wvalid` | Out | dcache_top | 1 | Cao | Dữ liệu ghi hợp lệ |
| `mem_wready` | In | Interconnect | 1 | Cao | Bus sẵn sàng nhận dữ liệu ghi |
| `mem_bvalid` | In | Interconnect | 1 | Cao | Phản hồi hoàn tất xả dòng |
| `mem_bready` | Out | dcache_top | 1 | Cao | Sẵn sàng nhận phản hồi ghi |
| **Kênh Snoop Peer & DMA** | | | | | |
| `dc_snoop_addr` | In | Snoop Bus | 32 | – | Địa chỉ snoop nhận từ peer core hoặc DMA |
| `dc_snoop_cmd` | In | Snoop Bus | 2 | – | Lệnh snoop: `2'b00`=Read, `2'b01`=Invalidate, `2'b10`=Flush |
| `dc_snoop_req_valid`| In | Snoop Bus | 1 | Cao | Yêu cầu snoop hợp lệ |
| `dc_snoop_req_ready`| Out | dcache_top | 1 | Cao | Sẵn sàng nhận yêu cầu snoop |
| `dc_snoop_resp_valid`| Out | dcache_top | 1 | Cao | Phản hồi snoop hợp lệ |
| `dc_snoop_resp_hit` | Out | dcache_top | 1 | Cao | Dòng snoop có trong cache |
| `dc_snoop_resp_data`| Out | dcache_top | 128 | – | Toàn bộ dòng 128-bit dữ liệu chia sẻ nếu dòng đang Modified |
| `miss_snoop_addr` | Out | dcache_top | 32 | – | Địa chỉ snoop phát đi khi Core bị trượt cache |
| `miss_snoop_req_valid`| Out | dcache_top | 1 | Cao | Phát yêu cầu snoop ra arbiter |

---

## 6. Mô tả chức năng chi tiết

### 6.1. Giao thức Coherence MESI
Mỗi dòng nhớ trong `dcache_tag_array` gắn liền với trường trạng thái 2-bit:
- **`M (Modified - 2'b11)`:** Dòng nhớ chỉ có duy nhất ở cache này và đã bị sửa đổi (dữ liệu bẩn hơn RAM). Khi có peer core snoop đọc, cache phải cung cấp dữ liệu và chuyển về `S`, hoặc xả ra RAM.
- **`E (Exclusive - 2'b10)`:** Dòng nhớ chỉ có duy nhất ở cache này nhưng chưa bị sửa (sạch, giống hệt RAM). Khi Core ghi vào, chuyển tức thời lên `M` mà không cần phát tán tín hiệu bus.
- **`S (Shared - 2'b01)`:** Dòng nhớ sạch và có thể đang tồn tại đồng thời ở cache của Core khác. Khi Core muốn ghi, phải phát lệnh Invalidate để hủy bản sao của peer core rồi mới chuyển lên `M`.
- **`I (Invalid - 2'b00)`:** Dòng nhớ không hợp lệ hoặc không chứa dữ liệu.

```mermaid
stateDiagram-v2
    [*] --> Invalid
    Invalid --> Exclusive : Read Miss (Không ai có dòng này)
    Invalid --> Shared : Read Miss (Peer core có dòng này - C2C Forward)
    Invalid --> Modified : Write Miss (Nạp dòng và ghi đè)
    
    Shared --> Modified : Local Write (Phát Invalidate sang Peer)
    Shared --> Invalid : Peer Invalidate / Peer Write
    
    Exclusive --> Modified : Local Write (Nội bộ, 0-cycle bus)
    Exclusive --> Shared : Peer Snoop Read
    Exclusive --> Invalid : Peer Invalidate
    
    Modified --> Shared : Peer Snoop Read (Chuyển giao C2C Data)
    Modified --> Invalid : Peer Snoop Write (Xả bẩn và Invalidate)
```

### 6.2. Cơ chế chuyển giao trực tiếp Cache-to-Cache (C2C Transfer)
1. Core 0 phát sinh Read Miss tại địa chỉ `A`.
2. Thay vì phát lệnh nạp ngay ra RAM, Core 0 gửi yêu cầu snoop qua `dcache_snoop_arb_3to1` sang Core 1.
3. Core 1 phát hiện địa chỉ `A` đang nằm trong cache của mình ở trạng thái `Modified`:
   - Core 1 kích hoạt `dc_snoop_resp_hit = 1`.
   - Core 1 xuất toàn bộ dòng 128-bit ra `dc_snoop_resp_data`.
   - Core 1 hạ trạng thái dòng từ `Modified` xuống `Shared`.
4. Core 0 nhận trực tiếp 128-bit dữ liệu này, nạp vào data array, trả dữ liệu cho CPU và hoàn tất chỉ trong 3–4 chu kỳ clock (bỏ qua độ trễ hàng chục chu kỳ nạp từ RAM).

---

## 7. Máy trạng thái (FSM) Điều khiển DCache (`dcache_controller`)

| Trạng thái | Tên trạng thái | Điều kiện chuyển | Hoạt động chính |
|---|---|---|---|
| `3'd0` | `ST_IDLE` | `cpu_req == 1` | Kiểm tra Tag Hit/Miss |
| `3'd1` | `ST_HIT` | Trúng cache | Đọc/Ghi dữ liệu ngay, kéo `cpu_ready = 1` |
| `3'd2` | `ST_MISS_SNOOP` | Trượt cache | Phát yêu cầu snoop sang Peer Core qua Snoop Arbiter |
| `3'd3` | `ST_C2C_FILL` | Peer báo Snoop Hit & Data Valid | Nạp dòng trực tiếp từ Peer Core, hoàn tất giao dịch |
| `3'd4` | `ST_WRITEBACK` | Trượt và dòng cũ là Modified | Phát AXI Write burst xả dòng cũ ra RAM |
| `3'd5` | `ST_MEM_REFILL` | Trượt và C2C Miss | Phát AXI Read burst nạp dòng mới từ RAM |
| `3'd6` | `ST_FLUSH` | Có lệnh `fence_type[0]` | Duyệt toàn bộ mảng cache, xả hết các dòng Modified |

---

## 8. Thanh ghi thống kê hiệu năng (Hardware Counters)

Bộ nhớ đệm cung cấp các cổng xuất giá trị thống kê nối trực tiếp vào `soc_ctrl_slave`:

| Tín hiệu đếm | Độ rộng | Mô tả sự kiện được đếm |
|---|---|---|
| `stat_hits` | 32-bit | Số lần truy cập trúng cache (Cache Hits) |
| `stat_misses` | 32-bit | Số lần truy cập trượt cache (Cache Misses) |
| `stat_writes` | 32-bit | Số lần thực hiện thao tác ghi vào cache |
| `stat_peer_snoop_reqs`| 32-bit | Số yêu cầu Snoop nhận được từ Peer Core hoặc DMA |
| `stat_peer_snoop_hits`| 32-bit | Số lần Peer Snoop trúng dòng nhớ trong cache |
| `stat_c2c_forwards` | 32-bit | Số lần chuyển giao dữ liệu trực tiếp Cache-to-Cache thành công |
| `stat_mem_refills` | 32-bit | Số lần bắt buộc phải nạp lại dòng từ bộ nhớ ngoài RAM |

---

## 9. Hoạt động hệ thống (Timing Ví Dụ)

### 9.1. Quá trình xử lý Read Hit tại L1 DCache

| Chu kỳ | `clk` | `cpu_addr` | `cpu_req` | `cpu_ready` | `cpu_rdata` | Trạng thái FSM | Ghi chú |
|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---|
| 1 | ↑ | `0x1000_0020` | 1 | 0 | – | `ST_IDLE` | CPU phát yêu cầu đọc |
| 2 | ↑ | `0x1000_0020` | 1 | 1 | `0x1234_5678` | `ST_HIT` | So Tag khớp, xuất dữ liệu và kéo `ready=1` |
| 3 | ↑ | – | 0 | 0 | – | `ST_IDLE` | CPU nhận dữ liệu, kết thúc |

---

## 10. Xử lý lỗi và trường hợp biên

| Tình huống lỗi | Hành vi của Cache | Cơ chế xử lý |
|---|---|---|
| Cả 2 Core cùng ghi đồng thời vào cùng một dòng nhớ Shared | Bộ phân xử Snoop Arbiter tuần tự hóa yêu cầu | Core giành quyền trước phát Invalidate biến dòng của Core sau thành Invalid |
| Lỗi đường truyền AXI khi nạp dòng từ RAM (`RRESP = DECERR`) | Khối `dcache_controller` dừng nạp dòng | Giữ nguyên trạng thái dòng là `Invalid`, báo lỗi cho CPU |
| Yêu cầu Flush trong lúc đang có giao dịch bộ nhớ chưa hoàn thành | Bộ điều khiển trì hoãn yêu cầu Flush | Đợi hoàn tất giao dịch hiện tại rồi mới tiến hành quét xả toàn bộ mảng cache |

---

## 11. Ràng buộc và quy tắc sử dụng (Constraints)
1. **Ràng buộc nhất quán phần mềm:** Khi phần mềm chuyển giao buffer dữ liệu cho DMA mà không bật cờ Snoop tự động (`DMA_COH_CTRL[0] == 0`), phần mềm bắt buộc phải thực thi lệnh `FENCE` (xả dòng bẩn) trước khi kích hoạt DMA.
2. **Căn chỉnh dòng:** Kích thước dòng L1 DCache là 16-byte (128-bit); các truy cập vượt qua biên 16-byte sẽ bị tách thành 2 giao dịch cache riêng biệt.
3. **Reset:** Sau khi giải trừ Reset, toàn bộ mảng Tag của ICache và DCache được đặt về `0` (trạng thái `Invalid`) trong chu kỳ khởi động.

---

## 12. Phụ lục

### 12.1. Cheat Sheet tra cứu nhanh
- **L1 ICache:** 1 KB, 32B/line, Read-Only.
- **L1 DCache:** 8 KB, 16B/line, Write-Back / Write-Allocate, MESI.
- **Lệnh FENCE:** `fence_type[0]` (Flush Dirty), `fence_type[1]` (Invalidate).
- **Trạng thái MESI:** `M=3`, `E=2`, `S=1`, `I=0`.

### 12.2. Từ điển viết tắt
- **C2C:** Cache-to-Cache.
- **WB / WA:** Write-Back / Write-Allocate.
- **MESI:** Modified, Exclusive, Shared, Invalid.

### 12.3. Vấn đề cần làm rõ trong mã nguồn
| Vị trí | Mô tả vấn đề | Đề xuất xử lý | Trạng thái |
|---|---|---|---|
| `dcache_top.v:31` | Cổng `fence_type[1:0]` nhận trực tiếp từ CPU Core nhưng hiện tại CPU Core chỉ phát 2-bit fence cơ bản | Hoàn toàn tương thích giữa core và cache controller | Đã xác nhận |
