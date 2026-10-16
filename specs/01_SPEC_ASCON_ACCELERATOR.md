# Multi-Context ASCON-128 AEAD Accelerator IP — Design Specification

**Phiên bản:** 2.6  |  **Ngày:** 12/10/2026  |  **Tác giả:** EcoSecure Crypto Hardware Team  |  **Trạng thái:** Release  
**Mã nguồn tham chiếu:** `src/ascon/ascon_top.v`, `src/ascon/interface/ascon_axi_slave.v`, `src/ascon/rtl/ascon_CORE.v`, `src/ascon/rtl/ascon_CONTROLLER.v`, `src/ascon/rtl/ascon_datapath.v`, `src/ascon/rtl/ascon_watchdog.v`

---

## 1. Lịch sử phiên bản

| Phiên bản | Ngày | Nội dung thay đổi |
|---|---|---|
| 2.0 | 05/08/2026 | Bổ sung kênh DMA cho Dữ liệu liên kết (Associated Data - AD). |
| 2.3 | 20/08/2026 | Tách biệt bit chọn chế độ và hướng mã hóa trong thanh ghi `MODE` (NIST AEAD128). |
| 2.5 | 15/09/2026 | Tích hợp khối Watchdog Timer, cơ chế Zeroization bảo mật, và thanh ghi báo lỗi chi tiết. |
| 2.6 | 12/10/2026 | Đặc tả chuẩn hóa hỗ trợ Đa ngữ cảnh phần cứng (Dual-Bank CRF) và giải mã Fail-Closed. |

---

## 2. Tổng quan

### 2.1. Mục đích và phạm vi
- **Mục đích:** `ascon_ip_top` là bộ tăng tốc phần cứng thực thi thuật toán mã hóa xác thực ASCON-128 (đạt chuẩn NIST SP 800-232). Module tích hợp tập thanh ghi đa ngữ cảnh phần cứng (Context Register File - CRF) gồm 2 bank độc lập, cơ chế bảo vệ giải mã Fail-Closed, bộ định thời chống treo (Watchdog Timer), mạch xóa khóa bảo mật tức thời (Zeroization), và giao diện AXI4-Full Slave cho CPU điều khiển kết hợp kênh DMA Master chuyên dụng.
- **Phạm vi:** Tài liệu này mô tả chi tiết giao diện tín hiệu, tập thanh ghi MMIO, FSM điều khiển lõi, đường dữ liệu hoán vị, và các ràng buộc vận hành của bộ tăng tốc ASCON-128.

### 2.2. Thuật ngữ và định nghĩa

| Thuật ngữ | Định nghĩa |
|---|---|
| **AEAD** | Authenticated Encryption with Associated Data (Mã hóa xác thực kèm dữ liệu liên kết) |
| **ASCON-128** | Thuật toán AEAD chuẩn NIST sử dụng khóa 128-bit, nonce 128-bit, khối dữ liệu 64-bit |
| **CRF** | Context Register File (Tập thanh ghi lưu trạng thái cấu hình ngữ cảnh độc lập) |
| **Fail-Closed** | Cơ chế bảo mật giấu dữ liệu giải mã, chỉ trả plaintext ra thanh ghi khi Tag hợp lệ |
| **SPN** | Substitution-Permutation Network (Mạng thay thế và hoán vị trong lõi mật mã) |
| **Zeroization** | Thao tác xóa sạch dữ liệu nhạy cảm (Khóa, Nonce, Tag) về 0 khi có yêu cầu bảo mật |

### 2.3. Tài liệu tham chiếu
- NIST SP 800-232: ASCON-Based Lightweight Cryptography Standard.
- ARM AMBA® AXI and ACE Protocol Specification.
- Tài liệu quy chuẩn viết đặc tả phần cứng: [README_standard_write_spec.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/docs/README_standard_write_spec.md).

---

## 3. Tính năng

