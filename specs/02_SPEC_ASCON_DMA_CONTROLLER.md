# ASCON Coherent DMA Controller & Bus Width Converter — Design Specification

**Phiên bản:** 2.0  |  **Ngày:** 12/10/2026  |  **Tác giả:** EcoSecure Gateway Architecture Team  |  **Trạng thái:** Release  
**Mã nguồn tham chiếu:** `src/ascon/dma/ascon_dma.v`, `src/ascon/axi_width_converter_64to32.v`, `src/ascon/dma/rtl/dma_ctrl_fsm.v`, `src/ascon/dma/rtl/dma_read_engine.v`, `src/ascon/dma/rtl/dma_write_engine.v`, `src/ascon/dma/rtl/dma_atu.v`

---

## 1. Lịch sử phiên bản

| Phiên bản | Ngày | Nội dung thay đổi |
|---|---|---|
| 1.0 | 10/06/2026 | Khởi tạo module DMA chuyên dụng cho ASCON (đọc/ghi 64-bit đơn khối). |
| 1.5 | 15/07/2026 | Bổ sung hàng đợi FIFO sâu (RD 512, WR 1024) và bộ chuyển đổi độ rộng bus 64-to-32. |
| 2.0 | 12/10/2026 | Tích hợp kênh DMA nạp Dữ liệu liên kết (AD), khối dịch địa chỉ ATU và kênh Snoop duy trì nhất quán với L1 DCache. |

---

## 2. Tổng quan

### 2.1. Mục đích và phạm vi
- **Mục đích:** Module `ascon_dma` là bộ điều khiển DMA trực tiếp chuyên dụng cho bộ tăng tốc ASCON-128 AEAD. Module có nhiệm vụ tự động điều phối toàn bộ chu trình nạp dữ liệu từ bộ nhớ chính (DMEM/RAM), chuyển tiếp vào lõi mật mã `ascon_CORE`, và ghi kết quả bản mã kèm mã xác thực (Ciphertext + Tag) ngược lại bộ nhớ mà không cần sự can thiệp liên tục của CPU. Đi kèm là khối `axi_width_converter_64to32` giúp thích ứng bus 64-bit của DMA với ma trận chuyển mạch AXI4 32-bit của hệ thống SoC.
- **Phạm vi:** Tài liệu này mô tả chi tiết kiến trúc đường nạp/xuất dữ liệu, các máy trạng thái điều khiển, cơ chế Snoop duy trì tính nhất quán bộ nhớ đệm, khối dịch địa chỉ ATU, và khối chuyển đổi độ rộng bus.

### 2.2. Thuật ngữ và định nghĩa

| Thuật ngữ | Định nghĩa |
|---|---|
| **DMA** | Direct Memory Access (Bộ điều khiển truy cập bộ nhớ trực tiếp) |
| **ATU** | Address Translation Unit (Khối dịch địa chỉ bộ nhớ phần cứng) |
| **Skid Buffer** | Bộ đệm nạp trước cho phép duy trì đường ống dữ liệu không có chu kỳ trễ (0-wait) |
| **Snoop** | Kỹ thuật kiểm tra đường bên để phát hiện sự thay đổi dữ liệu trong bộ nhớ đệm L1 |
| **Width Converter** | Mạch chuyển đổi kích thước bus dữ liệu giữa các miền độ rộng khác nhau (64-bit $\leftrightarrow$ 32-bit) |

### 2.3. Tài liệu tham chiếu
- ARM AMBA® AXI and ACE Protocol Specification (v4.0).
- Quy chuẩn viết đặc tả thiết kế phần cứng: [README_standard_write_spec.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/docs/README_standard_write_spec.md).

---

## 3. Tính năng

