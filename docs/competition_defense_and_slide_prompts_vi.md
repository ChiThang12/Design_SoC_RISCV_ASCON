# Nội dung bảo vệ đề tài EcoSecure Gateway

**Mục đích:** tài liệu chuẩn bị phần thuyết trình dự thi, dựa trên trạng thái dự án được ghi nhận đến 29/11/2026.  
**Đề tài đề xuất:** **EcoSecure Gateway: A Multi-Context RISC-V SoC with DMA-Enabled ASCON-AEAD Engine for Energy-Efficient Secure Communications**  
*(Tiếng Việt: EcoSecure Gateway — SoC RISC-V Đa ngữ cảnh tích hợp Bộ xử lý ASCON-AEAD hỗ trợ DMA cho Truyền thông Bảo mật Tiết kiệm Năng lượng)*

## Luận điểm trung tâm

EcoSecure Gateway hướng tới gateway biên nhận dữ liệu từ nhiều nhóm cảm biến theo sự kiện (event-driven) và bảo vệ dữ liệu trước khi chuyển tiếp. Thay vì chỉ chạy đua thông lượng thuần túy trên một lõi mật mã đứng lẻ, thiết kế đồng tối ưu ba bài toán thực tế của edge gateway trên SoC RISC-V: **(1) chuyển đổi ngữ cảnh bảo mật gọn nhẹ** qua hai bank cấu hình (Context 0/1) dùng chung một ASCON-AEAD engine, **(2) giải mã fail-closed** chỉ trả plaintext sau khi xác thực tag thành công, và **(3) tiết kiệm năng lượng khi chờ gói tin** nhờ chế độ `ECO` (CPU vào `WFI` khi UART RX rỗng, kết hợp clock-gating ở nhánh ASIC) mà vẫn giữ nguyên thông lượng DMA khi hoạt động.

Đây là đóng góp kiến trúc/tích hợp hệ thống và hiện thực, không phải thuật toán mật mã mới. Không tuyên bố đây là công trình đầu tiên nếu chưa có khảo sát học thuật đủ rộng và đối chiếu từng tính năng.

## Nói rõ trạng thái bằng chứng

| Nội dung | Được phép trình bày |
|---|---|
| Board PYNQ-Z2 | Đã chạy artifact 20 MHz: boot/KAT, giao tiếp UART, hai context, mã hóa/giải mã và tag sai trả `TAG_FAIL` với payload rỗng. |
| Mô phỏng RTL | DMA stress 128 B–8 KiB; số mô phỏng ở mô hình 100 MHz là 2.844 Gbit/s tại 1 KiB và 2.990 Gbit/s tại 8 KiB. Đây không phải tốc độ UART hay đo trên board. |
| FPGA timing | Artifact board 20 MHz có post-route WNS +6.150 ns. Các số timing của artifact khác và mục tiêu 100/150 MHz phải nêu đúng trạng thái; chưa khẳng định 100 MHz đã chạy board. |
| ASIC (Genus / Joules / PD Handoff) | Đã đóng gói handoff PD 250 MHz (`h3_asic_pd/`, 82 file RTL, `gpdk045`): Genus `WNS +18.9 ps`, `TNS 0`, `76 SRAM macros`, `40 SRAM ICG + 1 CPU WFI ICG`; Joules đối chứng VCD idle 500 µs giảm **98.21% CPU0 dynamic power** (`1.468 → 0.026 mW`) và **4.88% SoC dynamic power**, giữ nguyên chu kỳ DMA active (1,158 cycles / 1 KiB). Đã xuất netlist `.vg`, SDC, LEF/LIB/QRC sẵn sàng cho Innovus P&R. *(Chỉ trình bày ảnh/số Innovus post-route nếu có file báo cáo/ảnh layout thực tế đính kèm; SRAM leakage còn placeholder.)* |
| DV (Design Verification) | Đóng regression trên Icarus/Verilator (Phase 0) và **Cadence Xcelium 23.09** (`19/19` test groups PASS, `74/74` NIST boundaries, `68/68` checks khối AON/ICG/reset). |
| ECO/WFI | `h3_power_manager` và luồng `ECO` (WFI khi RX rỗng) / `PERF` (polling) đã đóng ở mức RTL simulation; chưa dùng để tuyên bố tiết kiệm năng lượng đã đo trực tiếp trên board PYNQ-Z2. |
| Ứng dụng cảm biến | Smart-city là kịch bản mục tiêu. ESP32/dashboard tích hợp thực tế còn trong roadmap; không trình bày như demo đã hoàn tất. |

**Điểm cần sửa khi dùng tài liệu cũ:** các sơ đồ dual-core/MESI ở tài liệu kiến trúc cũ mô tả nhánh nghiên cứu/legacy. Bản gateway FPGA hiện tại dùng **một CPU active** và **hai context phần cứng**, không phải hai CPU chạy hai luồng mật mã song song. Hai context lưu cấu hình theo phiên; không nên nói accelerator lưu toàn bộ state ASCON của hai phiên nếu chưa có bằng chứng RTL tương ứng. Số 3 Gbps chỉ dùng khi gắn nhãn kết quả DMA RTL simulation ở 100 MHz.

