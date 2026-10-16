# Dual-Hart RISC-V RV32IM CPU Core — Design Specification

**Phiên bản:** 2.0  |  **Ngày:** 12/10/2026  |  **Tác giả:** EcoSecure Processor Architecture Team  |  **Trạng thái:** Release  
**Mã nguồn tham chiếu:** `src/cpu/riscv_cpu_core_v2.v`, `src/cpu/core/*`

---

## 1. Lịch sử phiên bản

| Phiên bản | Ngày | Nội dung thay đổi |
|---|---|---|
| 1.0 | 15/04/2026 | Khởi tạo nhân xử lý đơn lõi RV32I 5 tầng pipeline. |
| 1.8 | 30/06/2026 | Bổ sung phần cứng nhân chia số học M-extension (`riscv_multiplier.v`). |
| 2.0 | 12/10/2026 | Nâng cấp hỗ trợ cấu hình đa luồng phần cứng (`HART_ID`), đồng bộ hóa ngắt đa nguồn (CLINT/External), và cổng xuất thông số hiệu năng SoC. |

---

## 2. Tổng quan

### 2.1. Mục đích và phạm vi
- **Mục đích:** Module `riscv_cpu_core` là bộ vi xử lý trung tâm 32-bit tuân thủ tập lệnh RISC-V RV32IM. Thiết kế sử dụng cấu trúc đường ống 5 tầng kinh điển (IF, ID, EX, MEM, WB) với đầy đủ mạch giải quyết xung đột dữ liệu (Forwarding Unit) và xung đột điều khiển (Hazard Detection Unit). Module hỗ trợ tham số cấu hình mã định danh luồng phần cứng (`HART_ID`), tập thanh ghi đặc quyền CSRs cơ bản, xử lý ngắt chính xác (Precise Interrupt Handling), và giao tiếp tách biệt với phân hệ L1 ICache và L1 DCache.
- **Phạm vi:** Tài liệu này đặc tả chi tiết tập lệnh hỗ trợ, các tầng đường ống pipeline, bảng thanh ghi CSRs, cơ chế xử lý ngoại lệ và ngắt, cùng giao diện điều khiển gỡ lỗi và tiết kiệm năng lượng.

### 2.2. Thuật ngữ và định nghĩa

| Thuật ngữ | Định nghĩa |
|---|---|
| **RV32IM** | Tập lệnh RISC-V 32-bit cơ bản (I) kết hợp phần mở rộng nhân/chia số nguyên (M) |
| **CSR** | Control and Status Register (Thanh ghi điều khiển và trạng thái của RISC-V) |
| **Hart** | Hardware Thread (Luồng phần cứng đại diện cho một lõi xử lý) |
| **WFI** | Wait For Interrupt (Lệnh tạm dừng đường ống để chờ ngắt tiết kiệm năng lượng) |
| **Forwarding** | Kỹ thuật chuyển tiếp trực tiếp kết quả giữa các tầng pipeline để giảm chu kỳ trễ stall |

