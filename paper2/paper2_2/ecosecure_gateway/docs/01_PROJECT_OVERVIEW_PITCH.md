# 01 - TỔNG QUAN DỰ ÁN & BÀI THUYẾT TRÌNH (PITCHING GUIDE)

## 1. Thông Tin Chung & Định Vị Dự Án

* **Tên đề tài kỹ thuật:** *Thiết kế SoC RISC-V Lõi Kép Tích Hợp Bộ Tăng Tốc Mã Hóa ASCON Đa Ngữ Cảnh Cho Secure Edge Gateway Tiết Kiệm Năng Lượng*
* **Tên thương mại / Dự thi:** **GreenEdge-ASCON: Ultra-Low-Overhead Multi-Context Crypto SoC for Smart-City IoT**
* **Chuẩn mật mã áp dụng:** Chuẩn quốc tế **NIST Lightweight Cryptography (NIST SP 800-232 - ASCON-128a AEAD)**.
* **Nền tảng vi kiến trúc:** Dual-Core RISC-V 32-bit (RV32IM), L1 Cache chuẩn MESI Coherency, Selective Coherent DMA, AXI4 Interconnect 3M x 6S.

---

## 2. Ứng Dụng Thực Tế: Smart-City Multi-Tenant Edge Gateway

Trong các hệ sinh thái IoT Đô thị Thông minh, một trạm Gateway tại biên (Edge Gateway) phải kết nối đồng thời với nhiều nhóm cảm biến/thiết bị khác nhau qua các phiên bảo mật độc lập:

| Context ID | Nhóm Cảm Biến | Ví Dụ Dữ Liệu | Đặc Thù Tải | Mục Đích Bảo Mật |
| :---: | :--- | :--- | :--- | :--- |
| **0** | **Air Quality (Chất lượng không khí)** | PM2.5, CO2, Nhiệt độ, Độ ẩm | Gói nhỏ (32B - 128B), gửi liên tục | Mã hóa bảo mật truyền thông |
| **1** | **Smart Parking (Bãi đỗ xe thông minh)** | Slot ID, trạng thái xe, Timestamp | Gói tin ngắt quãng, đổi phiên liên tục | Toàn vẹn và xác thực chống giả mạo |
| **2** | **Water Monitoring (Mạng lưới cấp nước)** | Độ pH, độ đục, áp lực đường ống | Gói tin định kỳ theo chu kỳ giám sát | Toàn vẹn dữ liệu đo lường |
| **3** | **Street Light (Chiếu sáng đô thị)** | Công suất tiêu thụ, lệnh Dim, lỗi | Lệnh điều khiển từ trung tâm | Xác thực nguồn gốc lệnh điều khiển |

---

## 3. Điểm Mới & Giá Trị Cốt Lõi (Novelty & Value Proposition)

```mermaid
graph TD
    subgraph Problem [Vấn đề của Single-Context truyền thống]
        P1[Nhận gói tin mới] --> P2[Reload 12 thanh ghi Key/Nonce/State]
        P2 --> P3[Mất 432 Cycles MMIO Reload]
        P3 --> P4[Nghẽn cổ chai, nóng chip, hao pin]
    end

    subgraph Solution [Giải pháp GreenEdge-ASCON của Nhóm]
        S1[Nhận gói tin mới] --> S2[Ghi 1 thanh ghi CONTEXT_SEL]
        S2 --> S3[Chỉ mất 1 Cycle RTL / 36 Cycles FW]
        S3 --> S4[Giảm 12x Overhead, Mã hóa đạt ~3 Gbps @ 100MHz]
    end
```

### 4 Đột Phá Kỹ Thuật Chính:
1. **Kiến trúc Multi-Context Hardware (CRF):**
   * Tích hợp Context Register File lưu trữ sẵn nhiều bộ Khóa/Nonce/Trạng thái.
   * Giảm thời gian chuyển ngữ cảnh từ **432 chu kỳ xuống 36 chu kỳ firmware (giảm 12 lần overhead điều khiển)**.
2. **Coherent DMA & MESI L1 Cache:**
   * ASCON DMA đọc/ghi trực tiếp bộ nhớ với cơ chế snoop cache MESI 2-way.
   * Cắt giảm toàn bộ thao tác phần mềm `FENCE`/`FLUSH`/`INVALIDATE`, tăng tốc hoàn thành gói tin **1.63x** dưới tải đồng thời.