### 3.1. Tính năng hỗ trợ
- Hoàn toàn tương thích chuẩn mã hóa xác thực NIST ASCON-128 AEAD (Khóa 128-bit, Nonce 128-bit, Tag 128-bit, Khối dữ liệu 64-bit).
- Hỗ trợ cả 2 chế độ vận hành: Mã hóa (Encryption) và Giải mã kèm xác thực (Decryption & Verification).
- Tích hợp 2 bank thanh ghi ngữ cảnh phần cứng độc lập (`Bank 0` và `Bank 1`), hỗ trợ chuyển đổi ngữ cảnh tức thời không mất khóa.
- Cơ chế **Active-Context Latch**: Chốt cố định Context ID khi bắt đầu xử lý khối, ngăn ngừa hiện tượng tranh chấp (race condition) khi CPU đổi context giữa chừng.
- Cơ chế giải mã an toàn **Fail-Closed**: Dữ liệu giải mã được giữ trong bộ đệm nội bộ `reg_plain_pending`, chỉ ghi ra thanh ghi khi kết quả kiểm tra Tag khớp 100%.
- Tích hợp cơ chế xóa nhanh bộ nhớ nhạy cảm (**Zeroization**) qua cờ điều khiển `CTRL[3]`.
- Tích hợp mạch định thời **Watchdog Timer** giám sát thời gian xử lý, tự động phát hiện và ngắt khi lõi bị treo.
- Hỗ trợ hai chế độ nạp dữ liệu:
  - **CPU-Direct Mode:** Nạp trực tiếp qua thanh ghi MMIO AXI4-Full (hỗ trợ INCR burst cho lệnh `memcpy`).
  - **DMA Mode:** DMA Master 64-bit tự động đọc/ghi bộ nhớ DMEM.

### 3.2. Tính năng không hỗ trợ
- Không hỗ trợ thuật toán băm ASCON-Hash trong phiên bản hiện tại (chỉ hỗ trợ biến thể ASCON-128 AEAD).
- Không hỗ trợ độ dài khóa khác 128-bit.

---

## 4. Kiến trúc và sơ đồ khối

### 4.1. Sơ đồ khối cấu trúc IP

```mermaid
graph TD
    subgraph Slave_Interface [Giao Diện AXI4-Full Slave 32-bit]
        AXI_SLV[ascon_axi_slave]
        CRF[Context Register File: Bank 0 & Bank 1]
        FC_BUF[Fail-Closed Plaintext Buffer]
        WDT[ascon_watchdog]
    end

    subgraph DMA_Engine [Bộ Điều Khiển DMA Master 64-bit]
        DMA[ascon_dma Engine]
    end

    subgraph Core_Datapath [Khối Xử Lý Mật Mã ascon_CORE]
        CTRL[ascon_CONTROLLER - FSM Chính]
        STATE_REG[ascon_STATE_REGISTER - Thanh ghi 320-bit]
        PERM[ascon_PERMUTATION - Vòng hoán vị p^a, p^b]
        INIT[ascon_INITIALIZATION - Khởi tạo trạng thái]
        TAG_GEN[ascon_TAG_GENERATOR - Sinh mã xác thực Tag]
        TAG_CMP[ascon_TAG_COMPARATOR - So khớp mã xác thực]
    end

    AXI_SLV <--> CRF
    CRF -->|Key, Nonce, AD, Data| Core_Datapath
    DMA <-->|DMA Fetch / Write-back| Core_Datapath
    CTRL <--> STATE_REG
    STATE_REG <--> PERM
    INIT --> STATE_REG
    STATE_REG --> TAG_GEN
    TAG_GEN --> TAG_CMP
    TAG_CMP -->|core_tag_match| AXI_SLV
    WDT -->|wdt_timeout| AXI_SLV
```

