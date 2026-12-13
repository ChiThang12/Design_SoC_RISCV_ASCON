# BÁO CÁO KỸ THUẬT DỰ THI

## EcoSecure Gateway: SoC RISC-V tích hợp bộ tăng tốc ASCON đa ngữ cảnh cho gateway IoT an toàn

**Mã nội bộ:** H3  
**Nền tảng:** RTL Verilog, RISC-V SoC, AXI4, PYNQ-Z2  
**Ngày báo cáo:** 15/11/2026

---

## 1. Tóm tắt dự án

EcoSecure Gateway là gateway bảo mật tại biên cho các nút cảm biến IoT/smart-city. Hệ thống tích hợp CPU RISC-V 32-bit, bộ nhớ on-chip, UART và bộ tăng tốc ASCON AEAD. Điểm khác biệt là **Context Register File (CRF)**: phần cứng giữ sẵn hai context bảo mật, giúp chuyển giữa các nhóm cảm biến bằng một lần chọn context thay vì nạp lại toàn bộ key, nonce và cấu hình.

Hệ thống hỗ trợ hai đường làm việc. Đường điều khiển dùng thanh ghi MMIO để CPU cấu hình ASCON; đường dữ liệu dùng DMA để đọc Associated Data (AD) và payload từ bộ nhớ, đưa vào ASCON, rồi ghi ciphertext/tag trở lại bộ nhớ. Cơ chế xác thực giải mã fail-closed bảo đảm plaintext chỉ được phát ra khi tag hợp lệ.

## 2. Bài toán và đóng góp

Gateway IoT thường phải đổi phiên bảo mật liên tục giữa nhiều sensor stream. Nếu mỗi lần đổi stream CPU phải nạp lại key/nonce/cấu hình qua MMIO, chi phí điều khiển và traffic bus sẽ cao. EcoSecure Gateway giải quyết bằng các đóng góp chính:

1. **ASCON đa ngữ cảnh:** hai bank context độc lập và active-context latch tại thời điểm start.
2. **Đường dữ liệu DMA:** DMA AXI 64-bit, FIFO đọc/ghi, read-ahead/skid buffer và bộ đổi độ rộng 64-to-32 bit để ghép với crossbar SoC 32-bit.
3. **Bảo mật tích hợp:** AEAD fail-closed, zeroization, watchdog và chốt lỗi DMA.
4. **Tích hợp SoC:** CPU RISC-V, cache, AXI4, UART firmware protocol và cơ chế DMA snoop/invalidate chọn lọc.

## 3. Kiến trúc hệ thống

Kiến trúc nghiên cứu trong nhánh RTL `src/` có thể hỗ trợ hai CPU RISC-V; cấu hình FPGA demo hiện hành sử dụng một CPU active. Mỗi CPU có ICache/DCache riêng. Đường ICache tạo master M0, DCache tạo master M1, và ASCON DMA tạo master M2. Crossbar AXI4 3-master/6-slave kết nối tới các slave sau:

| Slave | Địa chỉ base | Chức năng |
|---|---:|---|
| S0 | `0x0000_0000` | Instruction memory, 64 KB |
| S1 | `0x1000_0000` | Data memory, 64 KB |
| S2 | `0x2000_0000` | ASCON MMIO, 4 KB |
| S3 | `0x3000_0000` | SoC control/performance counters |
| S4 | `0x4000_0000` | CLINT timer/software interrupt |
| S5 | `0x5000_0000` | UART |

CPU là pipeline 5 stage: IF, ID, EX, MEM và WB. Các phụ thuộc ALU được xử lý bằng forwarding từ MEM/WB; load-use, LSU pending và memory backpressure được xử lý bằng stall. Branch/jump được redirect và flush các instruction sai đường đi.

![Hình 1. Vi kiến trúc CPU RISC-V pipeline 5 stage](ICD/1. SỐ BÁO DANH VM3.SV085 2. TÊN NHÓM VKU - CipherGate 3. TÊN DỰ ÁN (1).png)

