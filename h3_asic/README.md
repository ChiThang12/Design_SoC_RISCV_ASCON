# `h3_asic` — Luồng Tổng hợp & Phân tích Công suất ASIC 45nm (`gpdk045`)

`h3_asic/` chứa toàn bộ script, ràng buộc (`.sdc`), bài test và báo cáo tổng hợp/công suất cho thiết kế **EcoSecure Gateway (`h3_soc_top`)** trên thư viện công nghệ **ASIC 45nm (`gpdk045`)**. Thư mục này được tách biệt hoàn toàn với `h3_fpga/` để không trộn lẫn số liệu FPGA và ASIC.

---

## 1. Quy trình Thực thi trên Server Cadence

```text
RTL + Thư viện công nghệ (gpdk045 + SRAM Liberty/LEF)
  ├──► Cadence Genus 23.10   (Tổng hợp logic @ 250 MHz)
  ├──► Cadence Xcelium 23.09 (Mô phỏng regression 19/19 PASS & xuất VCD)
  └──► Cadence Joules        (Đo công suất động & năng lượng/gói từ VCD thực tế)
```

- Tài liệu hướng dẫn chi tiết từng bước nằm tại [ASIC_FLOW_GUIDE.md](ASIC_FLOW_GUIDE.md) và [LOW_POWER_THROUGHPUT_IMPLEMENTATION_GUIDE.md](LOW_POWER_THROUGHPUT_IMPLEMENTATION_GUIDE.md).
- Sổ theo dõi các mốc chạy trên server: [PHASE_RUN_LEDGER.md](PHASE_RUN_LEDGER.md).

---

## 2. Kết quả Tiêu biểu Đã Chốt (`250 MHz` CPU-ICG Stage-B)

- **Tổng hợp (Cadence Genus 23.10 @ 250 MHz, chu kỳ `4.0 ns`):**
  - **`WNS +18.9 ps`**, `TNS = 0`, 0 vi phạm Setup.
  - Tổng số cells: **`70,069` instances** (gồm **`76` SRAM macros** + **`41` Latch-ICG cells** `1× TLATNTSCAX2` + `40× TLATNCAX2`).
  - Diện tích tổng: **`39.22 mm²`** (trong đó std-cell logic chỉ chiếm **`0.231 mm²`**).
- **Kiểm chứng Xcelium pre-CDC Regression:** **`19 / 19` nhóm test PASS** (xem `reports/H3_XCELIUM_PRE_CDC_REGRESSION_20261016.md`).
- **Công suất & Năng lượng (Cadence Joules + Matched VCD @ 250 MHz):**
  - **Active 1-KiB DMA (`1,158` chu kỳ):** Thông lượng **`1.769 Gbit/s`**, năng lượng **`0.416 µJ/pkt`** (giảm **26.6×** so với mốc `11.090 µJ/pkt` ở 100 MHz chưa gate).
  - **Idle (`WFI + ICG` trong cửa sổ `500 µs`):**
    - CPU0 Dynamic Power: **`1.468 mW → 0.026 mW`** (**giảm `-98.21%`**, tiết kiệm `0.721 µJ`).
    - SRAM Dynamic Power: **giảm `-94.95%`** nhờ `40× TLATNCAX2`.

---

## 3. Cấu trúc Thư mục & Lệnh Mẫu

| Thành phần | Mô tả |
| :--- | :--- |
| `config/` | Mẫu biến môi trường thư viện PDK (`h3_asic.env.example` — không commit file PDK bản quyền lên Git) |
| `constraints/` | File ràng buộc thời gian `.sdc` cho các mốc 100 / 200 / 250 MHz |
| `scripts/` | Các script `.csh` / `.tcl` chạy Genus, Xcelium, Joules trên server Cadence |
| `reports/` | Báo cáo tổng hợp, Joules VCD và kiểm chứng pre-CDC |

```bash
# Kiểm tra đầu vào PDK trên server (sau khi cấu hình config/h3_asic.env)
bash scripts/check_inputs.sh

# Chạy tổng hợp Genus / mô phỏng Xcelium / đo công suất Joules
genus -batch -files scripts/run_genus.tcl
```

> **Ranh giới kỹ thuật:** Kết quả công suất từ Joules là đo **pre-layout** dựa trên VCD chuẩn xác; các bước đóng dấu cuối cùng (sign-off) cần kết hợp SPEF sau P&R và kiểm tra CDC khi tách miền xung nhịp độc lập.