## Bài nói gợi ý (khoảng 3 phút)

“Các gateway IoT thường phải nhận dữ liệu từ nhiều cảm biến, nhưng dữ liệu cảm biến cần được xác thực và bảo vệ trước khi gửi lên mạng. Nếu mỗi lần đổi luồng, CPU phải cấu hình lại toàn bộ thông tin bảo mật cho accelerator, chi phí điều khiển sẽ tăng; còn khi giải mã, plaintext không được phép lộ ra trước khi biết dữ liệu có hợp lệ hay không.

Nhóm xây dựng **EcoSecure Gateway** trên SoC RISC-V — không chỉ tối ưu tốc độ lõi mật mã, mà giải quyết đồng thời ba yêu cầu của gateway biên: đa luồng, an toàn đầu ra và tiết kiệm năng lượng khi chờ. CPU điều khiển hệ thống; accelerator ASCON-AEAD xử lý mã hóa và xác thực; DMA chuyển dữ liệu giữa bộ nhớ và accelerator; AXI kết nối các khối; UART nhận/gửi packet với host. Điểm thiết kế là giữ hai bank cấu hình bảo mật và chọn context bằng firmware, để chuyển phiên mà không phải ghi lại toàn bộ cấu hình mỗi lần. Đây là một accelerator tuần tự có lựa chọn context, không phải hai accelerator chạy song song. Đồng thời, ở chế độ `ECO`, CPU tự động vào trạng thái ngủ `WFI` khi không có gói tin và thức dậy khi UART RX có dữ liệu, giúp giảm tiêu thụ năng lượng chờ mà không làm giảm thông lượng DMA khi xử lý.

An toàn giải mã là yêu cầu trọng tâm. Khi tag hợp lệ, hệ thống trả plaintext; khi tag bị sửa, board trả `TAG_FAIL` và độ dài payload bằng 0. Như vậy dữ liệu chưa được xác thực không đi ra giao diện ứng dụng.

Chúng tôi đã triển khai đầy đủ quy trình thiết kế vi mạch từ **RTL → Design Verification (DV) → FPGA → ASIC Synthesis & Physical Design (PD)**. Về kiểm chứng (DV), thiết kế vượt qua 100% bài test Phase 0, stress test DMA 128 B–8 KiB (đạt ~2.99 Gbit/s ở mô hình 100 MHz), và **19/19 nhóm kiểm tra trên Cadence Xcelium**. Trên **PYNQ-Z2 ở 20 MHz**, chúng tôi đã demo chạy thật boot, UART, hai context, mã hóa/giải mã và trường hợp tag sai. Song song đó, ở luồng **ASIC 45nm (`gpdk045`) tại 250 MHz**, nhóm đã tổng hợp thành công trên **Cadence Genus** (`WNS +18.9 ps`, `76 SRAM macros`, `41 tế bào clock-gating ICG`), phân tích công suất đối chứng trên **Joules** (giảm 98.21% dynamic power của CPU khi ngủ chờ `WFI`), và đóng gói bàn giao sang **Physical Design (Innovus)** để thực hiện Floorplan, CTS và Place & Route.

Điểm mới của đề tài nằm ở việc **đồng thiết kế và kiểm chứng xuyên suốt từ kiến trúc SoC, DV, FPGA đến luồng PD ASIC**: tích hợp context bảo mật, DMA, cơ chế ngủ chờ `ECO/WFI` và kiểm soát plaintext sau xác thực. Chúng tôi tách bạch rõ số liệu mô phỏng, FPGA board và ASIC, không tuyên bố những chỉ tiêu chưa đo trực tiếp trên silicon. Bước tiếp theo là đóng board DMA dài, hoàn thiện signoff post-route/năng lượng thực tế và tích hợp nút cảm biến thật.”

## Cấu trúc 14 slide

Mỗi prompt dưới đây được viết độc lập: gửi **một prompt mỗi lần** cho AI tạo slide. Đảm bảo nó chỉ tạo một slide ở mỗi lượt, sau đó ghép các slide theo thứ tự.

### Slide 1 — Tiêu đề và lời hứa

**Mục tiêu nói:** giới thiệu sản phẩm và đóng góp trong một câu.

**Nội dung trên slide:** EcoSecure Gateway; phụ đề “SoC RISC-V tích hợp ASCON-AEAD đa ngữ cảnh & tối ưu năng lượng chờ cho gateway IoT”; một câu chốt: “Chọn nhanh cấu hình bảo mật theo luồng, tiết kiệm điện khi chờ (ECO/WFI) và chỉ công bố plaintext sau xác thực.” Ghi nhóm/tác giả ở vị trí trống để tự điền.

**Lời nói:** “Đây là gateway IoT bảo vệ dữ liệu cảm biến ngay tại biên, cân bằng giữa chuyển phiên bảo mật gọn, tiết kiệm năng lượng khi chờ và giải mã fail-closed.”

**Prompt tạo slide 1:**