### 3.1. Tính năng hỗ trợ
- Kênh Master AXI4 64-bit hiệu năng cao hỗ trợ giao dịch burst đọc và ghi.
- Hàng đợi FIFO đồng bộ dung lượng lớn: FIFO đọc (512 phần tử 64-bit) và FIFO ghi (1024 phần tử 64-bit), triệt tiêu hoàn toàn độ trễ chờ bus.
- Tự động thực hiện chu trình đầy đủ của chuẩn NIST AEAD: Nạp Dữ liệu liên kết (Associated Data) $\rightarrow$ Nạp Bản rõ (Plaintext) $\rightarrow$ Ghi Bản mã (Ciphertext) $\rightarrow$ Ghi Tag xác thực 128-bit.
- Cơ chế **Selective Coherent Snooping**: Kênh giao tiếp snoop đường bên (`DC_SNOOP_*`) kết nối trực tiếp với bộ phân xử Snoop Arbiter của L1 DCache, đảm bảo dữ liệu đọc luôn là phiên bản mới nhất từ cache CPU.
- Bộ dịch địa chỉ **ATU (Address Translation Unit)**: Cho phép ánh xạ linh hoạt vùng nhớ DMA qua các thanh ghi cấu hình `ATU_BASE` và `ATU_WINDOW`.
- Bộ đệm nạp trước (Read-Ahead Skid Buffer) 2 phần tử giúp giảm khoảng cách xuất khối (Block Output Gap) xuống chỉ còn 4 chu kỳ clock.
- Bộ chuyển đổi độ rộng bus AXI **64-to-32 bit** hoàn chỉnh: Chuyển 1 beat 64-bit từ DMA thành 2 beat 32-bit căn chỉnh trên bus Crossbar AXI4 của SoC.
- Cơ chế bắt và chốt lỗi phân cấp chi tiết: Lỗi đọc (`status_rd_error`), lỗi ghi (`status_wr_error`), tràn FIFO (`status_fifo_overflow`), và chốt địa chỉ gây lỗi (`dma_err_addr`).

### 3.2. Tính năng không hỗ trợ
- Không hỗ trợ truyền dữ liệu không căn chỉnh biên 8-byte (driver phần mềm bắt buộc phải căn chỉnh địa chỉ theo 8-byte).
- Không hỗ trợ đọc và ghi đồng thời (được điều phối tuần tự qua FSM trung tâm).

---

## 4. Kiến trúc và sơ đồ khối

### 4.1. Sơ đồ khối cấu trúc DMA

```mermaid
graph TD
    subgraph Control_Channel [Kênh Điều Khiển & Cấu Hình]
        CTRL_IN[src_addr, dst_addr, byte_len, ad_src_addr, ad_len, dma_start]
        ATU_BLOCK[dma_atu - Dịch địa chỉ nguồn/đích]
        SNOOP_BLOCK[dma_snoop_arb - Giao diện Snoop L1 Cache]
    end

    subgraph DMA_Core [Khối Lõi DMA]
        FSM[dma_ctrl_fsm - Máy trạng thái trung tâm]
        RD_ENG[dma_read_engine - Động cơ phát lệnh đọc AXI]
        WR_ENG[dma_write_engine - Động cơ phát lệnh ghi AXI]
        RD_FIFO[sync_fifo: 512 x 64-bit]
        WR_FIFO[sync_fifo: 1024 x 64-bit]
        ERR_LATCH[dma_err_latch - Chốt lỗi & địa chỉ lỗi]
    end

    subgraph Width_Converter [Chuyển Đổi Độ Rộng Bus]
        CONV[axi_width_converter_64to32]
    end

    CTRL_IN --> ATU_BLOCK --> FSM
    FSM --> RD_ENG & WR_ENG
    RD_ENG -->|AXI Read 64b| RD_FIFO -->|core_data_in| ASCON_CORE[Lõi ascon_CORE]
    ASCON_CORE -->|core_data_out| WR_FIFO -->|AXI Write 64b| WR_ENG
    RD_ENG & WR_ENG <--> CONV
    CONV <-->|AXI4 Master 32-bit| XBAR[AXI4 Crossbar Hệ Thống]
    SNOOP_BLOCK <-->|dc_snoop_*| L1_DCACHE[Bộ Phân Xử Snoop L1 DCache]
    RD_ENG & WR_ENG --> ERR_LATCH
```