3. **Pipelined Read-Ahead Accelerator:**
   * Tích hợp 2-entry 128-bit Read-Ahead Skid Buffer + ghép 2 nhịp 64-bit RD FIFO.
   * Thông lượng đạt **~2.99 Gbps @ 100MHz** (nhanh gấp **6.54x** so với CPU MMIO direct).
4. **Bảo mật Fail-Closed & Zeroization:**
   * Plaintext bị giữ chặt, chỉ xuất ra khi Tag xác thực AEAD chính xác.
   * Hỗ trợ lệnh Zeroize xóa sạch toàn bộ khóa trong 1 chu kỳ phần cứng.

---

## 4. Kịch Bản Thuyết Trình 30 Giây (30-Second Elevator Pitch)

> *"Kính thưa Ban Giám Khảo,*
> 
> *Trong các mạng IoT và Đô thị thông minh, một Edge Gateway phải xử lý đồng thời hàng nghìn luồng cảm biến. **Điểm nghẽn lớn nhất hiện nay là chip phải liên tục xóa và nạp lại Khóa/Ngữ cảnh mã hóa cho từng gói tin, làm tăng độ trễ và tiêu hao nhiều năng lượng.***
>
> *Dự án **GreenEdge-ASCON** của chúng em giải quyết triệt để bài toán này bằng SoC RISC-V lõi kép tích hợp bộ tăng tốc ASCON đa ngữ cảnh:*
> 1. **Nhanh hơn:** Giảm **12 lần chi phí chuyển ngữ cảnh** (từ 432 chu kỳ xuống 36 chu kỳ) và đạt thông lượng mã hóa **~3 Gbps ở 100MHz**.
> 2. **Xanh hơn (Green IC):** Kết hợp DMA nhất quán bộ nhớ (Cache-Coherent DMA) cắt giảm hoàn toàn các lệnh Flush cache lãng phí, giúp Gateway tiết kiệm điện năng để hoạt động bằng pin năng lượng mặt trời ngoài trời.
> 3. **Bảo mật chuẩn NIST:** Tuân thủ chuẩn mật mã nhẹ mới nhất **NIST ASCON-128a** với cơ chế bảo vệ khóa Fail-Closed ngay trên phần cứng.
>
> *Đây là giải pháp vi mạch hoàn chỉnh từ RTL đến ứng dụng, sẵn sàng triển khai trên FPGA cho các trạm Gateway thế hệ mới."*

---

## 5. Bộ Câu Hỏi & Trả Lời Tình Huống Với Ban Giám Khảo (Q&A Defense)

### Câu hỏi 1: "Tại sao không dùng AES hay SHA mà lại chọn ASCON?"
* **Trả lời:** ASCON là thuật toán giành chiến thắng tuyệt đối trong cuộc thi **NIST Lightweight Cryptography Standard (NIST SP 800-232)**. So với AES-GCM, ASCON vừa mã hóa vừa xác thực dữ liệu (AEAD) với chi phí tài nguyên phần cứng (LUTs/Gates) và công suất tiêu thụ thấp hơn rất nhiều, cực kỳ tối ưu cho các thiết bị biên IoT.

### Câu hỏi 2: "Multi-Context khác gì so với việc CPU tự lưu Key vào mảng RAM rồi load vào IP?"
* **Trả lời:** Nếu lưu ở RAM ngoài, mỗi lần đổi cảm biến, CPU phải chạy chuỗi lệnh load/store qua bus hệ thống mất ít nhất 12 lệnh ghi MMIO ($\approx 432$ chu kỳ) và gây nghẽn bus. Kiến trúc của nhóm lưu trực tiếp các bank context trong Context Register File (CRF) bên trong phần cứng ASCON; chuyển đổi chỉ mất 1 chu kỳ kích hoạt (`CONTEXT_SEL`), không phát sinh lưu lượng bus.

### Câu hỏi 3: "Dual-Core và Cache Coherency đóng góp gì vào bài toán này?"
* **Trả lời:** SoC lõi kép cho phép chia tải: Core 0 xử lý thu thập dữ liệu mạng/cảm biến, Core 1 điều phối ứng dụng. Nhờ cơ chế **MESI Snoop Bus và Coherent DMA**, khi ASCON DMA ghi dữ liệu mã hóa vào RAM, Core 1 đọc được ngay dữ liệu mới nhất mà không cần phần mềm phải gọi hàm Invalidate/Flush cache tốn hàng trăm chu kỳ.