### 4.2. Các thành phần chính và vai trò
1. **`ascon_axi_slave`:** Xử lý giao thức AXI4-Full Slave, ánh xạ bản đồ thanh ghi MMIO, quản lý tập thanh ghi ngữ cảnh CRF (Bank 0 và Bank 1), thực hiện cơ chế giải mã Fail-Closed và Zeroization.
2. **`ascon_CORE`:** Khối lõi tích hợp đường dữ liệu và khối điều khiển FSM của thuật toán ASCON-128.
3. **`ascon_CONTROLLER`:** Máy trạng thái FSM điều khiển quy trình 4 giai đoạn của ASCON: Khởi tạo (Initialization), Xử lý dữ liệu liên kết (Associated Data), Xử lý bản rõ/bản mã (Plaintext/Ciphertext), và Kết thúc (Finalization).
4. **`ascon_STATE_REGISTER`:** Thanh ghi 320-bit chứa trạng thái nội bộ 5 từ 64-bit ($S = x_0, x_1, x_2, x_3, x_4$).
5. **`ascon_PERMUTATION`:** Mạch thực hiện phép biến đổi phi tuyến S-box 5-bit và khuếch tán tuyến tính 64-bit cho các vòng lặp hoán vị ($a=12$ vòng, $b=6$ vòng).
6. **`ascon_TAG_COMPARATOR`:** Bộ so sánh phần cứng kiểm tra tính toàn vẹn của Tag 128-bit nhận được trong chế độ giải mã.
7. **`ascon_watchdog`:** Bộ đếm bảo vệ quá thời gian xử lý, phát cờ `wdt_timeout` khi số chu kỳ vượt ngưỡng cấu hình.

---

## 5. Giao diện (Interface)

### 5.1. Danh sách tín hiệu chuẩn của `ascon_ip_top`

