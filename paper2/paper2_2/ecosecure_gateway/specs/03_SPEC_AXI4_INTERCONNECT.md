# AXI4 3M x 6S Crossbar & Interconnect Matrix — Design Specification

**Phiên bản:** 1.0  |  **Ngày:** 12/10/2026  |  **Tác giả:** EcoSecure Gateway Interconnect Team  |  **Trạng thái:** Release  
**Mã nguồn tham chiếu:** `src/interconnect/axi4_crossbar_3m6s.v`, `src/interconnect/axi4_addr_decoder_3m6s.v`, `src/interconnect/axi4_master_mux_2m.v`, `src/interconnect/axi4_master_mux_3m.v`, `src/interconnect/axi4_decerr_slave.v`

---

## 1. Lịch sử phiên bản

| Phiên bản | Ngày | Nội dung thay đổi |
|---|---|---|
| 1.0 | 12/10/2026 | Khởi tạo tài liệu đặc tả chuẩn ma trận kết nối AXI4 Crossbar 3 Masters x 6 Slaves và các bộ phân xử Round-Robin. |

---

## 2. Tổng quan

### 2.1. Mục đích và phạm vi
- **Mục đích:** Module `axi4_crossbar_3m6s` là trung tâm chuyển mạch bus AXI4 của toàn bộ hệ thống SoC EcoSecure Gateway. Module kết nối 3 Master hiệu năng cao (M0: ICache, M1: DCache, M2: ASCON DMA) với 6 Slave ngoại vi và bộ nhớ (S0: IMEM, S1: DMEM, S2: ASCON IP, S3: SoC Control, S4: CLINT, S5: UART). Đi kèm là các bộ ghép kênh phân xử `axi4_master_mux_2m` (dành cho cụm 2 lõi CPU) và `axi4_master_mux_3m` (dành cho từng cổng Slave).
- **Phạm vi:** Tài liệu này mô tả chi tiết logic giải mã địa chỉ, thuật toán phân xử công bằng Round-Robin cho kênh đọc và kênh ghi, sơ đồ đấu nối bus, và cơ chế bắt lỗi giải mã qua Slave phụ DECERR.

### 2.2. Thuật ngữ và định nghĩa

| Thuật ngữ | Định nghĩa |
|---|---|
| **Crossbar** | Ma trận chuyển mạch đa điểm cho phép nhiều Master truy cập đồng thời nhiều Slave khác nhau |
| **Arbiter** | Khối phân xử quyền truy cập bus khi nhiều Master cùng yêu cầu một Slave |
| **Round-Robin** | Thuật toán phân xử luân phiên vòng tròn công bằng, không gây nghẽn đói tài nguyên |
| **DECERR** | Decode Error (Mã phản hồi lỗi AXI khi truy cập vùng nhớ không tồn tại) |

### 2.3. Tài liệu tham chiếu
- ARM AMBA® AXI and ACE Protocol Specification (ARM IHI 0022E).
- Quy chuẩn viết tài liệu kỹ thuật phần cứng: [README_standard_write_spec.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/docs/README_standard_write_spec.md).

---

## 3. Tính năng

### 3.1. Tính năng hỗ trợ
- Hỗ trợ đầy đủ 5 kênh độc lập của chuẩn AXI4-Full: Read Address (AR), Read Data (R), Write Address (AW), Write Data (W), và Write Response (B).
- Kiến trúc chuyển mạch điểm-điểm (Point-to-Point Crossbar) cho phép các giao dịch không xung đột cổng đích diễn ra song song hoàn toàn (Non-blocking).
- Hỗ trợ phân xử độc lập cho kênh Đọc và kênh Ghi tại mỗi cổng Slave thông qua `axi4_master_mux_3m`.
- Thuật toán phân xử **Round-Robin công bằng (Fair Round-Robin)**: Đảm bảo không Master nào bị chiếm quyền liên tục (Starvation-free).
- Tích hợp bộ giải mã địa chỉ tĩnh song song `axi4_addr_decoder_3m6s` cho cả 3 Master.
- Tự động bắt và xử lý các truy cập địa chỉ ngoài dải thông qua bộ xử lý lỗi `axi4_decerr_slave`: Tự động hoàn tất handshake và trả về mã lỗi `DECERR = 2'b11`.
- Hỗ trợ truyền burst kích thước bất kỳ (INCR, FIXED, WRAP).