L1 ICache là 1 KB, line 32 byte. L1 DCache là 8 KB, line 16 byte, write-back/write-allocate và có hạ tầng MESI/snoop trong cấu hình nghiên cứu. Bản demo board một CPU vẫn giữ cơ chế cache–DMA để bảo đảm dữ liệu DMA không bị stale khi coherent mode được bật.

## 4. ASCON IP và luồng xử lý

ASCON IP gồm AXI slave, register/context bank, ASCON core, DMA và watchdog. ASCON core bao gồm initialization, controller FSM, datapath 320-bit, permutation, tag generator và tag comparator.

![Hình 2. Kiến trúc ASCON accelerator, control plane và DMA data plane](ICD/1. SỐ BÁO DANH VM3.SV085 2. TÊN NHÓM VKU - CipherGate 3. TÊN DỰ ÁN.png)

### 4.1. Multi-context và active-context latch

`CONTEXT_SEL` ở offset `0x008` chọn một trong hai bank. Mỗi bank giữ mode, key, nonce, AD metadata, tag và dữ liệu cấu hình liên quan. Khi CPU hoặc DMA phát start, context đang chọn được chốt thành active context. Vì vậy, ghi `CONTEXT_SEL` mới khi accelerator bận chỉ chuẩn bị cho transaction kế tiếp, không làm hỏng transaction đang chạy.

### 4.2. CPU-direct và DMA mode

Trong CPU-direct mode, firmware ghi key/nonce/AD/payload qua MMIO và khởi động core. Trong DMA mode, firmware cấu hình `DMA_SRC`, `DMA_DST`, `DMA_LEN`, `AD_ADDR`, `AD_LEN`, burst length, ATU và coherence control; sau đó DMA tự xử lý luồng:

`DMEM -> DMA read -> RD FIFO/read-ahead -> ASCON -> WR FIFO -> DMA write -> DMEM`.

DMA đọc AD trước payload, dùng FIFO 64-bit và ghép hai beat thành block 128-bit cho ASCON. Tag 128-bit được ghi sau ciphertext. Bộ đổi độ rộng chuyển mỗi beat DMA 64-bit thành hai beat 32-bit trên crossbar.

### 4.3. Bảo mật và độ tin cậy

- **Fail-closed decrypt:** plaintext tạm thời không được phát ra trước khi so khớp tag; tag sai trả `TAG_FAIL` và payload rỗng.
- **Zeroization:** lệnh zeroize xóa key/context nhạy cảm và abort transaction đang chạy.
- **Watchdog:** báo timeout khi core/DMA không hoàn tất theo giới hạn cấu hình.
- **DMA error reporting:** phân biệt read error, write error, FIFO overflow và lưu địa chỉ lỗi gần nhất.
- **Selective coherent DMA:** read snoop lấy dữ liệu mới nhất từ DCache; write invalidate loại bản sao cache cũ ở vùng đích.

## 5. Firmware và giao thức demo

Firmware khởi động từ BRAM, thực hiện self-test ASCON chuẩn NIST và in `HELLO KAT PASS`. Giao thức UART dùng frame có CRC16. Stream 0/1 ánh xạ context 0; stream 2/3 ánh xạ context 1. Hỗ trợ encrypt, decrypt, thay đổi ECO/PERF, đọc/xóa counter và DMA packet 1 KiB hoặc 8 KiB.

Với decrypt có tag bị sửa, firmware trả `TAG_FAIL` cùng data length bằng 0. Đây là minh chứng trực tiếp cho cơ chế fail-closed ở mức hệ thống.

## 6. Phương pháp xác minh

Việc xác minh được thực hiện theo nhiều mức:

- Unit test CPU: forwarding, hazard, branch, JAL/JALR, fetch stall và WFI wake.
- Cache/AXI: hit/miss, refill, write-back, backpressure, error response và reset.
- ASCON: NIST boundary vectors, encrypt/decrypt, AD rỗng/không rỗng, block không đầy và tag/ciphertext tamper.
- DMA: read/write error, FIFO, soft reset, active-context latch, coherent path và stress payload.
- Firmware/SoC: boot, UART CRC, hai context, encrypt/decrypt, tamper fail-closed, power mode và metrics.

Các regression đã ghi nhận:

