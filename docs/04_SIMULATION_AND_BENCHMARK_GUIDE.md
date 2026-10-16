# 04 - HƯỚNG DẪN MÔ PHỎNG & BẢNG SỐ LIỆU ĐO KIỂM (BENCHMARK GUIDE)

## 1. Hướng Dẫn Chạy Mô Phỏng Từng Bước (Simulation Reproduction)

Toàn bộ mã nguồn tinh gọn đã nằm trọn vẹn trong thư mục `paper2/paper2_2/ecosecure_gateway/src/`. Bạn có thể chạy kiểm thử trực tiếp bằng công cụ `iverilog` và `vvp`.

### 1.1. Chạy Kiểm Thử Tính Độc Lập Ngữ Cảnh (`test_dualcore_h3_context`)
Mục tiêu: Chứng minh Core 0 chạy Context 0, Core 1 chạy Context 1 hoàn toàn độc lập, không xáo trộn dữ liệu, L1 DCache MESI snoop hoạt động chính xác.

```bash
# Lệnh biên dịch và chạy
iverilog -g2005 -I"paper2/paper2_2/ecosecure_gateway/src" -I. \
  -DTEST_HEX="\"gnu_toolchain/tests_dualcore/test_dualcore_h3_context.hex\"" \
  -DSCENARIO_NAME="\"test_dualcore_h3_context\"" \
  -DEXPECT_SIG0="32'h3C000001" \
  -DEXPECT_SIG1="32'h3C000002" \
  -DHEARTBEAT_MIN=4 \
  -DDC_REQ_MIN=12 \
  -DTIMEOUT_CYCLES=500000 \
  -o /tmp/sim_h3_context.out \
  "tb_soc/tb_soc_dualcore_suite.v"

vvp /tmp/sim_h3_context.out
```

**Kết quả kỳ vọng (Expected Output):**
```text
[PASS] test_dualcore_h3_context
  cycles=124220
  heartbeat=4 shared_count=2
  core0_dc_req_count=13166 core1_dc_req_count=12448
  dcache0 writes=5671 hits=13123
  dcache1 writes=4184 hits=12395
  dcache0 peer_snp_reqs=2 peer_snp_hits=2 c2c_fwds=2 c2c_fill_cycles=8 mem_refills=13
  dcache1 peer_snp_reqs=9 peer_snp_hits=5 c2c_fwds=5 c2c_fill_cycles=20 mem_refills=16
```

---

### 1.2. Chạy Kiểm Thử Đo Đạc Chuyển Ngữ Cảnh (`test_dualcore_h3_benchmark`)
Mục tiêu: Đo đạc chính xác thời gian chuyển đổi giữa các context và độ trễ xử lý active crypto.

```bash
iverilog -g2005 -I"paper2/paper2_2/ecosecure_gateway/src" -I. \
  -DH3_BENCH_TRACE \
  -DTEST_HEX="\"gnu_toolchain/tests_dualcore/test_dualcore_h3_benchmark.hex\"" \
  -DSCENARIO_NAME="\"test_dualcore_h3_benchmark\"" \
  -DEXPECT_SIG0="32'h3C00B001" \
  -DEXPECT_SIG1="32'h3C00B002" \
  -DHEARTBEAT_MIN=6 \
  -DDC_REQ_MIN=0 \
  -DTIMEOUT_CYCLES=500000 \
  -o /tmp/sim_h3_benchmark.out \
  "tb_soc/tb_soc_dualcore_suite.v"

vvp /tmp/sim_h3_benchmark.out
```

**Kết quả kỳ vọng (Expected Output):**
```text
[H3-BENCH] context_switch idx=3 window_idx=2 cycle=5110 context=1 interval_cycles=36
[H3-BENCH] context_switch idx=4 window_idx=3 cycle=5146 context=0 interval_cycles=36
[H3-BENCH] core_start cycle=5433 context=0
[H3-BENCH] core_done op=1 cycle=5446 context=0 active_cycles=13 throughput_mbps=492.31
[PASS] test_dualcore_h3_benchmark
  h3_context_switches=6 measured_intervals=5 avg_mmio_interval_cycles=36.00 min=36 max=36 rtl_select_latency_cycles=1
```