### 3.2. Tính năng không hỗ trợ
- Không hỗ trợ định tuyến lại ID (ID Remapping); các Master phải sử dụng dải ID trong phạm vi tham số `ID_WIDTH`.
- Không hỗ trợ thay đổi cấu hình dải địa chỉ động trong lúc chạy (Base address và Mask là các hằng số parameter phần cứng).

---

## 4. Kiến trúc và sơ đồ khối

### 4.1. Sơ đồ khối ma trận chuyển mạch

```mermaid
graph TD
    subgraph Masters [3 Cổng Master Đầu Vào]
        M0[M0: L1 ICache Subsystem]
        M1[M1: L1 DCache Subsystem]
        M2[M2: ASCON DMA Subsystem]
    end

    subgraph Crossbar_Core [axi4_crossbar_3m6s]
        DEC0[Addr Decoder M0]
        DEC1[Addr Decoder M1]
        DEC2[Addr Decoder M2]
        
        MUX_S0[Mux 3M -> S0: IMEM]
        MUX_S1[Mux 3M -> S1: DMEM]
        MUX_S2[Mux 3M -> S2: ASCON IP]
        MUX_S3[Mux 3M -> S3: SoC Ctrl]
        MUX_S4[Mux 3M -> S4: CLINT]
        MUX_S5[Mux 3M -> S5: UART]
        DECERR[axi4_decerr_slave]
    end

    subgraph Slaves [6 Cổng Slave Ngoại Vi & Bộ Nhớ]
        S0[S0: IMEM - 64 KB @ 0x0000_0000]
        S1[S1: DMEM - 64 KB @ 0x1000_0000]
        S2[S2: ASCON IP - 4 KB @ 0x2000_0000]
        S3[S3: SoC Ctrl - 4 KB @ 0x3000_0000]
        S4[S4: CLINT - 64 KB @ 0x4000_0000]
        S5[S5: UART - 4 KB @ 0x5000_0000]
    end

    M0 --> DEC0
    M1 --> DEC1
    M2 --> DEC2

    DEC0 & DEC1 & DEC2 --> MUX_S0 --> S0
    DEC0 & DEC1 & DEC2 --> MUX_S1 --> S1
    DEC0 & DEC1 & DEC2 --> MUX_S2 --> S2
    DEC0 & DEC1 & DEC2 --> MUX_S3 --> S3
    DEC0 & DEC1 & DEC2 --> MUX_S4 --> S4
    DEC0 & DEC1 & DEC2 --> MUX_S5 --> S5
    DEC0 & DEC1 & DEC2 --> DECERR
```

### 4.2. Các thành phần chính và vai trò
1. **`axi4_addr_decoder_3m6s`:** So sánh địa chỉ yêu cầu (`ARADDR` / `AWADDR`) với Base và Mask của từng Slave, tạo ra tín hiệu chọn one-hot (`sel_s0` đến `sel_s5`, và `sel_decerr`).
2. **`axi4_master_mux_3m`:** Bộ phân xử và ghép kênh 3 sang 1 đặt tại mỗi cổng Slave. Duy trì các biến cờ trạng thái `read_owner`, `write_owner`, và ưu tiên luân phiên `read_rr_prio`, `write_rr_prio`.
3. **`axi4_master_mux_2m`:** Bộ ghép kênh 2 sang 1 dùng để hợp nhất luồng cache của Core 0 và Core 1 thành một Master duy nhất trước khi đi vào Crossbar.
4. **`axi4_decerr_slave`:** Slave nội bộ giả lập phản hồi AXI khi có truy cập vào vùng địa chỉ không hợp lệ. Đảm bảo handshake hoàn thành và không làm treo bus của Master.

---

## 5. Giao diện (Interface)

### 5.1. Tham số cấu hình (Parameters)

| Tên tham số | Giá trị mặc định | Định dạng | Mô tả chức năng |
|---|---|---|---|
| `DATA_WIDTH` | `32` | Integer | Độ rộng bus dữ liệu AXI |
| `ADDR_WIDTH` | `32` | Integer | Độ rộng bus địa chỉ AXI |
| `ID_WIDTH` | `4` | Integer | Độ rộng trường Transaction ID |
| `STRB_WIDTH` | `DATA_WIDTH / 8` | Integer | Độ rộng tín hiệu byte enable (4-bit) |
| `S0_BASE` / `S0_MASK` | `32'h0000_0000` / `32'hFFFF_0000` | Hex | Vùng địa chỉ Slave S0 (IMEM, 64 KB) |
| `S1_BASE` / `S1_MASK` | `32'h1000_0000` / `32'hFFFF_0000` | Hex | Vùng địa chỉ Slave S1 (DMEM, 64 KB) |
| `S2_BASE` / `S2_MASK` | `32'h2000_0000` / `32'hFFFF_F000` | Hex | Vùng địa chỉ Slave S2 (ASCON IP, 4 KB) |
| `S3_BASE` / `S3_MASK` | `32'h3000_0000` / `32'hFFFF_F000` | Hex | Vùng địa chỉ Slave S3 (SoC Control, 4 KB) |
| `S4_BASE` / `S4_MASK` | `32'h4000_0000` / `32'hFFFF_0000` | Hex | Vùng địa chỉ Slave S4 (CLINT, 64 KB) |
| `S5_BASE` / `S5_MASK` | `32'h5000_0000` / `32'hFFFF_F000` | Hex | Vùng địa chỉ Slave S5 (UART, 4 KB) |

