# `h3_asic_pd` — Gói Bàn Giao Thiết kế Vật lý (`250 MHz` CPU-ICG Stage-B)

`h3_asic_pd/` là **gói bàn giao đóng băng (Frozen RTL/Synthesis Handoff Package)** dành cho giai đoạn **Thiết kế Vật lý (Physical Design — Cadence Innovus)** tại cấu hình **`250 MHz` CPU-ICG Stage-B**. Thư mục này được tách riêng khỏi nhánh phát triển RTL để bảo toàn tính nhất quán checksum (`SOURCE_SHA256SUMS.txt` & `REFERENCE_SHA256SUMS.txt`).

---

## 1. Thông số Gói Đóng băng

| Hạng mục | Giá trị |
| :--- | :--- |
| **Module Top** | `h3_soc_top` |
| **Mốc Genus chuẩn** | `h3_250mhz_cpu_icg_stageb_20261017_081231` |
| **Xung nhịp mục tiêu** | `250 MHz` (chu kỳ `4.000 ns`) |
| **CPU ICG** | `1× TLATNTSCAX2` (bật qua `H3_ENABLE_CPU_WFI_ICG`) |
| **SRAM ICG** | `40× TLATNCAX2` khóa cổng SRAM rảnh |
| **Ánh xạ SRAM (76 macros)** | `20× MEM1_256X32` + `8× MEM2_512X32` + `48× MEM2_4096X32` |
| **Timing Synthesis** | **`WNS +18.9 ps`**, `TNS = 0`, 0 vi phạm Setup |

---

## 2. Cấu trúc Thư mục

| Đường dẫn | Vai trò |
| :--- | :--- |
| `src/rtl/` & `src/filelists/` | 82 file SystemVerilog RTL tổng hợp được đã đóng băng |
| `constraints/` | File ràng buộc `.sdc` chuẩn 250 MHz CPU-ICG |
| `tcl/` | Script `run_genus_pd_handoff.tcl` để tái lập lại bước tổng hợp Genus |
| `reference/genus/` | Netlist đã map (`outputs_synth/h3_soc_top.vg`), SDC xuất ra, báo cáo QoR/gates/timing và `.db` |
| `SOURCE_SHA256SUMS.txt` | Mã kiểm toàn vẹn (SHA-256) của mã nguồn RTL |
| `REFERENCE_SHA256SUMS.txt` | Mã kiểm toàn vẹn của toàn bộ báo cáo & netlist tham chiếu |

---

## 3. Tái lập Genus & Triển khai Physical Design (Cadence Innovus)

*(Thư viện PDK `gsclib045` và SRAM `.lib`/`.lef` bản quyền không được đưa lên Git; cần trỏ biến `H3_PDK_ROOT` tới thư mục `LIBS` trên server).*

```csh
cd h3_asic_pd
csh
source ~/.tool_setup.csh
setenv H3_PDK_ROOT /path/to/LIBS
genus -f tcl/run_genus_pd_handoff.tcl
```

- Khi chạy **Cadence Innovus (Floorplan → Placement → CTS → Routing → GDSII)**, sử dụng trực tiếp netlist `reference/genus/outputs_synth/h3_soc_top.vg` và file SDC xuất ra kèm theo.
- Lưu ý kiểm tra nhánh ICG CPU (`TLATNTSCAX2`), chân test `SE` (DFT) và propagation của generated clock ở bước CTS/Post-Route STA.
- Trên luồng P&R minh họa ở mốc 100 MHz trên Innovus: `107,698` instances, Die `62.665 mm²`, `Setup WNS +0.136 ns`, `Hold WNS 0.000 ns`, `Verify Connectivity` & `checkPlace` **0 lỗi**, còn `3` lỗi DRC nhỏ (`2 MetSpc` Metal1, `1 MinCut` Metal9) cần `ecoRoute` tinh chỉnh trước tape-out.