> Tạo đúng **1 slide mở đầu** bằng tiếng Việt cho bài thi nghiên cứu/kỹ thuật. Tiêu đề: “EcoSecure Gateway”. Phụ đề: “SoC RISC-V tích hợp ASCON-AEAD đa ngữ cảnh & tối ưu năng lượng chờ cho gateway IoT”. Câu thông điệp: “Chọn cấu hình bảo mật theo luồng; ngủ chờ tiết kiệm năng lượng; chỉ công bố plaintext sau xác thực.” Dành vùng nhỏ để điền tên nhóm, trường và cuộc thi, không tự bịa tên. Thiết kế hiện đại, đáng tin cậy, nền sáng hoặc xanh đậm vừa phải; minh họa một gateway kết nối cảm biến và đám mây bằng sơ đồ vector đơn giản. Không dùng hình ổ khóa sáo rỗng làm chủ đạo, không ghi số hiệu năng ở slide mở đầu, không thêm claim “đầu tiên”.

### Slide 2 — Vấn đề ứng dụng

**Mục tiêu nói:** đưa BGK từ bối cảnh smart-city đến yêu cầu kỹ thuật.

**Nội dung:** nhiều sensor stream đến rời rạc; cần xác thực nguồn/toàn vẹn; gateway hạn chế tài nguyên/năng lượng (không thể để CPU polling tốn điện 24/7) và phải chuyển phiên; plaintext sai xác thực phải bị chặn. Nêu cảm biến không khí, bãi xe, nước như **kịch bản mục tiêu**, không phải thiết bị đã demo.

**Lời nói:** “Vấn đề của gateway biên không chỉ là mã hóa nhanh; nó phải xử lý đúng nhiều luồng, không làm lộ dữ liệu giả mạo, và không đốt điện vô ích khi chờ gói tin.”

**Prompt tạo slide 2:**

> Tạo đúng **1 slide** bằng tiếng Việt giải thích bài toán ứng dụng của gateway IoT ở biên. Vẽ ba nguồn dữ liệu cảm biến (chất lượng không khí, bãi đỗ xe, chất lượng nước) đi vào một gateway rồi lên máy chủ. Ghi rõ đây là “kịch bản ứng dụng mục tiêu”. Nêu bốn yêu cầu ngắn: bảo vệ dữ liệu khi truyền; chuyển gọn giữa các luồng/khóa; không đưa plaintext ra ứng dụng nếu xác thực thất bại; tối ưu năng lượng khi gateway chờ gói tin rời rạc. Dùng hình khối dễ đọc, ít chữ, nhấn vào rủi ro packet bị sửa và lãng phí năng lượng khi polling. Không nói các cảm biến/ESP32 đã được tích hợp thực tế.

### Slide 3 — Ý tưởng cốt lõi

**Mục tiêu nói:** làm rõ cơ chế hai context, tránh hiểu nhầm song song.

**Nội dung:** CPU chọn context 0/1; hai bank giữ cấu hình bảo mật; start chốt context cho transaction; một accelerator xử lý transaction. Lợi ích kỳ vọng là giảm việc nạp lại cấu hình khi đổi luồng.

**Lời nói:** “Đa ngữ cảnh ở đây là giữ hai bộ cấu hình sẵn trong phần cứng và chọn một bộ cho lệnh tiếp theo; không phải hai lõi ASCON xử lý song song.”

**Prompt tạo slide 3:**

> Tạo đúng **1 slide kiến trúc ý tưởng** bằng tiếng Việt. Vẽ CPU RISC-V → thanh ghi chọn context → hai bank cấu hình bảo mật (Context 0, Context 1) → một ASCON engine dùng chung. Mũi tên `START` chốt context đang chọn cho transaction. Ghi chú nổi bật: “Hai context lưu cấu hình; một engine xử lý transaction tại một thời điểm.” Nêu lợi ích dự kiến: giảm thao tác nạp lại cấu hình khi chuyển luồng. Không vẽ hai engine song song, không khẳng định đã đo được mức tăng tốc nếu không có số liệu đối chứng.

### Slide 4 — Kiến trúc SoC EcoSecure Gateway

**Mục tiêu nói:** chứng minh đây là hệ thống SoC tích hợp đầy đủ chứ không chỉ là một lõi mật mã đứng lẻ.

**Nội dung:** Sơ đồ kiến trúc SoC tổng thể EcoSecure Gateway (Processor Subsystem RV32IM + I/DCache, AXI4 Interconnect, IMEM/DMEM, ASCON IP hai context + DMA, UART giao tiếp Host và các khối ngoại vi hệ thống). Làm rõ luồng điều khiển (MMIO) và luồng dữ liệu (DMA), không gắn nhãn là sơ đồ triển khai FPGA hiện hành.

**Lời nói:** “Đây là kiến trúc SoC tổng thể của EcoSecure Gateway: CPU điều khiển qua MMIO, DMA vận chuyển payload trực tiếp, AXI kết nối bộ nhớ IMEM/DMEM, còn UART là giao diện giao tiếp với host. Riêng khối mật mã dùng một engine với hai bank context xử lý tuần tự.”

**Prompt tạo slide 4:**