### 5.2. Danh sách tín hiệu chuẩn của `axi4_crossbar_3m6s`

Cấu trúc tín hiệu cho mỗi Master Port (`Mn_AXI_*` với $n \in \{0, 1, 2\}$):

| Nhóm tín hiệu | Tín hiệu | Hướng | Độ rộng | Mô tả |
|---|---|---|---|---|
| **Write Address (AW)** | `Mn_AXI_AWID` | In | 4 | Transaction ID ghi |
| | `Mn_AXI_AWADDR` | In | 32 | Địa chỉ ghi |
| | `Mn_AXI_AWLEN` | In | 8 | Độ dài burst ghi |
| | `Mn_AXI_AWSIZE` | In | 3 | Kích thước beat ghi |
| | `Mn_AXI_AWBURST`| In | 2 | Kiểu burst ghi |
| | `Mn_AXI_AWPROT` | In | 3 | Mức độ bảo vệ truy cập |
| | `Mn_AXI_AWVALID`| In | 1 | Địa chỉ ghi hợp lệ |
| | `Mn_AXI_AWREADY`| Out | 1 | Sẵn sàng nhận địa chỉ ghi |
| **Write Data (W)** | `Mn_AXI_WDATA` | In | 32 | Dữ liệu ghi |
| | `Mn_AXI_WSTRB` | In | 4 | Byte enable ghi |
| | `Mn_AXI_WLAST` | In | 1 | Beat ghi cuối cùng của burst |
| | `Mn_AXI_WVALID` | In | 1 | Dữ liệu ghi hợp lệ |
| | `Mn_AXI_WREADY` | Out | 1 | Sẵn sàng nhận dữ liệu ghi |
| **Write Response (B)**| `Mn_AXI_BID` | Out | 4 | Response ID ghi |
| | `Mn_AXI_BRESP` | Out | 2 | Trạng thái phản hồi ghi (OKAY, DECERR) |
| | `Mn_AXI_BVALID`| Out | 1 | Phản hồi ghi hợp lệ |
| | `Mn_AXI_BREADY`| In | 1 | Master sẵn sàng nhận phản hồi ghi |
| **Read Address (AR)** | `Mn_AXI_ARID` | In | 4 | Transaction ID đọc |
| | `Mn_AXI_ARADDR` | In | 32 | Địa chỉ đọc |
| | `Mn_AXI_ARLEN` | In | 8 | Độ dài burst đọc |
| | `Mn_AXI_ARSIZE` | In | 3 | Kích thước beat đọc |
| | `Mn_AXI_ARBURST`| In | 2 | Kiểu burst đọc |
| | `Mn_AXI_ARPROT` | In | 3 | Mức độ bảo vệ truy cập |
| | `Mn_AXI_ARVALID`| In | 1 | Địa chỉ đọc hợp lệ |
| | `Mn_AXI_ARREADY`| Out | 1 | Sẵn sàng nhận địa chỉ đọc |
| **Read Data (R)** | `Mn_AXI_RID` | Out | 4 | Transaction ID dữ liệu đọc |
| | `Mn_AXI_RDATA` | Out | 32 | Dữ liệu đọc trả về |
| | `Mn_AXI_RRESP` | Out | 2 | Trạng thái phản hồi đọc |
| | `Mn_AXI_RLAST` | Out | 1 | Beat đọc cuối cùng của burst |
| | `Mn_AXI_RVALID`| Out | 1 | Dữ liệu đọc hợp lệ |
| | `Mn_AXI_RREADY`| In | 1 | Master sẵn sàng nhận dữ liệu đọc |

