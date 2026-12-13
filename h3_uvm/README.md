# `h3_uvm` — Kiểm chứng IP ASCON-128 AEAD bằng UVM 1.2 (Cadence Xcelium)

`h3_uvm/` là môi trường kiểm chứng chuẩn công nghiệp **SystemVerilog / UVM 1.2** độc lập dành cho IP **`ascon_ip_top`** (2-Bank CRF + Active-Context Latch + Shared Sponge 320-bit + 64-bit DMA + Fail-Closed Auth-Stage SRAM), chạy trên **Cadence Xcelium 23.09**.

---

## 1. Cấu trúc Thành phần

| File / Thư mục | Vai trò |
| :--- | :--- |
| `rtl/` & `ascon_rtl.f` | Bộ RTL của `ascon_ip_top` (gồm `ascon_CORE`, `ascon_PERMUTATION`, `ascon_SBOX_PIPELINED`, `ascon_axi_slave`, `ascon_dma`, `h3_auth_stage_sram`, ...) |
| `ascon_uvm_if.sv` | Giao diện kết nối (`interface`) giữa testbench UVM và DUT `ascon_ip_top` |
| `ascon_uvm_pkg.sv` | Gói UVM hoàn chỉnh: Sequence, Driver, Monitor, **Golden-Reference Scoreboard** chuẩn ASCON-AEAD128 và Functional Coverage |
| `tb_ascon_uvm_top.sv` | Top-level testbench khởi tạo DUT và kích hoạt `run_test()` |
| `run_xcelium_uvm.csh` | Script chạy mô phỏng `xrun` (UVM 1.2 + Coverage) và xuất báo cáo `imc_coverage_summary.txt` qua Cadence IMC |

---

## 2. Kết quả Kiểm chứng Đã Đạt (Xcelium 23.09-s001)

- **UVM Scoreboard (`ascon_throughput_test`):** **`17 / 17 PASS`** (`FAIL = 0`).
- **Độ sạch log:** `0 UVM_ERROR`, `0 UVM_FATAL`, `0 UVM_WARNING` trong UVM Report Summary.
- **Functional Coverage:** **`92.86%`** — phủ đầy đủ:
  - Cả **2 ngữ cảnh** (`Context 0` có `AD = 16 B`, `Context 1` có `AD = 0 B`).
  - Dải kích thước gói tin từ **`128 B` đến `8 KiB`** (7 mức).
  - Cả 3 kịch bản: **`ENCRYPT`**, **`DECRYPT`**, và **`TAMPER` (Fail-Closed: `wr_beats = 0`, `tag_fail = 1`)**.
- **Thông lượng mức IP (`ascon_ip_top`):**
  - Đỉnh @ 100 MHz (`8 KiB`): **`2.990 Gbps`** (`2,192` chu kỳ).
  - Quy đổi @ 250 MHz (`8 KiB`): **`7.474 Gbps`** (`AD 0 B`) / **`7.444 Gbps`** (`AD 16 B`).

---

## 3. Hướng dẫn Chạy trên Server Cadence

```csh
cd h3_uvm
csh run_xcelium_uvm.csh
```

Log chạy sẽ được lưu tại `xrun_ascon_uvm.log` và tổng hợp độ phủ được xuất ra `imc_coverage_summary.txt` (nếu có `imc`).