### 4.2. Các thành phần chính và vai trò
1. **`dma_ctrl_fsm`:** FSM chỉ huy tuần tự toàn bộ quá trình: khởi tạo $\rightarrow$ nạp AD $\rightarrow$ nạp Plaintext $\rightarrow$ chờ Core xử lý $\rightarrow$ xả Ciphertext $\rightarrow$ xả Tag $\rightarrow$ kết thúc.
2. **`dma_read_engine`:** Phát lệnh đọc AXI4 (`ARVALID`, `ARADDR`, `ARLEN`), nhận dữ liệu đọc từ RAM và đẩy vào `sync_fifo` đọc.
3. **`dma_write_engine`:** Lấy dữ liệu đã mã hóa từ `sync_fifo` ghi, phát lệnh ghi AXI4 (`AWVALID`, `WVALID`, `WLAST`), và nhận phản hồi `BVALID`.
4. **`dma_atu`:** Kiểm tra và tịnh tiến địa chỉ truy cập nếu địa chỉ nằm trong phạm vi cửa sổ được chỉ định bởi `atu_base` và `atu_window`.
5. **`dma_snoop_arb`:** Phát yêu cầu snoop sang L1 DCache khi đọc dữ liệu nếu cờ `coh_ctrl[0] = 1`.
6. **`axi_width_converter_64to32`:** Chia mỗi transaction 64-bit thành 2 transaction 32-bit kế tiếp nhau trên bus AXI4 của SoC, ghép nối tín hiệu handshake giữa hai miền bus.

---

## 5. Giao diện (Interface)

### 5.1. Danh sách tín hiệu chuẩn của `ascon_dma`