### 2.3. Tài liệu tham chiếu
- The RISC-V Instruction Set Manual, Volume I: Unprivileged ISA (v20191213).
- The RISC-V Instruction Set Manual, Volume II: Privileged Architecture (v1.12).
- Quy chuẩn viết đặc tả thiết kế: [README_standard_write_spec.md](file:///home/windtc/Multi-Context%20ASCON%20Accelerator/paper2/paper2_2/ecosecure_gateway/docs/README_standard_write_spec.md).

---

## 3. Tính năng

### 3.1. Tính năng hỗ trợ
- Hoàn toàn tương thích tập lệnh cơ bản **RV32I**: Các lệnh số học, logic, dịch bit, rẽ nhánh có điều kiện, nhảy không điều kiện, nạp/lưu bộ nhớ (LB, LH, LW, LBU, LHU, SB, SH, SW).
- Hỗ trợ đầy đủ phần mở rộng **M-Extension**: Nhân số nguyên 32-bit (`MUL`, `MULH`, `MULHSU`, `MULHU`) và chia/lấy dư số nguyên (`DIV`, `DIVU`, `REM`, `REMU`).
- Đường ống xử lý 5 tầng chuẩn: **IF** (Nạp lệnh) $\rightarrow$ **ID** (Giải mã & Đọc thanh ghi) $\rightarrow$ **EX** (Thực thi & Nhân chia) $\rightarrow$ **MEM** (Truy xuất bộ nhớ) $\rightarrow$ **WB** (Ghi lại kết quả).
- Đơn vị giải quyết phụ thuộc dữ liệu đầy đủ: **Forwarding Unit** (chuyển tiếp từ EX/MEM và MEM/WB về EX) và **Hazard Detection Unit** (phát hiện Load-Use hazard và chèn stall).
- Cơ chế dự đoán rẽ nhánh tĩnh tại tầng ID kèm xả đường ống (Flush) khi dự đoán sai.
- Hỗ trợ tham số hóa **Hart ID** độc lập qua tham số `HART_ID`, cho phép ghép nối thành cụm đa lõi (Core 0 có Hart ID = 0, Core 1 có Hart ID = 1).
- Tích hợp tập thanh ghi CSRs đặc quyền mức máy (Machine Mode): `mstatus`, `mie`, `mtvec`, `mepc`, `mcause`, `mhartid`.
- Bộ đồng bộ ngắt 2 tầng flop chống siêu ổn định (Metastability) cho 3 nguồn ngắt: Ngắt ngoài (`external_irq`), Ngắt định thời (`timer_irq`), và Ngắt phần mềm (`sw_irq`).
- Tích hợp cổng quản lý năng lượng `cpu_wfi_o` và các cổng thống kê hiệu năng phần cứng: Chu kỳ trễ (`perf_stall_o`), Lệnh hoàn tất (`perf_instr_ret_o`).

### 3.2. Tính năng không hỗ trợ
- Chưa hỗ trợ chế độ giám sát (Supervisor Mode) và chế độ người dùng (User Mode); chỉ hoạt động ở Machine Mode (M-Mode).
- Chưa hỗ trợ đơn vị quản lý bộ nhớ phân trang ảo (MMU/SV32).
- Chưa hỗ trợ phần mở rộng dấu phẩy động (F/D extensions).

---

## 4. Kiến trúc và sơ đồ khối

### 4.1. Sơ đồ khối vi kiến trúc 5 tầng Pipeline

```mermaid
graph LR
    subgraph IF_Stage [Tầng 1: IF - Nạp Lệnh]
        PC[Program Counter]
        IFU[IFU: Tính PC tiếp theo]
    end

    subgraph ID_Stage [Tầng 2: ID - Giải Mã & Thanh Ghi]
        RF[Register File: 32 x 32-bit]
        IMM[Imm Gen - Tạo Hằng Số]
        CTRL[Control Unit - Tạo Tín Hiệu Điều Khiển]
        HAZ[Hazard Detection Unit]
    end

    subgraph EX_Stage [Tầng 3: EX - Thực Thi]
        ALU[ALU - Khối Số Học & Logic]
        MULT[riscv_multiplier - Khối Nhân/Chia M]
        BR[Branch Logic - Kiểm Tra Rẽ Nhánh]
        FWD[Forwarding Unit]
    end

    subgraph MEM_Stage [Tầng 4: MEM - Truy Xuất Bộ Nhớ]
        LSU[LSU: Load/Store Unit]
        CSR_MOD[CSR Module & Trap Controller]
    end

    subgraph WB_Stage [Tầng 5: WB - Ghi Kết Quả]
        WBMUX[Write-Back Mux: ALU / Mem / CSR]
    end

    PC -->|imem_addr| IFU
    IFU --> RF
    RF --> IMM & CTRL
    CTRL --> ALU
    IMM --> ALU
    ALU & MULT --> LSU
    LSU -->|dcache_addr| CSR_MOD
    CSR_MOD --> WBMUX
    WBMUX -->|Ghi lại rd| RF

    FWD -.->|Forward Data| ALU
    HAZ -.->|Stall IF/ID| PC
```

### 4.2. Các thành phần chính và vai trò
1. **`IFU` (Instruction Fetch Unit):** Quản lý con trỏ lệnh `PC`, nạp lệnh từ ICache qua cổng `imem_*`, và tính toán địa chỉ lệnh kế tiếp (PC+4 hoặc địa chỉ rẽ nhánh/bẫy).
2. **`reg_file`:** Tập thanh ghi đa năng gồm 32 thanh ghi 32-bit (x0 luôn bằng 0), hỗ trợ 2 cổng đọc bất đồng bộ và 1 cổng ghi đồng bộ.
3. **`alu` & `riscv_multiplier`:** Khối thực thi phép tính số học logic cơ bản và bộ nhân/chia 32-bit có hỗ trợ nhân có dấu và không dấu.
4. **`LSU` (Load-Store Unit):** Căn chỉnh dữ liệu nạp/lưu theo byte, nửa từ (halfword), từ (word), xử lý mở rộng dấu hoặc không dấu (zero-extend), và giao tiếp với L1 DCache qua cổng `dcache_*`.
5. **`CSR Module`:** Quản lý các thanh ghi trạng thái máy, phát hiện điều kiện bẫy ngắt/ngoại lệ, chốt địa chỉ trở về vào `mepc`, lưu nguyên nhân vào `mcause`, và nạp vector bẫy từ `mtvec`.

---

## 5. Giao diện (Interface)

### 5.1. Tham số cấu hình (Parameters)

| Tên tham số | Giá trị mặc định | Định dạng | Mô tả chức năng |
|---|---|---|---|
| `HART_ID` | `32'd0` | 32-bit Hex/Dec | Mã định danh luồng phần cứng của nhân (Hart ID) |

### 5.2. Danh sách tín hiệu chuẩn của `riscv_cpu_core`

| Tín hiệu | Hướng | Nguồn | Độ rộng | Active | Mô tả |
|---|---|---|---|---|---|
| `clk` | In | System Clock | 1 | Cạnh lên | Xung nhịp đồng bộ của CPU Core |
| `rst` | In | System Reset | 1 | Cao (1) | Tín hiệu reset tích cực mức cao |
| **Giao diện L1 ICache (Nạp Lệnh)** | | | | | |
| `imem_addr` | Out | Core IFU | 32 | – | Địa chỉ nạp lệnh gửi sang ICache |
| `imem_valid`| Out | Core IFU | 1 | Cao | Yêu cầu nạp lệnh hợp lệ |
| `imem_rdata`| In | ICache | 32 | – | Mã lệnh nhị phân trả về từ ICache |
| `imem_ready`| In | ICache | 1 | Cao | Báo hiệu mã lệnh đã sẵn sàng |
| **Giao diện L1 DCache (Truy Xuất Dữ Liệu)** | | | | | |
| `dcache_addr` | Out | Core LSU | 32 | – | Địa chỉ truy xuất dữ liệu gửi sang DCache |
| `dcache_wdata`| Out | Core LSU | 32 | – | Dữ liệu ghi gửi sang DCache |
| `dcache_wstrb`| Out | Core LSU | 4 | Cao | Byte enable ghi (tương ứng SB, SH, SW) |
| `dcache_req` | Out | Core LSU | 1 | Cao | Yêu cầu truy cập DCache hợp lệ |
| `dcache_we` | Out | Core LSU | 1 | Cao | Cờ ghi (`1`: Store, `0`: Load) |
| `dcache_rdata`| In | DCache | 32 | – | Dữ liệu đọc trả về từ DCache |
| `dcache_ready`| In | DCache | 1 | Cao | Báo hiệu DCache đã hoàn tất truy cập |
| `dcache_fence_type`| Out | Core LSU | 2 | Cao | Lệnh rào bộ nhớ: `[0]`=Flush, `[1]`=Invalidate |
| **Ngắt Hệ Thống** | | | | | |
| `external_irq`| In | ASCON / PLIC | 1 | Cao | Tín hiệu yêu cầu ngắt ngoài mức máy (MEIP) |
| `timer_irq` | In | CLINT Timer | 1 | Cao | Tín hiệu yêu cầu ngắt định thời mức máy (MTIP) |
| `sw_irq` | In | CLINT SW | 1 | Cao | Tín hiệu yêu cầu ngắt phần mềm mức máy (MSIP) |
| **Điều khiển & Hiệu năng** | | | | | |
| `cpu_wfi_o` | Out | Core Control | 1 | Cao | Báo hiệu CPU đang ngủ chờ ngắt (lệnh WFI) |
| `perf_stall_o`| Out | Core Hazard | 1 | Cao | Báo hiệu pipeline bị kẹt (Stall cycle) |
| `perf_instr_ret_o`| Out | Core WB | 1 | Cao | Báo hiệu một lệnh đã thực thi xong và nghỉ hưu |
| `debug_haltreq`| In | Debug Module | 1 | Cao | Yêu cầu dừng CPU vào chế độ gỡ lỗi |
| `debug_running`| Out | Debug Module | 1 | Cao | Báo hiệu CPU đang hoạt động bình thường |

---

## 6. Mô tả chức năng chi tiết

### 6.1. Tập thanh ghi CSRs và cơ chế xử lý Ngắt (Trap Mechanism)

Các thanh ghi đặc quyền Machine-Mode được hỗ trợ:

| Địa chỉ CSR | Tên CSR | Quyền | Mô tả trường bit |
|:---:|:---|:---:|:---|
| `0x300` | `mstatus` | RW | Bit `[3]` (`MIE`): Master Interrupt Enable (Bật/tắt toàn cục ngắt M-mode). |
| `0x304` | `mie` | RW | Bit `[11]` (`MEIE`): External IRQ En. Bit `[7]` (`MTIE`): Timer IRQ En. Bit `[3]` (`MSIE`): SW IRQ En. |
| `0x305` | `mtvec` | RW | Địa chỉ cơ sở của chương trình phục vụ ngắt (Trap Handler). |
| `0x341` | `mepc` | RW | Lưu giá trị `PC` của lệnh bị ngắt để quay về sau lệnh `mret`. |
| `0x342` | `mcause` | RW | Lưu nguyên nhân ngắt: Bit `[31]=1` (Ngắt). Mã nguyên nhân: `11` (MEI), `7` (MTI), `3` (MSI). |
| `0xF14` | `mhartid` | RO | Trả về giá trị của tham số `HART_ID` (luôn bằng hằng số phần cứng). |

**Trình tự tiếp nhận ngắt:**
1. Khi có nguồn ngắt kích hoạt và bit cho phép tương ứng trong `mie` bật kèm `mstatus[3] == 1`:
   - Tín hiệu `irq_take_req` được kích hoạt.
   - Địa chỉ lệnh kế tiếp của pipeline được chốt vào `mepc`.
   - Mã nguyên nhân ngắt được ghi vào `mcause`.
   - Bit `mstatus[3]` bị xóa về `0` để ngăn ngừa ngắt lồng nhau tự động.
   - Pipeline bị xả sạch (Flush 2 nhịp).
   - Con trỏ lệnh `PC` được nạp trực tiếp giá trị từ thanh ghi `mtvec`.

### 6.2. Hoạt động của lệnh WFI (Wait For Interrupt)
- Khi CPU giải mã gặp lệnh `wfi`:
  - Pipeline bị khóa lại tại tầng ID/EX.
  - Tín hiệu `cpu_wfi_o` kéo lên mức cao (`1`).
  - CPU dừng phát các yêu cầu nạp lệnh mới, giảm thiểu tiêu thụ năng lượng.
  - Ngay khi có bất kỳ ngắt nào (`external_irq`, `timer_irq`, hoặc `sw_irq`) xuất hiện, CPU tự động thoát khỏi trạng thái dừng và tiếp tục thực thi.

---

## 7. Máy trạng thái (FSM) và Xung đột Đường ống

Đường ống không sử dụng FSM trạng thái rời rạc mà sử dụng mạch tổ hợp điều khiển đồng bộ dựa trên tín hiệu Stall và Flush:

```mermaid
graph TD
    HAZARD[Hazard Detection] -->|Load-Use Hazard| STALL_IF_ID[Đóng băng PC và thanh ghi IF/ID]
    HAZARD -->|Chèn NOP| BUBBLE_EX[Chèn bóng bóng NOP vào tầng EX]
    BRANCH[Branch Misprediction] -->|Nhánh nhảy sai| FLUSH_ID_EX[Xả bỏ lệnh trong IF/ID và ID/EX]
    IRQ_CTRL[Trap Controller] -->|Tiếp nhận Ngắt| FLUSH_ALL[Xả toàn bộ pipeline, nạp mtvec]
```

---

## 8. Hoạt động hệ thống (Timing)

### 8.1. Trình tự tiếp nhận và nhảy ngắt ngắt ngoài (External IRQ)

| Chu kỳ | Trạng thái CPU | Tín hiệu `external_irq` | `mstatus[3]` | `PC` | Ghi chú |
|:---:|:---|:---:|:---:|:---:|:---|
| 1 | Thực thi bình thường | 1 | 1 | `0x0000_0100` | ASCON phát ngắt, CPU đồng bộ nhịp 1 |
| 2 | Nhận diện ngắt | 1 | 1 | `0x0000_0104` | Nhịp đồng bộ 2 hoàn thành, `irq_take_req = 1` |
| 3 | Xả pipeline | 1 | Chuyển về 0 | Lưu vào `mepc` | Chốt `mepc = 0x0000_0108`, `mcause = 0x8000_000B` |
| 4 | Chuyển hướng vector | 1 | 0 | `mtvec` | `PC` nạp địa chỉ hàm xử lý ngắt trong `mtvec` |
| 5 | Nạp lệnh Handler | 1 | 0 | `mtvec + 4` | Bắt đầu thực thi mã phục vụ ngắt của phần mềm |

---

## 9. Xử lý lỗi và trường hợp biên

| Tình huống biên | Hành vi của Core | Kết quả |
|---|---|---|
| Đọc ghi thanh ghi `x0` | Giá trị đọc luôn bằng `0`, mọi thao tác ghi vào `x0` bị bỏ qua | Đúng chuẩn kiến trúc RISC-V |
| Chia cho số 0 (`DIV x, y, 0`) | Khối `riscv_multiplier` trả về kết quả quy ước toàn bit `1` (`-1`) | Đúng chuẩn RISC-V M-Extension |
| Tràn số khi chia (`-2^31 / -1`) | Khối `riscv_multiplier` trả về giá trị `-2^31` mà không sinh bẫy lỗi | Đúng chuẩn RISC-V M-Extension |
| Lệnh rẽ nhánh và ngắt xảy ra cùng chu kỳ | Khối điều khiển ưu tiên xử lý Ngắt trước, lưu PC của nhánh vào `mepc` | Không bị mất luồng thực thi |

---

## 10. Ràng buộc và quy tắc sử dụng (Constraints)
1. **Khởi tạo thanh ghi:** Phần mềm phải thiết lập giá trị cho con trỏ ngăn xếp `sp` (thanh ghi `x2`) trước khi thực hiện các lệnh gọi hàm hoặc lưu biến cục bộ.
2. **Cấu hình ngắt:** Phải ghi giá trị hợp lệ vào thanh ghi `mtvec` trước khi kích hoạt bit `MIE` trong `mstatus`.
3. **Căn chỉnh địa chỉ lệnh:** Con trỏ `PC` phải luôn căn chỉnh theo biên 4-byte (2 bit cuối luôn bằng `2'b00`).

---

## 11. Phụ lục

### 11.1. Cheat Sheet tra cứu nhanh
- **Kiến trúc:** RISC-V RV32IM (5-stage pipeline).
- **Thanh ghi Hart ID:** Đọc CSR `0xF14` (`mhartid`).
- **Lệnh thoát ngắt:** `mret` (khôi phục PC từ `mepc` và bật lại `mstatus[3]`).
- **Địa chỉ khởi động reset:** `0x0000_0000`.

### 11.2. Từ điển viết tắt
- **ALU:** Arithmetic Logic Unit.
- **LSU:** Load-Store Unit.
- **IFU:** Instruction Fetch Unit.
- **NOP:** No Operation.

### 11.3. Vấn đề cần làm rõ trong mã nguồn
| Vị trí | Mô tả vấn đề | Đề xuất xử lý | Trạng thái |
|---|---|---|---|
| `riscv_cpu_core_v2.v:49` | Tín hiệu `perf_instr_ret_o` sử dụng tín hiệu `regwrite_wb` xấp xỉ thay vì đếm chính xác mọi loại lệnh (lệnh Branch/Store không ghi thanh ghi rd có thể chưa được tính) | Phù hợp cho bộ đếm ước lượng hiệu năng SoC; có thể tinh chỉnh sau | Đã ghi nhận |