*Lưu ý:* Cấu trúc các cổng Slave (`Sk_AXI_*` với $k \in \{0..5\}$) có chiều tín hiệu đối ứng ngược lại với Master (các cổng Out thành In, và In thành Out).

---

## 6. Mô tả chức năng chi tiết

### 6.1. Quy tắc giải mã địa chỉ (`axi4_addr_decoder_3m6s`)
Một yêu cầu địa chỉ `ADDR` được định tuyến đến Slave `Sk` khi và chỉ khi:
$$\text{Hit}_k = ((\text{ADDR} \ \& \ \text{S}k\_\text{MASK}) == \text{S}k\_\text{BASE})$$

Nếu không có Slave nào từ S0 đến S5 thỏa mãn điều kiện trên, tín hiệu `sel_decerr` được kích hoạt và yêu cầu được định tuyến đến `axi4_decerr_slave`.

### 6.2. Thuật toán phân xử Round-Robin trong `axi4_master_mux_3m`
Khối phân xử duy trì con trỏ ưu tiên `read_rr_prio` và `write_rr_prio` có giá trị từ `0` đến `2` (tương ứng M0, M1, M2).
- **Khi kênh đang rảnh (`active == 0`):**
  - Nếu Master tại con trỏ ưu tiên có yêu cầu hợp lệ (`VALID == 1`), Master đó được cấp quyền sở hữu (`owner = rr_prio`).
  - Nếu không, kiểm tra lần lượt các Master tiếp theo theo thứ tự vòng tròn modulo 3: $(prio + 1) \pmod 3$, $(prio + 2) \pmod 3$.
- **Khóa kênh trong suốt giao dịch (Atomic Transaction Lock):**
  - Kênh Đọc bị khóa cho `read_owner` từ khi `ARVALID & ARREADY` bắt tay thành công cho đến khi beat cuối cùng `RLAST & RVALID & RREADY` hoàn tất.
  - Kênh Ghi bị khóa cho `write_owner` từ khi `AWVALID & AWREADY` bắt tay thành công cho đến khi phản hồi `BVALID & BREADY` hoàn tất.
- **Cập nhật ưu tiên:** Ngay sau khi một giao dịch hoàn tất, con trỏ ưu tiên được cập nhật:
  $$\text{rr\_prio} \leftarrow (\text{owner} + 1) \pmod 3$$

---

## 7. Máy trạng thái (FSM) của bộ xử lý lỗi `axi4_decerr_slave`

```mermaid
stateDiagram-v2
    [*] --> DEC_IDLE
    DEC_IDLE --> DEC_RD_RESP : Có yêu cầu đọc không hợp lệ (ARVALID)
    DEC_IDLE --> DEC_WR_DRAIN : Có yêu cầu ghi không hợp lệ (AWVALID)
    
    DEC_RD_RESP --> DEC_IDLE : Trả về RRESP=2'b11 và RLAST=1
    
    DEC_WR_DRAIN --> DEC_WR_RESP : Đã xả hết các beat ghi WVALID (WLAST=1)
    DEC_WR_RESP --> DEC_IDLE : Trả về BRESP=2'b11 (DECERR)
```

1. **`DEC_IDLE`:** Chờ yêu cầu truy cập sai địa chỉ.
2. **`DEC_RD_RESP`:** Kéo `RVALID = 1`, `RRESP = 2'b11` (DECERR), `RLAST = 1` để kết thúc giao dịch đọc lỗi.
3. **`DEC_WR_DRAIN`:** Tiếp tục nhận và xả bỏ toàn bộ các beat dữ liệu ghi từ Master (`WREADY = 1`) cho đến khi gặp `WLAST = 1`.
4. **`DEC_WR_RESP`:** Trả về phản hồi `BVALID = 1`, `BRESP = 2'b11` (DECERR) và quay về `DEC_IDLE`.

---

## 8. Bản đồ địa chỉ định tuyến (Routing Map)

| Slave | Base Address | Mask | Kích thước | Các Master có quyền truy cập |
|:---:|:---:|:---:|:---:|:---|
| **S0 (IMEM)** | `0x0000_0000` | `0xFFFF_0000` | 64 KB | M0 (ICache), M1 (DCache - khi nạp code) |
| **S1 (DMEM)** | `0x1000_0000` | `0xFFFF_0000` | 64 KB | M0, M1 (DCache), M2 (ASCON DMA) |
| **S2 (ASCON)**| `0x2000_0000` | `0xFFFF_F000` | 4 KB | M1 (DCache CPU MMIO) |
| **S3 (SoC)** | `0x3000_0000` | `0xFFFF_F000` | 4 KB | M1 (DCache CPU MMIO) |
| **S4 (CLINT)**| `0x4000_0000` | `0xFFFF_0000` | 64 KB | M1 (DCache CPU MMIO) |
| **S5 (UART)** | `0x5000_0000` | `0xFFFF_F000` | 4 KB | M1 (DCache CPU MMIO) |