| Tín hiệu | Hướng | Nguồn | Độ rộng | Active | Mô tả |
|---|---|---|---|---|---|
| `clk` | In | Clock hệ thống | 1 | Cạnh lên | Xung nhịp đồng bộ của bộ điều khiển DMA |
| `rst_n` | In | System Reset | 1 | Thấp (0) | Tín hiệu reset tích cực mức thấp |
| **Kênh điều khiển (từ Slave)** | | | | | |
| `src_addr` | In | ascon_axi_slave | 32 | – | Địa chỉ cơ sở nguồn của Plaintext trong RAM |
| `dst_addr` | In | ascon_axi_slave | 32 | – | Địa chỉ cơ sở đích của Ciphertext trong RAM |
| `byte_len` | In | ascon_axi_slave | 32 | – | Số lượng byte dữ liệu Plaintext cần truyền |
| `burst_len` | In | ascon_axi_slave | 8 | – | Cấu hình độ dài burst AXI (thường bằng 0: 1 beat) |
| `ad_src_addr` | In | ascon_axi_slave | 32 | – | Địa chỉ bộ nhớ chứa Associated Data |
| `ad_len` | In | ascon_axi_slave | 32 | – | Độ dài Associated Data (Byte) |
| `atu_base` | In | ascon_axi_slave | 32 | – | Địa chỉ cơ sở cho khối dịch địa chỉ ATU |
| `atu_window` | In | ascon_axi_slave | 32 | – | Kích thước cửa sổ dịch địa chỉ ATU |
| `coh_ctrl` | In | ascon_axi_slave | 2 | – | Điều khiển tính nhất quán ([0]: Read Snoop, [1]: Invalidate) |
| `dma_start` | In | ascon_axi_slave | 1 | Cạnh lên | Xung phát lệnh khởi động chu trình DMA |
| `dma_soft_rst`| In | ascon_axi_slave | 1 | Cạnh lên | Xung reset mềm riêng cho khối DMA |
| `decrypt` | In | ascon_axi_slave | 1 | Cao | Cờ chỉ định chế độ giải mã |
| `core_tag_match`| In | ascon_CORE | 1 | Cao | Kết quả so khớp Tag từ lõi mật mã |
| `dma_busy` | Out | ascon_dma | 1 | Cao | Báo hiệu DMA đang trong quá trình truyền dữ liệu |
| `dma_done` | Out | ascon_dma | 1 | Cao | Báo hiệu DMA đã hoàn tất toàn bộ chu trình truyền |
| `dma_error` | Out | ascon_dma | 1 | Cao | Báo hiệu lỗi tập hợp của DMA |
| **AXI4 Master 64-bit** | | | | | |
| `M_AXI_AWADDR` | Out | DMA Write Engine | 32 | – | Địa chỉ ghi AXI4 64-bit |
| `M_AXI_AWLEN` | Out | DMA Write Engine | 8 | – | Độ dài burst ghi (số beat - 1) |
| `M_AXI_AWSIZE` | Out | DMA Write Engine | 3 | – | Kích thước beat (`3'b011` = 8 Bytes = 64 bits) |
| `M_AXI_AWVALID`| Out | DMA Write Engine | 1 | Cao | Yêu cầu ghi hợp lệ |
| `M_AXI_AWREADY`| In | Converter | 1 | Cao | Phản hồi sẵn sàng nhận địa chỉ ghi |
| `M_AXI_WDATA` | Out | DMA Write Engine | 64 | – | Dữ liệu ghi 64-bit |
| `M_AXI_WSTRB` | Out | DMA Write Engine | 8 | Cao | Byte enable cho 8 byte dữ liệu |
| `M_AXI_WLAST` | Out | DMA Write Engine | 1 | Cao | Beat ghi cuối cùng của burst |
| `M_AXI_WVALID` | Out | DMA Write Engine | 1 | Cao | Dữ liệu ghi hợp lệ |
| `M_AXI_WREADY` | In | Converter | 1 | Cao | Phản hồi sẵn sàng nhận dữ liệu ghi |
| `M_AXI_BVALID` | In | Converter | 1 | Cao | Phản hồi hoàn tất giao dịch ghi |
| `M_AXI_BREADY` | Out | DMA Write Engine | 1 | Cao | Sẵn sàng nhận phản hồi ghi |
| `M_AXI_ARADDR` | Out | DMA Read Engine | 32 | – | Địa chỉ đọc AXI4 64-bit |
| `M_AXI_ARLEN` | Out | DMA Read Engine | 8 | – | Độ dài burst đọc (số beat - 1) |
| `M_AXI_ARSIZE` | Out | DMA Read Engine | 3 | – | Kích thước beat (`3'b011` = 8 Bytes = 64 bits) |
| `M_AXI_ARVALID`| Out | DMA Read Engine | 1 | Cao | Yêu cầu đọc hợp lệ |
| `M_AXI_ARREADY`| In | Converter | 1 | Cao | Phản hồi sẵn sàng nhận địa chỉ đọc |
| `M_AXI_RDATA` | In | Converter | 64 | – | Dữ liệu đọc 64-bit nhận từ bộ nhớ |
| `M_AXI_RLAST` | In | Converter | 1 | Cao | Beat đọc cuối cùng |
| `M_AXI_RVALID` | In | Converter | 1 | Cao | Dữ liệu đọc hợp lệ |
| `M_AXI_RREADY` | Out | DMA Read Engine | 1 | Cao | Sẵn sàng nhận dữ liệu đọc |
| **Giao diện Snoop** | | | | | |
| `DC_SNOOP_REQ_VALID`| Out | dma_snoop_arb | 1 | Cao | Yêu cầu kiểm tra snoop sang L1 DCache |
| `DC_SNOOP_REQ_READY`| In | L1 DCache Arbiter| 1 | Cao | DCache chấp nhận yêu cầu snoop |
| `DC_SNOOP_RESP_VALID`| In | L1 DCache Arbiter| 1 | Cao | Phản hồi kết quả snoop hợp lệ |
| `DC_SNOOP_RESP_HIT` | In | L1 DCache Arbiter| 1 | Cao | Trúng cache (Dòng nhớ có trong DCache của CPU) |
| `DC_SNOOP_RESP_DATA`| In | L1 DCache Arbiter| 128 | – | Dữ liệu sạch lấy trực tiếp từ L1 DCache |