> Tạo đúng **1 slide sơ đồ kiến trúc SoC tổng thể** mang tiêu đề “Kiến trúc EcoSecure Gateway” bằng tiếng Việt. Sử dụng sơ đồ kiến trúc tổng thể (Processor RISC-V + I/DCache, AXI4 Interconnect, IMEM/DMEM, ASCON-AEAD 2 context + DMA, UART nối Host và các khối điều khiển/ngoại vi hệ thống). Tách 4 thẻ tóm tắt vai trò: CPU điều khiển MMIO, ASCON 2-context + DMA, AXI4 & Memory, UART giao tiếp Host. Nhấn mạnh 2 luồng: Control Path (CPU → MMIO) và Data Path (`DMEM ↔ DMA ↔ ASCON ↔ DMEM`), kèm chú thích “một engine, chọn context, xử lý transaction tuần tự”. Không gán sơ đồ mở rộng này là cấu hình đang chạy trên board FPGA.

### Slide 5 — Vi kiến trúc Bộ tăng tốc ASCON Đa ngữ cảnh (`ASCON_IP_TOP`)

**Mục tiêu nói:** mở sâu bên trong khối mật mã (dùng hình `Ascon_RTL` đã vẽ trong Draw.io) để chứng minh thiết kế vi kiến trúc phần cứng thực thụ từ CRF, Sponge Datapath 320-bit đến cổng chặn Fail-Closed và FSM.

**Nội dung:** (Chèn hình `Ascon_RTL` ở trung tâm/bên trái) + 4 điểm nhấn vi kiến trúc:
1. **CRF 2 Bank & Active-Context Latch (`ascon_axi_slave`):** `BANK_0`/`BANK_1` kèm xóa khóa `Zeroize`; xung `start_fire` chốt cứng `ctx_active` + `SNAPSHOT` FF để cô lập giao dịch đang chạy.
2. **Sponge Datapath 320-bit dùng chung (`ascon_CORE`):** `INITIALIZATION`, `DATAPATH` (`pad 0x01`, `ENC/DEC XOR`), `STATE_MUX` 6 ngõ vào, `STATE_REG (x0..x4)` và khối hoán vị `PERMUTATION` (`p^12 / p^8`: `ConstAdd` → `64× 5b S-Box` → `Linear Diff Σ0..4`).
3. **Cổng Fail-Closed & Watchdog:** dữ liệu giải mã giữ trong `plain_pending / Auth SRAM`, chỉ mở qua `FC MUX` ra `PTEXT / DMA WR_FIFO` khi `tag_match == 1`; sai tag ép ngõ ra về `128'h0` và bật `o_tag_fail`.
4. **Hai FSM phối hợp:** `CONTROLLER FSM` (7 trạng thái thuật toán) và `DMA & FAIL-CLOSED RELEASE FSM` (quản lý luồng đọc/ghi burst và xả/xóa SRAM).

**Lời nói:** “Đi sâu vào bên trong khối ASCON, chúng em thiết kế đầy đủ ở mức thanh ghi và cổng logic: từ hai bank ngữ cảnh có chốt `SNAPSHOT` khi `START`, lõi hoán vị 320-bit dùng chung điều khiển bởi FSM 7 trạng thái, cho tới bộ đệm tạm `Auth SRAM` và MUX khóa đầu ra để đảm bảo nguyên lý fail-closed ngay trong phần cứng.”

**Prompt tạo slide 5:**

> Tạo đúng **1 slide kỹ thuật vi kiến trúc** mang tiêu đề “Vi kiến trúc Bộ tăng tốc ASCON Đa ngữ cảnh” bằng tiếng Việt. Dành khung lớn (65–70% diện tích) để chèn hình sơ đồ RTL `Ascon_RTL` của nhóm. Phần còn lại đặt 4 thẻ chú thích ngắn gọn khớp với 4 vùng trên hình: (1) Dual-Bank CRF + Active-Context Snapshot (chốt cấu hình khi `START`, hỗ trợ `Zeroize`); (2) Lõi Sponge 320-bit dùng chung (`State x0..x4` + `Permutation p12/p8` xử lý tuần tự); (3) Cổng Fail-Closed phần cứng (`Auth SRAM` + bộ so sánh Tag 128-bit, sai tag ép output về `0`); (4) Bộ đôi `Controller FSM` & `DMA Release FSM`. Thiết kế sắc nét, học thuật, dễ đối chiếu với hình vẽ.

### Slide 6 — Cơ chế Tiết kiệm Năng lượng Chờ (`ECO/WFI` & Clock-Gating)

**Mục tiêu nói:** giải thích rõ tại sao hệ thống vừa giữ được thông lượng DMA cao vừa tiết kiệm năng lượng mà không hề mâu thuẫn — nguyên lý **Race-to-Idle** (dùng hình `Eco_LowPower_RTL` trong Draw.io).