| Tín hiệu | Hướng | Nguồn | Độ rộng | Active | Mô tả |
|---|---|---|---|---|---|
| `clk` | In | Clock hệ thống | 1 | Cạnh lên | Xung nhịp đồng bộ của bộ tăng tốc |
| `rst_n` | In | System Reset | 1 | Thấp (0) | Tín hiệu reset hệ thống |
| **AXI4 Slave (CPU MMIO)** | | | | | |
| `S_AXI_AWID` | In | AXI Master | 4 | – | Mã nhận diện giao dịch ghi |
| `S_AXI_AWADDR` | In | AXI Master | 32 | – | Địa chỉ ghi AXI (offset 12-bit) |
| `S_AXI_AWLEN` | In | AXI Master | 8 | – | Độ dài burst ghi (số beat - 1) |
| `S_AXI_AWSIZE` | In | AXI Master | 3 | – | Kích thước mỗi beat ghi |
| `S_AXI_AWBURST` | In | AXI Master | 2 | – | Kiểu burst ghi (FIXED, INCR) |
| `S_AXI_AWVALID` | In | AXI Master | 1 | Cao | Báo hiệu địa chỉ ghi hợp lệ |
| `S_AXI_AWREADY` | Out | Slave | 1 | Cao | Slave sẵn sàng nhận địa chỉ ghi |
| `S_AXI_WDATA` | In | AXI Master | 32 | – | Dữ liệu ghi AXI |
| `S_AXI_WSTRB` | In | AXI Master | 4 | Cao | Byte enable ghi |
| `S_AXI_WLAST` | In | AXI Master | 1 | Cao | Báo hiệu beat ghi cuối cùng của burst |
| `S_AXI_WVALID` | In | AXI Master | 1 | Cao | Báo hiệu dữ liệu ghi hợp lệ |
| `S_AXI_WREADY` | Out | Slave | 1 | Cao | Slave sẵn sàng nhận dữ liệu ghi |
| `S_AXI_BID` | Out | Slave | 4 | – | Mã phản hồi ghi |
| `S_AXI_BRESP` | Out | Slave | 2 | – | Trạng thái phản hồi ghi (OKAY, DECERR) |
| `S_AXI_BVALID` | Out | Slave | 1 | Cao | Báo hiệu phản hồi ghi hợp lệ |
| `S_AXI_BREADY` | In | AXI Master | 1 | Cao | Master sẵn sàng nhận phản hồi ghi |
| `S_AXI_ARID` | In | AXI Master | 4 | – | Mã nhận diện giao dịch đọc |
| `S_AXI_ARADDR` | In | AXI Master | 32 | – | Địa chỉ đọc AXI (offset 12-bit) |
| `S_AXI_ARLEN` | In | AXI Master | 8 | – | Độ dài burst đọc |
| `S_AXI_ARSIZE` | In | AXI Master | 3 | – | Kích thước mỗi beat đọc |
| `S_AXI_ARBURST` | In | AXI Master | 2 | – | Kiểu burst đọc |
| `S_AXI_ARVALID` | In | AXI Master | 1 | Cao | Báo hiệu địa chỉ đọc hợp lệ |
| `S_AXI_ARREADY` | Out | Slave | 1 | Cao | Slave sẵn sàng nhận địa chỉ đọc |
| `S_AXI_RID` | Out | Slave | 4 | – | Mã nhận diện dữ liệu đọc |
| `S_AXI_RDATA` | Out | Slave | 32 | – | Dữ liệu đọc trả về |
| `S_AXI_RRESP` | Out | Slave | 2 | – | Trạng thái phản hồi đọc |
| `S_AXI_RLAST` | Out | Slave | 1 | Cao | Báo hiệu beat đọc cuối cùng |
| `S_AXI_RVALID` | Out | Slave | 1 | Cao | Báo hiệu dữ liệu đọc hợp lệ |
| `S_AXI_RREADY` | In | AXI Master | 1 | Cao | Master sẵn sàng nhận dữ liệu đọc |
| **AXI4 Master (DMA 64-bit)** | | | | | |
| `M_AXI_AWADDR` | Out | DMA Master | 32 | – | Địa chỉ ghi DMA ra bộ nhớ |
| `M_AXI_AWLEN` | Out | DMA Master | 8 | – | Độ dài burst ghi DMA |
| `M_AXI_AWVALID` | Out | DMA Master | 1 | Cao | Báo hiệu yêu cầu ghi DMA hợp lệ |
| `M_AXI_AWREADY` | In | AXI Slave | 1 | Cao | Slave sẵn sàng nhận lệnh ghi DMA |
| `M_AXI_WDATA` | Out | DMA Master | 64 | – | Dữ liệu ghi 64-bit của DMA |
| `M_AXI_WSTRB` | Out | DMA Master | 8 | Cao | Byte enable ghi DMA |
| `M_AXI_WLAST` | Out | DMA Master | 1 | Cao | Beat ghi DMA cuối cùng |
| `M_AXI_WVALID` | Out | DMA Master | 1 | Cao | Dữ liệu ghi DMA hợp lệ |
| `M_AXI_WREADY` | In | AXI Slave | 1 | Cao | Slave sẵn sàng nhận dữ liệu ghi DMA |
| `M_AXI_BVALID` | In | AXI Slave | 1 | Cao | Phản hồi ghi DMA hợp lệ |
| `M_AXI_BREADY` | Out | DMA Master | 1 | Cao | DMA sẵn sàng nhận phản hồi ghi |
| `M_AXI_ARADDR` | Out | DMA Master | 32 | – | Địa chỉ đọc DMA từ bộ nhớ |
| `M_AXI_ARLEN` | Out | DMA Master | 8 | – | Độ dài burst đọc DMA |
| `M_AXI_ARVALID` | Out | DMA Master | 1 | Cao | Báo hiệu yêu cầu đọc DMA hợp lệ |
| `M_AXI_ARREADY` | In | AXI Slave | 1 | Cao | Slave sẵn sàng nhận lệnh đọc DMA |
| `M_AXI_RDATA` | In | AXI Slave | 64 | – | Dữ liệu đọc 64-bit nạp vào DMA |
| `M_AXI_RLAST` | In | AXI Slave | 1 | Cao | Beat đọc cuối cùng nạp vào DMA |
| `M_AXI_RVALID` | In | AXI Slave | 1 | Cao | Dữ liệu đọc DMA hợp lệ |
| `M_AXI_RREADY` | Out | DMA Master | 1 | Cao | DMA sẵn sàng nhận dữ liệu đọc |
| **Ngắt & Coherence** | | | | | |
| `irq` | Out | ASCON Slave | 1 | Cao | Xung/mức ngắt báo hoàn tất hoặc lỗi |
| `DC_SNOOP_*` | Bi-dir | Sideband Snoop | Đa kênh | – | Bus kết nối snoop duy trì nhất quán với DCache |