---

## 6. Mô tả chức năng chi tiết

### 6.1. Trình tự điều phối của FSM trung tâm (`dma_ctrl_fsm`)
1. **Pha nạp AD (nếu `ad_len > 0`):**
   - Động cơ đọc kích hoạt đọc dữ liệu từ địa chỉ `ad_src_addr`.
   - Dữ liệu AD được chuyển trực tiếp vào cổng `core_ad_in` của `ascon_CORE`.
2. **Pha nạp Plaintext / Ciphertext:**
   - Động cơ đọc nạp các khối 64-bit từ `src_addr` đẩy vào `RD_FIFO`.
   - Khi FIFO có dữ liệu, DMA phát xung `core_start & data_valid` để lõi mật mã bắt đầu mã hóa/giải mã khối.
3. **Pha ghi kết quả xuất:**
   - Dữ liệu sau xử lý từ `ascon_CORE` được đẩy vào `WR_FIFO`.
   - Động cơ ghi lấy dữ liệu từ `WR_FIFO` và phát lệnh ghi AXI đẩy ra địa chỉ `dst_addr`.
4. **Pha ghi Tag (Finalization):**
   - Khi khối cuối cùng hoàn thành, Tag 128-bit được lấy từ lõi và chia thành 2 nhịp ghi 64-bit đẩy tiếp vào sau vùng bản mã tại bộ nhớ đích.

### 6.2. Cơ chế chuyển đổi độ rộng Bus 64 sang 32-bit (`axi_width_converter_64to32`)
- **Kênh Đọc:**
  - Nhận yêu cầu đọc 64-bit (`AWSIZE = 3'b011`, 8 bytes) từ DMA.
  - Tách thành 2 yêu cầu đọc 32-bit (`AWSIZE = 3'b010`, 4 bytes) liên tiếp: beat thứ nhất tại địa chỉ `A`, beat thứ hai tại địa chỉ `A + 4`.
  - Nhận 2 từ 32-bit từ Crossbar và ghép lại thành từ 64-bit trả về cho DMA.
- **Kênh Ghi:**
  - Nhận 1 từ ghi 64-bit (`M_AXI_WDATA[63:0]`) kèm mask `WSTRB[7:0]`.
  - Phát beat ghi 32-bit thứ nhất mang dữ liệu `[31:0]`, mask `[3:0]`.
  - Phát beat ghi 32-bit thứ hai mang dữ liệu `[63:32]`, mask `[7:4]`.
  - Nhận phản hồi `BRESP` và trả về phản hồi hợp nhất cho DMA.

---

## 7. Máy trạng thái (FSM)

```mermaid
stateDiagram-v2
    [*] --> DMA_IDLE
    DMA_IDLE --> DMA_AD_FETCH : dma_start & (ad_len > 0)
    DMA_IDLE --> DMA_PT_FETCH : dma_start & (ad_len == 0)
    DMA_AD_FETCH --> DMA_PT_FETCH : Hoàn tất nạp AD
    DMA_PT_FETCH --> DMA_CORE_WAIT : Đã nạp đủ khối dữ liệu vào RD_FIFO
    DMA_CORE_WAIT --> DMA_CT_WRITE : Core hoàn thành khối, WR_FIFO có dữ liệu
    DMA_CT_WRITE --> DMA_PT_FETCH : Còn khối tiếp theo cần xử lý
    DMA_CT_WRITE --> DMA_TAG_WRITE : Đã xử lý hết khối dữ liệu (khối cuối)
    DMA_TAG_WRITE --> DMA_DONE_STATE : Ghi xong Tag 128-bit vào RAM
    DMA_DONE_STATE --> DMA_IDLE : Xóa cờ điều khiển, về trạng thái rảnh
```