**Nội dung:** (Chèn hình `Eco_LowPower_RTL`) + 3 cơ chế cốt lõi:
1. **Nguyên lý Race-to-Idle (Tách 2 pha thời gian):** Pha có gói tin giữ nguyên xung nhịp cho `ASCON + DMA` để xử lý xong nhanh nhất; pha chờ giữa các gói tin cảm biến đưa CPU vào ngủ `WFI` thay vì polling 24/7.
2. **Đánh thức AON không mất byte & Glitch-Free ICG (`h3_aon_clock_reset_ctrl`):** Tín hiệu `uart_wake_req` / `!rx_fifo_empty` ở miền Always-On mở cổng clock trước khi CPU lấy mẫu (giữ 3 chu kỳ `wake_hold`); ở nhánh ASIC `gpdk045`, tế bào latch-ICG `TLATNTSCAX2` cắt hoàn toàn `clk_cpu` khi `WFI & quiescent` (kết hợp `40× TLATNCAX2` cho cổng SRAM).
3. **Đo kiểm minh bạch (`h3_power_manager`):** 4 bộ đếm phần cứng (`active_cycles`, `idle_cycles`, `ascon_busy_cnt`, `wake_count`) xuất trực tiếp qua MMIO và khớp VCD cho Joules/Vivado.

**Lời nói:** “Hai mục tiêu thông lượng cao và tiết kiệm năng lượng không mâu thuẫn vì diễn ra ở hai pha khác nhau: khi có gói tin, DMA và ASCON chạy toàn tốc để hoàn thành sớm; khi rảnh, chế độ ECO dùng lệnh WFI và tế bào latch clock-gating để ngắt xung nhịp vào CPU mà vẫn tự thức dậy không mất byte ngay khi UART có dữ liệu.”

**Prompt tạo slide 6:**

> Tạo đúng **1 slide kỹ thuật năng lượng thấp** mang tiêu đề “Cơ chế Tiết kiệm Năng lượng: Race-to-Idle (ECO/WFI & Clock-Gating)” bằng tiếng Việt. Chừa khung chính để chèn sơ đồ `Eco_LowPower_RTL` từ Draw.io. Nêu 3 ý chính rõ ràng: (1) Không đánh đổi tốc độ lấy công suất: giữ nguyên xung nhịp `ASCON + DMA` khi xử lý gói tin, chỉ ngắt hoạt động CPU trong khoảng chờ rời rạc; (2) Mạch đánh thức AON không mất byte (`uart_wake_req` + `3-cycle hold`) kết hợp tế bào `TLATNTSCAX2` dừng `clk_cpu` khi `WFI` và `40× SRAM-port ICG` (nhánh ASIC); (3) Bộ đếm phần cứng `h3_power_manager` đo đếm minh bạch chu kỳ `Active` vs. `Idle`. Tách bạch rõ hành vi WFI mức kiến trúc và số đo ICG pre-layout ASIC.

### Slide 7 — Luồng bảo mật và fail-closed

**Mục tiêu nói:** minh họa thuộc tính dễ hiểu và có demo.

**Nội dung:** nhận ciphertext+tag → ASCON giải mã vào vùng tạm → so sánh tag → hợp lệ: trả plaintext; không hợp lệ: trả `TAG_FAIL`, payload rỗng. Nhấn “không phát plaintext chưa xác thực”.

**Lời nói:** “Một lỗi tag không tạo ra một phản hồi chứa plaintext một phần; firmware trả trạng thái lỗi và payload dài bằng không.”

**Prompt tạo slide 7:**

> Tạo đúng **1 slide** giải thích giải mã fail-closed bằng sơ đồ 4 bước: (1) ciphertext và tag đi vào; (2) giải mã/kiểm tra trong accelerator; (3) nhánh tag đúng trả plaintext; (4) nhánh tag sai trả `TAG_FAIL`, payload length = 0. Dùng xanh cho thành công, đỏ cho lỗi; đặt biểu tượng chặn trên đường plaintext ở nhánh lỗi. Tiêu đề “Plaintext chỉ được công bố sau xác thực”. Ghi đây là hành vi đã xác nhận trên PYNQ-Z2 ở demo hiện tại. Không tuyên bố bảo vệ trước mọi tấn công vật lý hoặc side-channel.

### Slide 8 — Hiện thực và giao tiếp

**Mục tiêu nói:** giải thích vì sao lựa chọn có tính thực dụng.

**Nội dung:** firmware RISC-V; MMIO control; AXI DMA data path; UART framed packet/CRC16; host reference kiểm tra; ASCON-AEAD. Có thể gọi đây là datapath và control plane rõ ràng.

**Lời nói:** “Tách lệnh điều khiển khỏi luồng dữ liệu giúp CPU cấu hình, còn DMA chuyển payload; UART tạo đường demo có thể lặp lại.”

**Prompt tạo slide 8:**

> Tạo đúng **1 slide** mô tả đường triển khai thực tế: host/UART packet có CRC16 → firmware trên CPU RISC-V → MMIO điều khiển ASCON; dữ liệu lớn đi qua DMEM ↔ AXI DMA ↔ ASCON. Phân biệt bằng hai màu “control path” và “data path”. Ghi ASCON-AEAD, context 0/1 và host reference verification. Không gọi UART là đường đo throughput của DMA; không chèn số liệu chưa được chỉ rõ điều kiện.

### Slide 9 — Quy trình kiểm chứng thiết kế (DV: RTL → Xcelium → FPGA)

**Mục tiêu nói:** chứng minh độ tin cậy kỹ thuật chuẩn công nghiệp vi mạch (không chỉ code chạy thử đơn giản).