### 5.2. Tham số cấu hình (Parameters)

| Tham số | Giá trị mặc định | Mô tả |
|---|---|---|
| `G_COMB_RND_128` | `6` | Số vòng hoán vị tổ hợp p^b trong một chu kỳ clock (ASCON-128) |
| `G_COMB_RND_128A` | `4` | Số vòng hoán vị tổ hợp p^a trong một chu kỳ clock |
| `S_ADDR_WIDTH` / `S_DATA_WIDTH` | `32` / `32` | Độ rộng địa chỉ và dữ liệu kênh Slave AXI |
| `M_ADDR_WIDTH` / `M_DATA_WIDTH` | `32` / `64` | Độ rộng địa chỉ và dữ liệu kênh Master DMA AXI |
| `RD_FIFO_DEPTH` / `WR_FIFO_DEPTH` | `512` / `1024` | Độ sâu hàng đợi FIFO nạp và xuất của kênh DMA |

---

## 6. Mô tả chức năng chi tiết

### 6.1. Quản lý Đa Ngữ Cảnh (Multi-Context CRF)
- Khối tích hợp 2 bank thanh ghi phần cứng độc lập. Thanh ghi `CONTEXT_SEL` (`0x008`) cho phép phần mềm chuyển đổi giữa Bank 0 và Bank 1.
- Tín hiệu `core_context_sel` chọn bank cung cấp cho lõi. Khi `core_busy = 1` hoặc `dma_busy = 1`, giá trị ngữ cảnh đang chạy được ghim cố định qua `reg_context_active`. Phần mềm có thể ghi dữ liệu cấu hình vào bank còn lại cho phiên tiếp theo mà không làm sai lệch phiên hiện tại.

### 6.2. Cơ chế giải mã an toàn Fail-Closed
- Trong chế độ Giải mã (`MODE[1] = 1`), toàn bộ khối bản rõ sau phép cộng XOR không được xuất thẳng ra thanh ghi `CTEXT_0..3`.
- Dữ liệu bản rõ được giữ an toàn tại các thanh ghi tạm `reg_plain_pending_0..3`.
- Khi quá trình giải mã hoàn tất, bộ so sánh `ascon_TAG_COMPARATOR` đối chiếu Tag tính toán với Tag người dùng nạp vào (`TAG_IN_0..3`).
  - **Nếu Tag trùng khớp (`core_tag_match = 1`):** Dữ liệu từ `reg_plain_pending` được chuyển sang thanh ghi `PTEXT_0..3`, cờ `STATUS[1] = 1` (DONE).
  - **Nếu Tag sai lệch (`core_tag_match = 0`):** `reg_plain_pending` bị xóa về 0, thanh ghi `PTEXT` giữ nguyên giá trị cũ, và bật cờ lỗi dính `STATUS[6] = 1` (`status_tag_mismatch`).

### 6.3. Xóa bộ nhớ an toàn (Zeroization)
- Khi phần mềm phát lệnh ghi `1` vào bit `CTRL[3]`, toàn bộ các thanh ghi Khóa (`KEY_0..3`), Nonce (`NONCE_0..3`), và Tag (`TAG_0..3`) thuộc cả 2 bank sẽ bị xóa cưỡng bức về `32'h0000_0000` ngay trong chu kỳ tiếp theo, loại bỏ nguy cơ rò rỉ khóa qua phân tích bộ nhớ.

---

## 7. Máy trạng thái (FSM)

### 7.1. FSM Kênh Ghi AXI Slave (`wr_state`)