---

## 2. Bảng Tổng Hợp Số Liệu Kỹ Thuật (Benchmark Data Tables)

### 2.1. So Sánh Chi Phí Chuyển Ngữ Cảnh (Context Switch Overhead)
* **Single-Context truyền thống (Không có CRF):** CPU phải thực hiện 12 lệnh MMIO Write qua bus hệ thống $\approx 432$ chu kỳ.
* **Multi-Context H3 của Nhóm:** Chỉ mất 1 lệnh ghi thanh ghi `CONTEXT_SEL` = 36 chu kỳ firmware (và 1 chu kỳ phần cứng RTL).

| Kích Thước Gói Tin | H3 + Context Select (Nhóm đề xuất) | No-CRF Reload (Truyền thống) | Mức Tăng Tốc (Speedup) | Giảm Chi Phí Điều Khiển |
| :---: | :---: | :---: | :---: | :---: |
| **128 B** | 128 cycles / 800.00 Mbps | 524 cycles / 195.42 Mbps | **4.09x** | **12.0x** |
| **256 B** | 196 cycles / 1044.90 Mbps | 592 cycles / 345.95 Mbps | **3.02x** | **12.0x** |
| **512 B** | 348 cycles / 1177.01 Mbps | 744 cycles / 550.54 Mbps | **2.14x** | **12.0x** |
| **1024 B** | 620 cycles / 1321.29 Mbps | 1016 cycles / 806.30 Mbps | **1.64x** | **12.0x** |

---

### 2.2. Thông Lượng Đường Ống Tăng Tốc DMA (Sustained DMA Throughput @ 100MHz)

Khi xử lý các gói tin kích thước lớn bằng đường ống Read-Ahead Skid Buffer + FIFO 64-bit:

| Kích Thước Payload | Chu Kỳ Thực Thi (Cycles) | Thông Lượng Đo Được (Throughput) | Khoảng Cách Khối Ra (Output Gap) |
| :---: | :---: | :---: | :---: |
| **128 Bytes** | 50 cycles | **2,048.00 Mbps** (~2.05 Gbps) | 4 cycles / block |
| **256 Bytes** | 84 cycles | **2,438.10 Mbps** (~2.44 Gbps) | 4 cycles / block |
| **512 Bytes** | 152 cycles | **2,694.74 Mbps** (~2.69 Gbps) | 4 cycles / block |
| **1,024 Bytes** | 288 cycles | **2,844.44 Mbps** (~2.84 Gbps) | 4 cycles / block |
| **2,048 Bytes** | 560 cycles | **2,925.71 Mbps** (~2.93 Gbps) | 4 cycles / block |
| **4,096 Bytes** | 1,104 cycles | **2,968.12 Mbps** (~2.97 Gbps) | 4 cycles / block |
| **8,192 Bytes** | 2,192 cycles | **2,989.78 Mbps** (~2.99 Gbps) | 4 cycles / block |

---

### 2.3. So Sánh với CPU MMIO Baseline

| Payload | CPU-Direct Throughput | DMA Proposed Throughput | Speedup So Với CPU-Direct |
| :---: | :---: | :---: | :---: |
| **128 B** | 457.14 Mbps | **2,048.00 Mbps** | **4.48x** |
| **256 B** | 457.14 Mbps | **2,438.10 Mbps** | **5.33x** |
| **512 B** | 457.14 Mbps | **2,694.74 Mbps** | **5.90x** |
| **1,024 B** | 457.14 Mbps | **2,844.44 Mbps** | **6.22x** |
| **4,096 B** | 457.14 Mbps | **2,968.12 Mbps** | **6.49x** |
| **8,192 B** | 457.14 Mbps | **2,989.78 Mbps** | **6.54x** |