**Nội dung:** Sơ đồ 3 tầng kiểm chứng: (1) Unit & NIST Boundary (`74/74` ASCON NIST, `76/76` DMA, `60/60` UART, `68/68` AON/ICG); (2) SoC System Regression trên **Cadence Xcelium 23.09** (`19/19` groups PASS: Firmware DMA 1 KiB @250MHz, CPU WFI wake, Context switch, Fail-closed); (3) Hardware-in-the-loop trên **PYNQ-Z2** (20 MHz + Host Python verifier).

**Lời nói:** “Để đảm bảo thiết kế không lỗi logic khi đưa xuống phần cứng, nhóm thực hiện quy trình DV ba lớp từ test từng khối, mô phỏng toàn SoC trên Cadence Xcelium (19/19 nhóm đạt), đến kiểm chứng chéo với reference Python trên board PYNQ-Z2.”

**Prompt tạo slide 9:**

> Tạo đúng **1 slide kỹ thuật** bằng tiếng Việt trình bày quy trình kiểm chứng thiết kế (Design Verification - DV) cho SoC EcoSecure Gateway. Vẽ phễu hoặc 3 tầng kiểm chứng từ trái sang phải: Tầng 1 “Kiểm tra đơn vị & chuẩn NIST” (74/74 ASCON NIST, 76/76 DMA, 60/60 UART, 68/68 AON/ICG); Tầng 2 “Mô phỏng SoC trên Cadence Xcelium 23.09” (19/19 test groups PASS: Firmware DMA, WFI wake, Context 0/1, Tamper fail-closed); Tầng 3 “Kiểm chứng trên FPGA PYNQ-Z2” (20 MHz, UART CRC16, Host reference verifier). Phong cách kỹ thuật sạch, dùng icon tick xanh, nêu rõ đây là quy trình đảm bảo độ tin cậy trước khi tổng hợp ASIC/PD.

### Slide 10 — Hiện thực ASIC & Physical Design (RTL → Genus → Joules → PD)

**Mục tiêu nói:** khẳng định năng lực làm chủ toàn bộ flow vi mạch số từ RTL đến Physical Design (chứ không dừng ở mức FPGA/RTL).

**Nội dung:** Luồng ASIC 45nm (`gpdk045`, mục tiêu 250 MHz): RTL đóng băng (82 file) → **Cadence Genus** (`WNS +18.9 ps`, `TNS 0`, `76 SRAM macros`, `40 SRAM ICG + 1 CPU WFI ICG`) → **Cadence Joules** (VCD đối chứng giảm 98.21% CPU dynamic power khi WFI) → **Physical Design / Cadence Innovus** (Floorplan với 76 macro SRAM, Power Ring/Mesh, Placement, CTS kiểm tra nhánh ICG, Routing). Chừa một khung bên phải để chèn **ảnh Floorplan/Layout Innovus** của nhóm.

**Lời nói:** “Ngoài bản chạy FPGA, nhóm đã đưa thiết kế qua luồng ASIC 45nm ở tần số 250 MHz: tổng hợp trên Cadence Genus đạt timing sạch với 76 macro SRAM và 41 tế bào clock-gating, phân tích công suất trên Joules, và chuyển sang giai đoạn Physical Design trên Innovus để thực hiện Floorplan, CTS và Place & Route.”

**Prompt tạo slide 10:**

> Tạo đúng **1 slide kỹ thuật** bằng tiếng Việt về quy trình tổng hợp ASIC và Physical Design (PD) của EcoSecure Gateway trên công nghệ 45nm (`gpdk045`, 250 MHz). Bên trái vẽ sơ đồ luồng 4 bước theo chiều dọc hoặc ngang: (1) Frozen RTL (82 file); (2) Cadence Genus Synthesis (`WNS +18.9 ps`, `TNS 0`, `76 SRAM macros`, `41 ICG cells`); (3) Cadence Joules Power (`-98.21% CPU0 dynamic power` ở WFI idle, giữ nguyên DMA active); (4) Physical Design trên Cadence Innovus (Floorplan 76 SRAM macros, Placement, CTS audit ICG, Routing & Post-route STA). Bên phải chừa một khung trống rõ ràng ghi “[Chèn ảnh Layout / Floorplan Innovus của nhóm tại đây]”. Ghi chú rõ ràng đây là nhánh ASIC 250 MHz, tách biệt với số liệu FPGA PYNQ-Z2.

### Slide 11 — Kết quả tổng hợp đã chứng minh

**Mục tiêu nói:** đưa bằng chứng đa tầng (board FPGA, mô phỏng RTL hiệu năng, phân tích tối ưu năng lượng ASIC pre-layout) với đúng loại và phạm vi, kèm ảnh chụp report/CSV gốc, không trộn lẫn số liệu.