---

## 9. Hoạt động hệ thống (Timing Ví Dụ)

### 9.1. Kịch bản phân xử tranh chấp bus giữa M1 (DCache) và M2 (DMA) vào S1 (DMEM)

| Chu kỳ | Trạng thái kênh S1 | Yêu cầu M1 | Yêu cầu M2 | Phân xử cấp quyền | Ghi chú |
|:---:|:---|:---:|:---:|:---:|:---|
| 1 | Rảnh (`read_owner = None`, `prio = 0`) | `ARVALID = 1` | `ARVALID = 1` | Cấp quyền cho M1 | Do M1 có độ ưu tiên cao hơn M2 theo thứ tự prio |
| 2 | Kênh đọc bận phục vụ M1 | – | Đang chờ | Khóa kênh cho M1 | M2 bị giữ `ARREADY = 0` |
| 3 | Beat cuối của M1 hoàn thành (`RLAST=1`) | Xong | Đang chờ | Giải phóng kênh | Cập nhật `read_rr_prio = 2` |
| 4 | Kênh chuyển sang phục vụ M2 | Rảnh | `ARVALID = 1` | Cấp quyền cho M2 | M2 nhận `ARREADY = 1` ngay lập tức |
| 5 | Beat cuối của M2 hoàn thành | Rảnh | Xong | Giải phóng kênh | Cập nhật `read_rr_prio = 0` |

---

## 10. Xử lý lỗi và trường hợp biên

| Tình huống lỗi | Hành vi xử lý của Interconnect | Phản hồi nhận được |
|---|---|---|
| Master truy cập địa chỉ rỗng (ví dụ: `0x7000_0000`) | `axi4_addr_decoder` định tuyến sang `axi4_decerr_slave` | Nhận phản hồi `RRESP = 2'b11` hoặc `BRESP = 2'b11` (DECERR) |
| Master hủy yêu cầu khi chưa handshake | Vi phạm giao thức AXI (tín hiệu `VALID` không được hạ khi chưa có `READY`) | Mạch giữ nguyên trạng thái chờ đến khi handshake hoàn tất |
| Cả 3 Master cùng gửi lệnh ghi burst đồng thời | Mux phân xử cấp quyền tuần tự cho từng Master hoàn thành trọn vẹn burst | Dữ liệu không bị xáo trộn giữa các Master |

---

## 11. Ràng buộc và quy tắc sử dụng (Constraints)
1. **Ràng buộc khóa giao dịch:** Một khi quyền sở hữu kênh được cấp cho Master, Master đó bắt buộc phải duy trì giao dịch cho đến khi hoàn thành (`RLAST` hoặc `WLAST + BREADY`); không được ngắt quãng giữa chừng.
2. **Căn chỉnh địa chỉ:** Các Master phải đảm bảo địa chỉ không bị nhảy qua ranh giới 4 KB trong một giao dịch burst AXI.
3. **Mặt nạ địa chỉ:** Các vùng địa chỉ của Slave không được phép chồng lấn lên nhau (Overlapping address space).

---

## 12. Phụ lục

### 12.1. Cheat Sheet tra cứu nhanh
- **Số Master:** 3 (M0: ICache, M1: DCache, M2: ASCON DMA).
- **Số Slave:** 6 (S0: IMEM, S1: DMEM, S2: ASCON, S3: SoC Ctrl, S4: CLINT, S5: UART).
- **Mã phản hồi DECERR:** `2'b11`.
- **Mã phản hồi OKAY:** `2'b00`.

### 12.2. Từ điển viết tắt
- **AR:** Address Read channel.
- **AW:** Address Write channel.
- **B:** Write Response channel.
- **R:** Read Data channel.
- **W:** Write Data channel.

### 12.3. Vấn đề cần làm rõ trong mã nguồn
| Vị trí | Mô tả vấn đề | Đề xuất xử lý | Trạng thái |
|---|---|---|---|
| `axi4_master_mux_3m.v:156` | Biến `read_rr_prio` và `write_rr_prio` khởi tạo mặc định bằng `0` sau reset, ưu tiên Master 0 trước | Phù hợp thiết kế chuẩn, không cần thay đổi | Đã xác nhận |
