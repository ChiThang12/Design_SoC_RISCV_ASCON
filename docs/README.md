# TÀI LIỆU HỆ THỐNG DỰ ÁN H3

> **Lưu ý phạm vi hiện tại:** FPGA demo chuẩn dùng `h3_core/rtl/h3_soc_top.v`
> với một CPU, hai ASCON context và UART packet control. Artifact bring-up
> đã được board-verified dùng FIFO polling; source hiện tại có WFI ECO an toàn
> và PERF polling, nhưng cần rebuild/board gate mới. Các tài liệu cũ
> bên dưới có nội dung dual-core/MESI là nhánh nghiên cứu lưu trữ, không phải
> điều kiện để nạp PYNQ-Z2. Đọc `06_PHASE0_SIMULATION_CLOSURE.md`, `PHASES.md`
> và `h3_fpga/README.md` trước khi làm board bring-up.

Chào mừng bạn đến với bộ tài liệu kỹ thuật của dự án **EcoSecure Gateway: SoC RISC-V single-core tích hợp bộ tăng tốc mã hóa ASCON đa ngữ cảnh**.

Đọc [00_PROJECT_SOURCE_OF_TRUTH.md](00_PROJECT_SOURCE_OF_TRUTH.md) trước khi
dùng các tài liệu khác. Các tài liệu dual-core/MESI là kết quả nghiên cứu cũ,
không phải kiến trúc FPGA đang chạy.

Thư mục này chứa đầy đủ thông tin từ định vị thương mại, kiến trúc vi mạch, tập thanh ghi, hướng dẫn mô phỏng đến kịch bản demo trên FPGA:

---

## 📚 Danh Mục Tài Liệu Chi Tiết

0. [**11_FPGA_200MHZ_CLOSURE.md**](11_FPGA_200MHZ_CLOSURE.md)
   * Ledger implementation FPGA: mục tiêu phát hành 150 MHz; 200 MHz là nhánh nghiên cứu, cùng các gate RAMB/timing,
     và ranh giới claim ASIC/FPGA/board.

0. [**06_PHASE0_SIMULATION_CLOSURE.md**](06_PHASE0_SIMULATION_CLOSURE.md)
   * Gate mô phỏng chính thức, kết quả xác minh hiện tại, và danh sách gate
     bắt buộc phải chạy trên PYNQ-Z2.

0. [**07_PHASE2B_DMA_FIRMWARE_GATE.md**](07_PHASE2B_DMA_FIRMWARE_GATE.md)
   * Hợp đồng còn thiếu để biến DMA RTL 1 KiB/8 KiB thành firmware/host
     end-to-end; đây là điều kiện trước khi claim throughput board.

0. [**08_CURRENT_PHASE_STATUS.md**](08_CURRENT_PHASE_STATUS.md)
   * Trạng thái chốt hiện tại: phần đã pass simulation, gate PYNQ-Z2 còn lại,
     và giới hạn claim cho Phase 2B/low-power.

0. [**09_CLAIM_CLOSURE_AND_DEMO_ROADMAP.md**](09_CLAIM_CLOSURE_AND_DEMO_ROADMAP.md)
   * Gate cụ thể để claim 100 MHz, DMA 1/8 KiB, throughput, low-power, ESP32,
     và dashboard mà không trộn số liệu simulation với số liệu board.

0. [**10_SEVEN_PHASE_STATUS_AND_POWER_PLAN.md**](10_SEVEN_PHASE_STATUS_AND_POWER_PLAN.md)
   * Tiến độ bảy phase và flow Vivado SAIF để ước tính power khi chưa có board.
   * Nhánh ASIC riêng tại `h3_asic/` cho Cadence synthesis, physical design,
     timing và power sau khi bổ sung library/LEF/QRC/SDC trên server.

1. [**01_PROJECT_OVERVIEW_PITCH.md**](01_PROJECT_OVERVIEW_PITCH.md)
   * Định vị sản phẩm, tên đề tài chuẩn thi đấu, ứng dụng Smart-City Gateway.
   * 4 đột phá kỹ thuật cốt lõi và bài thuyết trình 30 giây (Elevator Pitch).
   * Bộ câu hỏi & trả lời (Q&A Defense) bảo vệ trước Ban Giám Khảo.

2. [**02_SYSTEM_ARCHITECTURE.md**](02_SYSTEM_ARCHITECTURE.md)
   * Sơ đồ khối hệ thống vi mạch và bản đồ bộ nhớ của H3 canonical.
   * Đường CPU/cache/DMA/AXI và các ranh giới coherence hiện tại.
   * Cơ chế multi-context ASCON và active-context latch.
   * Vi kiến trúc ASCON Context Register File (CRF), Active-Context Latch và Skid Buffer.

3. [**03_HARDWARE_REGISTER_MAP.md**](03_HARDWARE_REGISTER_MAP.md)
   * Chi tiết địa chỉ và bitfields của các thanh ghi: ASCON Control/Status, `CONTEXT_SEL` (`0x008`), Key, Nonce, Tag, DMA Engine.
   * Bản đồ thanh ghi thống kê hiệu năng SoC Controller.
   * Thư viện mã nguồn driver C mẫu (`ascon_soc.h`) dùng nạp firmware.

4. [**04_SIMULATION_AND_BENCHMARK_GUIDE.md**](04_SIMULATION_AND_BENCHMARK_GUIDE.md)
   * Hướng dẫn chạy mô phỏng từng bước bằng `iverilog` & `vvp`.
   * Lệnh chạy kiểm thử độc lập ngữ cảnh (`test_dualcore_h3_context`) và đo đạc (`test_dualcore_h3_benchmark`).
   * Toàn bộ bảng số liệu đo kiểm: Giảm 12x chi phí chuyển ngữ cảnh, thông lượng ~2.99 Gbps @ 100MHz, tăng tốc 6.54x so với CPU.

5. [**05_FPGA_DEMO_AND_DEPLOYMENT_PLAN.md**](05_FPGA_DEMO_AND_DEPLOYMENT_PLAN.md)
   * Sơ đồ kết nối phần cứng: Laptop Dashboard $\longleftrightarrow$ USB-UART $\longleftrightarrow$ FPGA Board.
   * Kịch bản 3 màn trình diễn trực tiếp (Visual Smart-City Stream, So sánh Multi vs Single Context, Thử nghiệm Tấn công Tamper & Fail-Closed).
   * Mã nguồn script Python Dashboard (`host_dashboard.py`) kết nối FPGA.
   * Bảng ước tính tài nguyên phần cứng FPGA (LUTs, FFs, BRAM, Fmax).

---

## 🛠️ Vị Trí Mã Nguồn Phần Cứng
Toàn bộ mã nguồn RTL Verilog đã được đóng gói độc lập và kiểm thử PASS tại thư mục:
* [`h3_core/rtl/`](../h3_core/rtl/)

## Reference material

Historical H3 benchmark and ASCON optimization notes are in
[`reference/`](reference/). Numerical outputs are in
[`../results/`](../results/). The active implementation remains outside this
reference area in `h3_core/`, `h3_fw/`, `h3_fpga/`, and `h3_host/`.