```mermaid
stateDiagram-v2
    [*] --> WR_IDLE
    WR_IDLE --> WR_DATA : AW Handshake (AWVALID & AWREADY)
    WR_DATA --> WR_DATA : Beat data handshake (tăng wr_addr_lat khi !WLAST)
    WR_DATA --> WR_RESP : Beat cuối (WLAST & WVALID & WREADY)
    WR_RESP --> WR_DONE : B Handshake (BVALID & BREADY)
    WR_DONE --> WR_IDLE : Hoàn tất chu trình ghi
```

- `WR_IDLE (2'b00)`: Chờ yêu cầu ghi địa chỉ.
- `WR_DATA (2'b01)`: Nhận dữ liệu từng beat. Hỗ trợ INCR burst tự động tăng địa chỉ `wr_addr_lat += 4`.
- `WR_RESP (2'b10)`: Phát tín hiệu phản hồi `BVALID = 1`.
- `WR_DONE (2'b11)`: Đặt lại trạng thái kênh về rảnh.

### 7.2. FSM Điều khiển lõi ASCON (`ascon_CONTROLLER`)

| Trạng thái | Tên trạng thái | Điều kiện chuyển | Trạng thái tiếp theo |
|---|---|---|---|
| `4'd0` | `ST_IDLE` | `core_start == 1` | `ST_INIT` |
| `4'd1` | `ST_INIT` | Hoàn thành $a=12$ vòng hoán vị | `ST_AD_PROC` hoặc `ST_PT_PROC` |
| `4'd2` | `ST_AD_PROC` | Đã nạp hết Associated Data | `ST_PT_PROC` |
| `4'd3` | `ST_PT_PROC` | Đã nạp hết các khối dữ liệu | `ST_FINAL` |
| `4'd4` | `ST_FINAL` | Hoàn thành $a=12$ vòng hoán vị cuối | `ST_DONE` |
| `4'd5` | `ST_DONE` | Xuất tín hiệu `core_done = 1` | `ST_IDLE` |

---

## 8. Thanh ghi và bản đồ địa chỉ (Register Map)

Căn cứ từ Base Address: `0x2000_0000` (Kích thước 4 KB).