| Hạng mục | Kết quả |
|---|---:|
| ASCON NIST boundary regression | 74 pass, 0 fail |
| ASCON DMA RTL regression | 76 pass, 0 fail |
| UART peripheral regression | 60 pass, 0 fail |
| DMA pipeline stress | Pass từ 128 B đến 8 KiB |
| AXI directed regression | 161 checks pass |

## 7. Kết quả và cách đọc số liệu

### 7.1. Kết quả board đã được chứng minh

Artifact PYNQ-Z2 20 MHz đã được nạp và kiểm tra thực tế. Board boot thành công, in `HELLO KAT PASS`, nhận UART transaction lặp lại, mã hóa/giải mã trên hai context và chặn plaintext khi tag bị tamper. Báo cáo post-route của artifact được chấp nhận ghi nhận WNS `+6.150 ns`, WHS `+0.014 ns` và không có lỗi DRC.

| Hạng mục | Kết quả | Loại bằng chứng |
|---|---|---|
| Nền tảng | PYNQ-Z2 `xc7z020clg400-1`, Vivado 2021.2 | FPGA implementation + board |
| Tần số functional demo | 20 MHz | Đã nạp và chạy board |
| Post-route timing | WNS `+6.150 ns`, TNS `0`; WHS `+0.014 ns`, THS `0` | Vivado post-route |
| Utilization | 30,075 LUT; 20,455 FF; 16 RAMB36; 4 DSP | Vivado post-route |
| Chức năng board | `HELLO KAT PASS`, hai context, encrypt/decrypt, CRC, tamper `TAG_FAIL` và zero plaintext | PYNQ-Z2 / COM6 |
| Power estimate | 0.663 W total; 0.547 W dynamic; 0.116 W static | Vivado vectorless estimate, không phải dòng đo trên board |

Artifact board này dùng firmware polling để bảo đảm ổn định các transaction UART liên tiếp. Vì vậy số `idle=0` trong ECO/PERF là kết quả dự kiến của bản bring-up này và không được dùng để claim tiết kiệm năng lượng thực tế.

### 7.2. Kết quả RTL simulation của datapath DMA

Benchmark DMA/core-only đo từ `DMA_START` tới khi kết thúc write cuối cùng, không tính UART, CPU boot, firmware polling hay host processing. Đây là throughput của datapath RTL ở mô hình 100 MHz, **không phải throughput đo trên board**.

| Payload | Fair cycles | Throughput |
|---:|---:|---:|
| 128 B | 50 | 2.04800 Gbps |
| 1 KiB | 288 | 2.84444 Gbps |
| 4 KiB | 1,104 | 2.96812 Gbps |
| 8 KiB | 2,192 | 2.98978 Gbps |

Với payload 8 KiB, công thức là:

`Throughput = 8192 x 8 x 100 MHz / 2192 = 2.98978 Gbit/s`.

### 7.4. Kết quả synthesis/STA và power analysis ASIC (pre-layout)

Nhánh ASIC có artifact Genus/Joules riêng cho cấu hình một CPU active và CPU WFI clock-gating. Đây là evidence của RTL synthesis, static timing analysis và power analysis dựa trên VCD; **chưa phải post-layout, post-CTS, post-route hay silicon measurement**.

| Hạng mục | Kết quả | Phạm vi/ý nghĩa |
|---|---:|---|
| Công nghệ/library | 45 nm ASIC flow | Genus pre-layout |
| Timing target | 250 MHz / 4.000 ns | Genus |
| Setup timing | WNS `+18.9 ps`, TNS `0`, 0 violating paths | Pass tiêu chí pre-layout; margin mỏng |
| Cell area | 39,127,066.634 um2 | Standard-cell + macro mapped netlist |
| Total area | 39,222,239.928 um2 | Pre-layout area |
| Active DMA workload | 1 KiB trong 1,158 cycles | Encrypt/decrypt/tamper pass |
| Cycle-derived throughput | 1.768566 Gbit/s @ 250 MHz | Full-SoC active-DMA window; UART loại trừ |
| Active DMA dynamic | 89.660390 mW; 0.415666 uJ/packet | Joules + matched Xcelium VCD |
| CPU WFI ICG saving | SoC dynamic `-4.8815%` trong idle window 500 us | Matched gated/ungated Joules analysis |