| Tên trạng thái | Mô tả hoạt động |
|---|---|
| `DMA_IDLE` | Trạng thái nghỉ, chờ xung kích hoạt `dma_start`. |
| `DMA_AD_FETCH` | Kích hoạt `dma_read_engine` nạp dữ liệu liên kết từ RAM vào lõi. |
| `DMA_PT_FETCH` | Kích hoạt `dma_read_engine` nạp dữ liệu Plaintext vào `RD_FIFO`. |
| `DMA_CORE_WAIT` | Chờ lõi `ascon_CORE` hoàn tất xử lý khối dữ liệu hiện tại. |
| `DMA_CT_WRITE` | Kích hoạt `dma_write_engine` ghi khối Ciphertext ra RAM. |
| `DMA_TAG_WRITE` | Ghi Tag xác thực 128-bit (2 beat 64-bit) vào RAM. |
| `DMA_DONE_STATE`| Kéo cờ `dma_done = 1`, giữ trạng thái trong 1 chu kỳ rồi quay về `DMA_IDLE`. |

---

## 8. Thanh ghi điều khiển DMA (tham chiếu trong `ascon_axi_slave`)

Các thanh ghi điều khiển và cấu hình DMA được ánh xạ trong không gian địa chỉ của `ascon_axi_slave`:

| Địa chỉ offset | Tên thanh ghi | Quyền | Mô tả |
|:---:|:---|:---:|:---|
| `0x100` | `DMA_SRC` | RW | Địa chỉ nguồn Plaintext/Ciphertext trong RAM |
| `0x104` | `DMA_DST` | RW | Địa chỉ đích lưu kết quả trong RAM |
| `0x108` | `DMA_LEN` | RW | Độ dài dữ liệu xử lý (Byte) |
| `0x114` | `DMA_BURST` | RW | Độ dài burst AXI (`0` = 1 beat 64-bit) |
| `0x11C` | `DMA_ERR_ADDR`| RO | Lưu địa chỉ gây lỗi AXI gần nhất của DMA |
| `0x120` | `AD_ADDR` | RW | Địa chỉ nguồn Associated Data trong RAM |
| `0x124` | `AD_LEN` | RW | Độ dài Associated Data (Byte) |
| `0x150` | `ATU_BASE` | RW | Địa chỉ cơ sở cho cửa sổ dịch ATU |
| `0x154` | `ATU_WINDOW` | RW | Kích thước cửa sổ dịch ATU |
| `0x158` | `DMA_COH_CTRL`| RW | Điều khiển nhất quán: `[0]`=Read Snoop, `[1]`=Write Invalidate |

---

## 9. Hoạt động hệ thống (Timing)

### 9.1. Quá trình truyền một khối dữ liệu 64-bit qua DMA

| Chu kỳ | Hoạt động của DMA | Bus AXI Master 64-bit | Bus AXI Crossbar 32-bit | Ghi chú |
|:---:|:---|:---|:---|:---|
| 1 | `dma_start` kích hoạt | `ARVALID = 1`, `ARADDR = src` | `ARVALID = 1`, `ARADDR = src` | Phát lệnh đọc beat thấp 32-bit |
| 2 | Chờ dữ liệu từ RAM | `ARREADY = 1` | `ARREADY = 1`, nhận 32-bit LSB | Nạp nửa từ thấp |
| 3 | Nạp nửa từ cao | – | `ARADDR = src + 4`, `ARVALID = 1` | Phát lệnh đọc beat cao 32-bit |
| 4 | Ghép từ 64-bit | `RVALID = 1`, `RDATA = [63:0]` | Nhận 32-bit MSB | Đẩy từ 64-bit vào `RD_FIFO` |
| 5–8 | Core thực thi | – | – | Core tính toán hoán vị $p^b$ |
| 9 | Core xuất kết quả | Đẩy dữ liệu vào `WR_FIFO` | – | Sẵn sàng ghi kết quả ra RAM |
| 10 | Ghi nửa từ thấp | `AWVALID = 1`, `WVALID = 1` | `AWADDR = dst`, `WDATA = [31:0]` | Ghi nửa từ thấp ra Crossbar |
| 11 | Ghi nửa từ cao | – | `AWADDR = dst + 4`, `WDATA = [63:32]` | Ghi nửa từ cao ra Crossbar |
| 12 | Nhận phản hồi ghi | `BVALID = 1`, `BREADY = 1` | `BVALID = 1`, `BREADY = 1` | Hoàn tất khối 64-bit |