| Offset | Tên thanh ghi | Quyền | Reset Value | Mô tả chi tiết các trường bit |
|:---:|:---|:---:|:---:|:---|
| `0x000` | `MODE` | RW | `0x0000_0000` | **[1]:** Hướng mã hóa (`0`: Encrypt, `1`: Decrypt). **[0]:** Reserved (`0`). |
| `0x004` | `STATUS` | RO | `0x0000_0000` | **[0]:** Core Busy, **[1]:** Core Done, **[2]:** DMA Busy, **[3]:** DMA Done, **[4]:** Core Error, **[5]:** DMA Aggregate Error, **[6]:** Tag Mismatch, **[7]:** WDT Timeout, **[8]:** DMA Read Error, **[9]:** DMA Write Error, **[10]:** DMA FIFO Overflow. |
| `0x008` | `CONTEXT_SEL`| RW | `0x0000_0000` | **[0]:** Lựa chọn Bank ngữ cảnh kích hoạt (`0`: Bank 0, `1`: Bank 1). |
| `0x00C` | `IRQ_EN` | RW | `0x0000_0000` | **[0]:** Core Done IRQ En, **[1]:** DMA Done IRQ En, **[2]:** Error IRQ En. |
| `0x010`–`0x01C` | `KEY_0`..`3` | RW | `0x0000_0000` | Khóa bảo mật 128-bit (4 từ x 32-bit: `KEY_0` là LSB, `KEY_3` là MSB). |
| `0x020` | `CTRL` | W1S | `0x0000_0000` | **[0]:** Start Core, **[1]:** Soft Reset, **[2]:** DMA Enable, **[3]:** Zeroize (xóa sạch khóa và dữ liệu nhạy cảm). |
| `0x024`–`0x030` | `NONCE_0`..`3` | RW | `0x0000_0000` | Số ngẫu nhiên Nonce 128-bit. |
| `0x034`–`0x038` | `PTEXT_0`..`1` | RW | `0x0000_0000` | Khối Plaintext thấp (64-bit rate block). |
| `0x03C` | `DATA_LEN` | RW | `0x0000_0008` | Số byte dữ liệu thực tế cần mã hóa. |
| `0x040`–`0x044` | `CTEXT_0`..`1` | RO | `0x0000_0000` | Khối Ciphertext xuất ra (64-bit rate block). |
| `0x048`–`0x054` | `TAG_0`..`3` | RO | `0x0000_0000` | Mã xác thực Tag 128-bit kết quả sinh ra sau mã hóa. |
| `0x058`–`0x064` | `AD_DATA_0`..`3`| RW | `0x0000_0000` | Dữ liệu liên kết (Associated Data) trực tiếp nạp từ CPU (tối đa 128-bit). |
| `0x100` | `DMA_SRC` | RW | `0x0000_0000` | Địa chỉ nguồn RAM của buffer dữ liệu cần đọc bởi DMA. |
| `0x104` | `DMA_DST` | RW | `0x0000_0000` | Địa chỉ đích RAM lưu kết quả xuất ra bởi DMA. |
| `0x108` | `DMA_LEN` | RW | `0x0000_0000` | Kích thước dữ liệu xử lý DMA (Byte). |
| `0x114` | `DMA_BURST` | RW | `0x0000_0000` | Cấu hình độ dài burst AXI cho DMA (`0` = 1 beat). |
| `0x11C` | `DMA_ERR_ADDR`| RO | `0x0000_0000` | Địa chỉ gây lỗi giao dịch bus AXI gần nhất của DMA. |
| `0x120` | `AD_ADDR` | RW | `0x0000_0000` | Địa chỉ nguồn bộ nhớ chứa Associated Data cho DMA. |
| `0x124` | `AD_LEN` | RW | `0x0000_0000` | Độ dài Associated Data cho DMA (Byte). |
| `0x128`–`0x134` | `TAG_IN_0`..`3` | RW | `0x0000_0000` | Tag 128-bit kỳ vọng nạp vào để đối chiếu khi Giải mã. |
| `0x138` | `WDT_CFG` | RW | `0x0000_FFFF` | Ngưỡng số chu kỳ đếm tối đa của Watchdog Timer. |
| `0x13C` | `WDT_CTRL` | RW | `0x0000_0000` | **[0]:** Bật Watchdog Timer (`1`: Enable, `0`: Disable). |
| `0x150` | `ATU_BASE` | RW | `0x0000_0000` | Địa chỉ cơ sở cho cửa sổ dịch địa chỉ ATU của DMA. |
| `0x154` | `ATU_WINDOW` | RW | `0x0000_0000` | Kích thước cửa sổ dịch địa chỉ ATU của DMA. |
| `0x158` | `DMA_COH_CTRL`| RW | `0x0000_0000` | **[0]:** Read Snoop Enable, **[1]:** Write Invalidate Enable. |

---

## 9. Hoạt động hệ thống (Operation & Timing)

### 9.1. Trình tự Mã hóa AEAD qua CPU-Direct Mode
1. **Cấu hình:** CPU ghi `KEY_0..3`, `NONCE_0..3`, `MODE = 0` (Encrypt), `DATA_LEN = 8`.
2. **Nạp dữ liệu:** CPU ghi 64-bit plaintext vào `PTEXT_0` và `PTEXT_1`.
3. **Kích hoạt:** CPU ghi `0x1` vào thanh ghi `CTRL` (phát xung `core_start`).
4. **Chu kỳ thực thi:**
   - Chu kỳ 1–2: Lõi nạp Khóa, Nonce và thực thi khởi tạo $p^a$ (12 vòng).
   - Chu kỳ 3–4: Hấp thụ Plaintext, xuất Ciphertext vào `CTEXT_0..1`.
   - Chu kỳ 5–6: Thực thi Finalization $p^a$ (12 vòng), sinh Tag vào `TAG_0..3`.
   - Chu kỳ 7: Kéo cờ `STATUS[1] = 1` (Core Done), kích hoạt xung ngắt `irq`.

