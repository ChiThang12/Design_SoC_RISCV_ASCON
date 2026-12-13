# `h3_fpga` — Triển khai & Kiểm chứng Thực tế trên FPGA PYNQ-Z2 (`xc7z020`)

Thư mục `h3_fpga/` chứa wrapper vật lý `rtl/h3_pynq_z2_top.v`, file ràng buộc XDC, các script Vivado 2021.2 (Linux/WSL/Windows) và báo cáo triển khai thực tế trên board **PYNQ-Z2**.

---

## 1. Kết quả Chuẩn Đã Nghiệm thu (`bringup_20` @ 20 MHz)

- **Tài nguyên trên chip Zynq-7020:**
  - **LUTs:** `30,075` (`56.5%`) | **FFs:** `20,455` (`19.2%`)
  - **BRAM36:** `16` (`11.4%`) | **DSP:** `4` (`1.8%`)
- **Timing & DRC:** **`WNS +6.150 ns`**, `TNS = 0`, 0 vi phạm Setup/Hold; bản R3 sạch DRC (`WNS +25.534 ns`, `0 REQP-1839`).
- **Xác thực phần cứng:** Đã chạy thật qua UART với `h3_host/gateway_client.py` (`HELLO KAT PASS`, Context 0/1, `TAG_FAIL` 0 byte plaintext).
- **Ghi chú:** Các profile tần số cao (`bringup_625`, `perf_100`, `perf_125..200`) là cấu hình thử nghiệm/nghiên cứu (xem thêm `../docs/11_FPGA_200MHZ_CLOSURE.md`); mặc định build bật `ENABLE_CPU_WFI_ICG=1` dùng mô hình ICG khả chuyển cho FPGA (không khởi tạo cell ASIC).

---

## 2. Lệnh Build & Kiểm tra Trước khi Chạy Vivado

### Bước 1: Chạy Preflight (không cần Vivado)
Build lại firmware, kiểm tra luồng gói tin UART và kiểm tra cú pháp top-level FPGA:
```bash
bash h3_fpga/scripts/preflight.sh
```

### Bước 2: Chạy Build Vivado 2021.2 (Linux hoặc WSL → Windows Vivado)
```bash
# Chạy trực tiếp trên Linux (khi đã có vivado trong PATH)
H3_BUILD_JOBS=10 H3_TARGET=bringup_20 vivado -mode batch -source h3_fpga/scripts/build_pynq_z2.tcl

# Hoặc chạy từ WSL gọi Vivado trên Windows (mirror sang D:\PRJ_SoC\fpga_soc_v2)
H3_RUN_ID=fpga_bringup_20261025_20mhz_cpuicg_stageb \
H3_TARGET=bringup_20 H3_BUILD_JOBS=12 H3_CPU_ICG_ENABLE=1 \
bash h3_fpga/scripts/run_vivado_windows.sh
```
Bitstream sạch timing/DRC được lưu tại `h3_fpga/reports/<run-id>/ecosecure_gateway_pynq_z2.bit`.

---

## 3. Sơ đồ Chân PYNQ-Z2 (Board Ports)

| Chức năng | Chân FPGA | Đầu nối / LED trên board |
| :--- | :---: | :--- |
| Xung nhịp gốc `125 MHz` | `H16` | Bộ dao động trên board |
| `sensor_uart_rx` (PC/Sensor TX → FPGA RX) | `W13` | PMOD JB pin 10 (`3.3 V` TTL) |
| `uart_tx` (FPGA TX → PC USB-UART RX) | `W18` | PMOD JA pin 9 (`3.3 V` TTL) |
| Trạng thái `busy, done, tag_fail, context_id` | `W14, Y14, T11, T10` | PMOD JB pins 1–4 |
| LED hiển thị `lock, busy, done, tag_fail` | `R14, P14, N16, M14` | `LD0 – LD3` |
| Công tắc `SW0`, `SW1` & Nút nhấn `BTN0` | `M20, M19`, `D19` | `SW0` (arm/run), `BTN0` (reset) |

> **Cảnh báo an toàn:** Chỉ dùng mức logic **`3.3 V TTL`**, nối chung **GND** với PYNQ-Z2 và không cắm chân nguồn VCC của USB-UART hay mức `5 V` vào PMOD.