Các giới hạn bắt buộc khi diễn giải bảng ASIC: SRAM Liberty hiện dùng leakage placeholder nên không dùng tổng power làm signoff; CTS, physical design, SPEF extraction và post-route STA vẫn là công việc tiếp theo. Báo cáo chỉ sử dụng dynamic-power và energy-per-workload như chỉ số so sánh ở giai đoạn pre-layout.

### 7.3. Ranh giới claim

- Có thể claim: board PYNQ-Z2 20 MHz đã chứng minh boot, UART secure packet, hai context, encrypt/decrypt và tamper fail-closed.
- Có thể claim: DMA 1/8 KiB và 2.98978 Gbps đã pass RTL simulation ở 100 MHz.
- Có thể claim có điều kiện: ASIC pre-layout Genus đóng timing 250 MHz và Joules cho thấy xu hướng năng lượng; phải ghi rõ đây là synthesis/STA/VCD pre-layout, không phải silicon hay board.
- Chưa claim: 100 MHz FPGA board, throughput DMA trên board, năng lượng board đo trực tiếp, post-layout ASIC signoff, hay full dual-core MESI board demonstration.

## 8. Hiện trạng và kế hoạch tiếp theo

Các việc còn lại trước khi mở rộng claim:

1. Rebuild/program artifact 20 MHz chứa firmware WFI mới và chạy ít nhất 100 transaction có idle gap.
2. Đóng timing cho profile FPGA 100 MHz/150 MHz, sau đó lặp lại board regression đầy đủ.
3. Kiểm tra board DMA 1 KiB và 8 KiB với host reference vectors; báo cáo riêng DMA cycle và UART transport time.
4. Thu thập VCD/SAIF và power report theo workload đồng nhất; nếu có thể, đo dòng/điện áp board bên ngoài.
5. Hoàn thiện ESP32 sensor producer, dashboard và measurement table cho demo.

## 9. Kết luận

EcoSecure Gateway đã hình thành một nền tảng SoC/accelerator hoàn chỉnh từ RTL, firmware đến FPGA demo cơ bản. Giá trị cốt lõi là tích hợp ASCON đa ngữ cảnh vào SoC qua hai đường control/data, giảm chi phí chuyển context, bảo vệ giải mã fail-closed và hỗ trợ DMA có nhận thức cache. Các kết quả được báo cáo tách bạch giữa RTL simulation và board evidence để bảo đảm tính trung thực kỹ thuật trước hội đồng cuộc thi.

---

## Phụ lục A — Register map ASCON rút gọn

| Offset | Thanh ghi | Mô tả |
|---:|---|---|
| `0x000` | MODE | Encrypt/decrypt profile |
| `0x004` | STATUS | Busy/done/error/tag mismatch/timeout |
| `0x008` | CONTEXT_SEL | Chọn context 0 hoặc 1 |
| `0x010–0x01C` | KEY | Key 128-bit, write-only |
| `0x024–0x030` | NONCE | Nonce 128-bit |
| `0x020` | CTRL | Start, soft reset, DMA enable, zeroize |
| `0x100` | DMA_SRC | Địa chỉ nguồn DMA |
| `0x104` | DMA_DST | Địa chỉ đích DMA |
| `0x108` | DMA_LEN | Độ dài payload |
| `0x120/0x124` | AD_ADDR/AD_LEN | Associated Data trong memory |
| `0x150/0x154` | ATU_BASE/ATU_WINDOW | Cửa sổ dịch địa chỉ DMA |
| `0x158` | DMA_COH_CTRL | Read snoop / write invalidate |

## Phụ lục B — Tài liệu nguồn

- `docs/08_CURRENT_PHASE_STATUS.md`
- `docs/09_CLAIM_CLOSURE_AND_DEMO_ROADMAP.md`
- `docs/11_FPGA_200MHZ_CLOSURE.md`
- `specs/00_SPEC_SOC_TOP.md`
- `specs/01_SPEC_ASCON_ACCELERATOR.md`
- `specs/04_SPEC_L1_CACHE_AND_COHERENCE.md`
- `results/ascon_dma_pipeline_tput.csv`