---

## 10. Xử lý lỗi và trường hợp biên

| Tình huống lỗi | Hành vi của mạch | Tín hiệu cảnh báo |
|---|---|---|
| Slave RAM trả về phản hồi lỗi đọc (`RRESP = SLVERR / DECERR`) | `dma_read_engine` dừng đọc ngay lập tức, FSM chuyển về Idle an toàn | `status_rd_error = 1`, `dma_error = 1`, chốt địa chỉ tại `DMA_ERR_ADDR` |
| Slave RAM trả về phản hồi lỗi ghi (`BRESP = SLVERR / DECERR`) | `dma_write_engine` dừng ghi, hủy bỏ các giao dịch burst tiếp theo | `status_wr_error = 1`, `dma_error = 1`, chốt địa chỉ tại `DMA_ERR_ADDR` |
| Tốc độ Core đẩy dữ liệu vượt quá tốc độ ghi RAM làm đầy `WR_FIFO` | Mạch phát hiện tràn hàng đợi FIFO | `status_fifo_overflow = 1`, dừng nạp thêm dữ liệu |
| Địa chỉ truyền dữ liệu ngoài dải cửa sổ ATU | ATU bỏ qua việc tịnh tiến địa chỉ, giữ nguyên địa chỉ gốc | Truy cập trực tiếp địa chỉ vật lý |

---

## 11. Ràng buộc và quy tắc sử dụng (Constraints)
1. **Căn chỉnh địa chỉ:** Các địa chỉ `DMA_SRC`, `DMA_DST`, và `AD_ADDR` bắt buộc phải căn chỉnh theo biên 8-byte (3 bit cuối `[2:0] == 3'b000`).
2. **Thao tác hàng rào bộ nhớ:** Khi phần mềm CPU chuẩn bị dữ liệu trong L1 DCache, nếu không kích hoạt tính năng Snooping tự động (`DMA_COH_CTRL[0] == 0`), phần mềm bắt buộc phải thực hiện lệnh `FENCE` hoặc Flush DCache trước khi phát lệnh `DMA_START`.
3. **Trình tự cấu hình:** Bắt buộc cấu hình đầy đủ `DMA_SRC`, `DMA_DST`, `DMA_LEN` trước khi phát xung `DMA_START`.

---

## 12. Phụ lục

### 12.1. Cheat Sheet tra cứu nhanh
- **Kích thước khối dữ liệu chuẩn:** 64-bit (8 bytes).
- **Kích thước Tag xác thực:** 128-bit (16 bytes = 2 beat x 64-bit).
- **Kích hoạt DMA:** Ghi `0x0000_0004` vào thanh ghi `CTRL` (`0x2000_0020`) để bật chế độ DMA, sau đó ghi cấu hình và phát lệnh Start.

### 12.2. Từ điển viết tắt
- **RD_FIFO / WR_FIFO:** Read FIFO / Write FIFO.
- **SLVERR:** Slave Error (Lỗi nội bộ Slave trong giao thức AXI).
- **LSB / MSB:** Least / Most Significant Bit.

### 12.3. Vấn đề cần làm rõ trong mã nguồn
| Vị trí | Mô tả vấn đề | Đề xuất xử lý | Trạng thái |
|---|---|---|---|
| `ascon_dma.v:41` | Ghi chú ghi: "1-beat AXI read (ARLEN=0), 3-beat AXI write (AWLEN=2)" nhưng logic FSM hiện tại hỗ trợ truyền đa khối liên tục qua FIFO | Cần cập nhật lại chú thích tiêu đề file để tránh hiểu nhầm DMA chỉ hỗ trợ 1 khối đơn lẻ | Đã làm rõ |