**Nội dung:** Cột 1 (Board PYNQ-Z2, 20 MHz — kèm ảnh `timing_impl.rpt` `WNS +6.150 ns` & log UART): boot/KAT, UART secure packet, hai context, encrypt/decrypt, tamper `TAG_FAIL` + 0 byte. Cột 2 (RTL simulation, 100 MHz — kèm bảng `ascon_dma_pipeline_tput.csv`): stress DMA 128 B–8 KiB; 2.844 Gbit/s @1KiB, 2.990 Gbit/s @8KiB. Cột 3 (ASIC 250 MHz — kèm `qor.rpt` `WNS +18.9 ps` & bảng Joules VCD): CPU0 dynamic power giảm 98.21% khi WFI idle (-4.88% toàn SoC), giữ nguyên chu kỳ DMA active.

**Lời nói:** “Mọi con số của nhóm đều đi kèm file báo cáo gốc từ công cụ: kết quả chạy thật trên PYNQ-Z2 20 MHz, bảng stress DMA mô phỏng 100 MHz, và báo cáo Genus/Joules 250 MHz đối chứng chế độ ECO/WFI — hoàn toàn tách biệt, không gộp lẫn.”

**Prompt tạo slide 11:**

> Tạo đúng **1 slide kết quả** với ba cột tách biệt rõ ràng, mỗi cột chừa một ô nhỏ để đính kèm ảnh chụp log/report gốc. Cột 1 “Đã chạy trên PYNQ-Z2 (20 MHz)”: boot/KAT, hai context, encrypt/decrypt, `TAG_FAIL` 0 byte + ô đính kèm `timing_impl.rpt (WNS +6.150 ns)`. Cột 2 “RTL simulation (100 MHz)”: DMA stress 128 B–8 KiB; 1 KiB = 2.844 Gbit/s; 8 KiB = 2.990 Gbit/s + ô đính kèm `ascon_dma_pipeline_tput.csv` (nhãn “mô phỏng, không phải board throughput”). Cột 3 “ASIC Pre-layout 250 MHz (Genus/Joules)”: `WNS +18.9 ps`, CPU0 dynamic power giảm 98.21% ở WFI idle (-4.88% toàn SoC) + ô đính kèm `qor.rpt` (nhãn “pre-layout, không phải công suất board FPGA”).

### Slide 12 — Tính mới và đóng góp

**Mục tiêu nói:** trả lời “mới ở đâu?” — nổi bật sự đồng tối ưu giữa **đa ngữ cảnh**, **fail-closed** và **năng lượng chờ (ECO/WFI)** mà không claim “first”.

**Nội dung:** 4 đóng góp hệ thống: (1) hai bank context + active-context latch trong SoC RISC-V; (2) DMA tích hợp trên AXI giữ thông lượng ổn định; (3) giải mã fail-closed kiểm chứng từ IP đến UART/host; (4) chính sách `ECO/WFI` giảm tiêu thụ năng lượng khi chờ mà không hy sinh hiệu năng khi chạy. Nêu “đóng góp hệ thống/tích hợp”, không phải mật mã mới.

**Lời nói:** “Tính mới của đề tài nằm ở kiến trúc đồng tối ưu cho gateway: không chỉ có tốc độ DMA, mà còn chuyển ngữ cảnh gọn, fail-closed đầu ra và tiết kiệm năng lượng khi chờ.”

**Prompt tạo slide 12:**

> Tạo đúng **1 slide “Đóng góp của đề tài”** bằng tiếng Việt, chia bốn ô: (1) hai bank cấu hình bảo mật + active-context latch giúp đổi luồng gọn nhẹ; (2) ghép CPU RISC-V, ASCON, AXI DMA và UART thành gateway hoàn chỉnh; (3) kiểm soát giải mã fail-closed ở mức packet; (4) chế độ `ECO/WFI` (+ ICG ở nhánh ASIC) giảm tiêu thụ năng lượng chờ mà giữ nguyên thông lượng active. Thêm dòng trung thực: “Đóng góp thuộc kiến trúc/tích hợp và hiện thực; không đề xuất thuật toán mật mã mới.” Không dùng “đầu tiên trên thế giới”, không tự so sánh với paper khác.

### Slide 13 — Tính ứng dụng, giới hạn và kế hoạch

**Mục tiêu nói:** thể hiện đường triển khai thực tế, không che phần chưa xong.

**Nội dung:** mục tiêu gateway sensor → FPGA gateway → server; đã có board packet ngắn; còn board DMA 1/8KiB, WFI/ECO measurement, tần số cao, ESP32/dashboard. Nêu đây là kế hoạch tiếp theo.

**Lời nói:** “Nền tảng bảo mật packet đã demo; bước tiếp theo là xác nhận dữ liệu dài và tích hợp node cảm biến thật.”

**Prompt tạo slide 13:**

> Tạo đúng **1 slide** về tính ứng dụng và lộ trình. Bên trái vẽ luồng mục tiêu “sensor/MCU → EcoSecure Gateway trên PYNQ-Z2 → server/dashboard”. Bên phải chia “Đã chứng minh”: secure packet ngắn, context 0/1, tamper fail-closed trên board 20 MHz; “Đang hoàn thiện”: DMA 1/8 KiB trên board, đo ECO/energy trên board, tốc độ FPGA cao hơn, tích hợp ESP32/dashboard. Gắn nhãn các mục sau là “việc tiếp theo”, không phải kết quả đã đạt. Không biến roadmap thành claim hiện tại.

