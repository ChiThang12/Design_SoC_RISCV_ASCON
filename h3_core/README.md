# `h3_core` — RTL Chuẩn hóa & Kiểm chứng Cơ bản (`h3_soc_top`)

`h3_core/` chứa mã nguồn Verilog chuẩn hóa (canonical RTL) của SoC **EcoSecure Gateway (`H3`)**. Đây là cây RTL duy nhất được dùng cho cả bản build **FPGA PYNQ-Z2** lẫn luồng **ASIC 45nm**.

---

## 1. Kiến trúc bên trong `h3_soc_top`

- **CPU:** 1 lõi **RV32IM 5-stage pipeline** (`IF / ID / EX / MEM / WB`), tích hợp L1 D-Cache 8 KB hỗ trợ **Selective DMA Snoop / Invalidate** (tham số `ENABLE_CPU1` được giữ để tương thích nhưng mặc định nối `0`).
- **Kết nối & Bộ nhớ:** Ma trận **AXI4-Full Crossbar (3 Masters × 6 Slaves — 32-bit)** nối tới **64 KB IMEM**, **64 KB DMEM**, **CLINT** (Timer/IRQ) và **UART 115200 8N1**.
- **Bộ tăng tốc bảo mật:** `ASCON_IP_TOP` 2 ngữ cảnh (CRF Bank 0/1 + `SNAPSHOT`), lõi Sponge 320-bit, **DMA 64-bit** kèm **8 KiB Auth-Stage SRAM** cho cơ chế giải mã **Fail-Closed**.
- **Quản lý Năng lượng & Đánh thức (`AON / WFI`):**
  - Đường `UART RX` xuất tín hiệu mức FIFO để đánh thức CPU khỏi `WFI` (tách biệt khỏi đường ngắt trap), tránh lỗi mất đánh thức (lost-wake race).
  - Trong chế độ `ECO`, firmware chỉ thực thi `WFI` khi `UART RX FIFO` rỗng, thức dậy ngay khi có khung gói tin, kích hoạt ASCON DMA rồi quay lại `WFI`. Trong chế độ `PERF`, CPU polling liên tục để làm mốc đối chứng.

---

## 2. Cấu trúc Thư mục

| Đường dẫn | Mô tả |
| :--- | :--- |
| `rtl/` | Toàn bộ mã nguồn RTL chuẩn hóa của SoC (`h3_soc_top.v`, `ascon_*.v`, `dma_*.v`, `h3_aon_clock_reset_ctrl.v`, `h3_auth_stage_sram.v`, ...) |
| `filelists/h3_core_rtl.f` | Danh sách file RTL chuẩn dùng chung cho mô phỏng, FPGA (`../h3_fpga/rtl/h3_pynq_z2_top.v`) và ASIC |
| `tb/` | Bộ testbench mức khối và mức hệ thống (CPU, `WFI`, Firmware UART/DMA, Power Manager, ASCON NIST, DMA, UART) |
| `scripts/` | Script chạy kiểm chứng tự động (`run_phase0_regression.sh`) |

---

## 3. Lệnh Kiểm chứng Nhanh (Icarus Verilog)

Chạy toàn bộ bộ regression Phase 0 bằng Icarus Verilog từ thư mục gốc `ecosecure_gateway/`:

```bash
bash h3_core/scripts/run_phase0_regression.sh
```

Chạy riêng testbench Firmware UART Packet (mất ~12 giây):

```bash
iverilog -g2012 -s tb_h3_firmware_uart_packet -o /tmp/tb_fw_uart.vvp \
  -f h3_core/filelists/h3_core_rtl.f h3_core/tb/tb_h3_firmware_uart_packet.v
vvp /tmp/tb_fw_uart.vvp
```