### 9.2. Trình tự Giải mã an toàn kèm xác thực Tag
1. **Cấu hình:** CPU ghi `MODE = 2` (Decrypt), nạp `KEY_0..3`, `NONCE_0..3`, và Tag kỳ vọng vào `TAG_IN_0..3`.
2. **Kích hoạt:** CPU phát lệnh `START`.
3. **Kết quả:**
   - Bản rõ được giải mã và lưu tạm trong `reg_plain_pending`.
   - Bộ so sánh Tag đối chiếu `core_tag_out` với `TAG_IN`.
   - Nếu khớp: `PTEXT_0..1` được cập nhật, `STATUS[1] = 1`.
   - Nếu không khớp: `STATUS[6] = 1` (`status_tag_mismatch`), `PTEXT_0..1` giữ nguyên hoặc trả về `0`.

---

## 10. Xử lý lỗi và trường hợp biên

| Tình huống lỗi | Hành vi của thiết kế | Cờ trạng thái báo hiệu |
|---|---|---|
| Giải mã gặp Tag không hợp lệ | Khóa dữ liệu bản rõ (Fail-Closed), không cho phép CPU đọc dữ liệu hỏng | `STATUS[6] = 1` (TAG_MISMATCH) |
| Lõi bị kẹt trạng thái quá chu kỳ cho phép | Khối Watchdog Timer đếm tràn | `STATUS[7] = 1` (WDT_TIMEOUT), phát ngắt báo lỗi |
| DMA gặp lỗi bus AXI khi đọc dữ liệu | DMA dừng khẩn cấp, chốt địa chỉ gây lỗi | `STATUS[8] = 1` (RD_ERR), `STATUS[5] = 1`, địa chỉ tại `0x11C` |
| DMA gặp lỗi tràn hàng đợi FIFO | Dừng truyền dữ liệu | `STATUS[10] = 1` (FIFO_OV) |

---

## 11. Ràng buộc và quy tắc sử dụng (Constraints)
1. **Ràng buộc chốt ngữ cảnh:** Không thay đổi giá trị trong `KEY` hoặc `NONCE` của cùng một Bank khi cờ `STATUS[0] == 1` (Core Busy).
2. **Ràng buộc nạp Burst:** Khi nạp Khóa hoặc Nonce bằng lệnh `memcpy` phát burst AXI INCR 4-beat, địa chỉ bắt đầu phải được căn chỉnh 16-byte (`0x010` hoặc `0x024`).
3. **Ràng buộc Zeroize:** Thao tác Zeroize (`CTRL[3]=1`) sẽ xóa toàn bộ nội dung nhạy cảm của cả 2 bank; phần mềm phải nạp lại Khóa và Nonce trước khi phát lệnh mã hóa tiếp theo.

---

## 12. Phụ lục

### 12.1. Cheat Sheet tra cứu nhanh
- **Địa chỉ Base:** `0x2000_0000`.
- **Khởi động mã hóa:** Ghi `0x0000_0001` vào `0x2000_0020`.
- **Kiểm tra hoàn tất:** Đọc `0x2000_0004`, bit `[1] == 1`.
- **Xóa khóa khẩn cấp:** Ghi `0x0000_0008` vào `0x2000_0020`.

### 12.2. Từ điển viết tắt
- **CRF:** Context Register File.
- **WDT:** Watchdog Timer.
- **LSB / MSB:** Least / Most Significant Bit.

### 12.3. Vấn đề cần làm rõ trong mã nguồn
| Vị trí | Mô tả vấn đề | Đề xuất xử lý | Trạng thái |
|---|---|---|---|
| `ascon_axi_slave.v:227` | Các thanh ghi `PTEXT_2` và `PTEXT_3` tại offset `0x068` và `0x06C` dùng để nạp nửa trên khối 128-bit cho NIST AEAD128 rate mở rộng, nhưng phần mềm kế thừa chỉ dùng `PTEXT_0/1` | Giữ nguyên để tương thích ngược ABI, tài liệu hóa rõ ràng cách dùng | Đã ghi nhận |