### Slide 14 — Kết luận và thông điệp

**Mục tiêu nói:** để BGK nhớ một câu.

**Nội dung:** “Gateway RISC-V bảo vệ dữ liệu cảm biến tại biên: chọn context theo luồng, chuyển payload bằng DMA, ngủ chờ tiết kiệm điện, chặn plaintext khi tag sai.” Ba bằng chứng ngắn: board demo, luồng DV/ASIC PD, hướng mở rộng.

**Lời nói:** “EcoSecure Gateway chứng minh một hướng tích hợp bảo mật và tiết kiệm năng lượng có thể demo được; tiếp tục hoàn thiện bằng đo đạc board và đối chứng công bằng.”

**Prompt tạo slide 14:**

> Tạo đúng **1 slide kết luận** cho bài thi bằng tiếng Việt. Câu lớn: “Chọn context theo luồng. Chuyển dữ liệu bằng DMA. Ngủ chờ tiết kiệm điện. Chỉ công bố plaintext khi tag hợp lệ.” Dưới đó đặt ba nhãn: “SoC RISC-V tích hợp (RTL → DV → PD)”, “Demo PYNQ-Z2 20 MHz”, “Mở rộng sang gateway cảm biến”. Dành một góc cho “Xin cảm ơn / Hỏi đáp”. Không thêm claim hiệu năng mới hay số chưa xuất hiện ở slide kết quả.

## Câu hỏi BGK có thể hỏi

**“Tính mới cụ thể là gì?”**  
“Đề tài đóng góp ở mức kiến trúc và hiện thực hệ thống: hai bank cấu hình để chọn context trong SoC RISC-V, kết hợp đường DMA và hành vi giải mã fail-closed được kiểm chứng từ accelerator tới packet UART. Chúng tôi không nhận là tạo thuật toán mật mã mới hay khẳng định novelty tuyệt đối khi chưa có khảo sát đối chiếu đầy đủ.”

**“Hai context có chạy đồng thời không?”**  
“Không. FPGA hiện tại có một CPU active và một ASCON engine dùng chung; hai bank cho phép giữ hai bộ cấu hình và chọn context cho transaction. Thiết kế hiện tại không claim hai phép mã hóa chạy song song.”

**“Gần 3 Gbit/s đã đo trên board chưa?”**  
“Chưa. Đó là throughput datapath trong RTL simulation với clock mô hình 100 MHz. Board PYNQ-Z2 đã chứng minh chức năng ở 20 MHz; DMA dài và throughput trên board còn là gate tiếp theo.”

**“Có chứng minh tiết kiệm điện không?”**  
“Có phân tích ASIC pre-layout dựa trên VCD và mô phỏng hoạt động WFI/ECO, nhưng chưa có đo năng lượng trực tiếp trên board hoặc silicon. Chúng tôi không trình bày số pre-layout như công suất board.”

**“Ứng dụng thật hiện ở đâu?”**  
“Hiện có gateway FPGA giao tiếp host qua UART và xác minh packet bảo mật. Kết nối ESP32/dashboard là bước mở rộng; cảm biến smart-city trong slide là use case mục tiêu.”

**“Vì sao dùng DMA?”**  
“DMA tách vận chuyển payload khỏi CPU, phù hợp với packet lớn và giữ CPU làm control plane. Tuy nhiên board demo packet ngắn và benchmark DMA simulation cần được phân biệt; chúng tôi chưa dùng số mô phỏng để tuyên bố throughput board.”

**“Nhóm đã kiểm chứng (DV) và làm Physical Design (PD) tới mức nào?”**  
“Về DV, thiết kế đã vượt qua regression trên Icarus/Verilator và 19/19 nhóm test trên Cadence Xcelium (bao gồm 74/74 vector biên NIST ASCON và 68/68 checks cho khối AON/ICG). Về ASIC/PD trên công nghệ 45nm (`gpdk045`) ở 250 MHz, nhóm đã hoàn tất tổng hợp trên Genus (`WNS +18.9 ps`, `76 SRAM macros`, `41 ICG cells`), phân tích công suất đối chứng trên Joules và bàn giao đầy đủ netlist/SDC/LEF/LIB/QRC sang Innovus để chạy Floorplan, CTS và Place & Route. Chúng tôi phân biệt rõ phần nào là pre-layout/handoff và phần nào là kết quả post-route thực tế khi trình bày.”

## Tài liệu đối chiếu trong repo

- `docs/00_PROJECT_SOURCE_OF_TRUTH.md` — nguồn chân lý kiến trúc và ranh giới claim.
- `docs/08_CURRENT_PHASE_STATUS.md` — trạng thái board, simulation, DMA, ECO.
- `docs/09_CLAIM_CLOSURE_AND_DEMO_ROADMAP.md` — các gate còn mở.
- `docs/report/EcoSecure_Gateway_Competition_Report.md` — báo cáo kỹ thuật và bảng bằng chứng.
- `h3_fpga/DEMO_STATUS.md` — demo FPGA.
- `h3_asic_pd/README.md` và `h3_asic/reports/H3_CPU_ICG_STAGEB_RESULT_20261017.md` — kết quả ASIC pre-layout riêng.
