# Hướng dẫn chuẩn: Đọc Spec thiết kế phần cứng và viết lại thành tài liệu .md

> **Đối tượng đọc file này:** Một AI khác (hoặc người viết tài liệu) được giao nhiệm vụ đọc một spec thiết kế (PDF, DOCX, hoặc ghi chú) cho một khối phần cứng / giao thức / IP bất kỳ, rồi viết lại thành một tài liệu `.md` có cấu trúc, nhất quán và có thể dùng làm tài liệu tham chiếu.
>
> File này **không gắn với một giao thức cụ thể**. Áp dụng được cho: giao thức bus (APB, AHB, AXI, SPI, I2C, UART…), IP (FIFO, ALU, CNN accelerator, memory controller…), khối RTL, tài liệu interface, hoặc đặc tả kiến trúc.

---

## 1. Nguyên tắc chung

1. **Trung thành với nguồn.** Mọi số liệu, tên tín hiệu, độ rộng, giá trị, hành vi phải lấy đúng từ spec gốc. Không tự suy diễn, không "sửa cho hợp lý".
2. **Không bịa.** Nếu spec không nói, ghi rõ "Chưa được quy định trong spec" thay vì điền giả định.
3. **Ghi lại mâu thuẫn, không tự chọn.** Mọi chỗ spec mâu thuẫn với chính nó, hoặc mơ hồ, đưa vào mục *Vấn đề cần làm rõ*.
4. **Diễn đạt lại, không sao chép.** Viết bằng lời của mình. Chỉ trích nguyên văn tên tín hiệu, giá trị, thuật ngữ kỹ thuật.
5. **Nhất quán thuật ngữ.** Một khái niệm dùng một tên xuyên suốt tài liệu. Nếu spec dùng nhiều tên (ví dụ Master/Requester), nêu một lần ở phần định nghĩa rồi dùng thống nhất.
6. **Ưu tiên khả năng tra cứu.** Người đọc thường tìm một tín hiệu, một thanh ghi, hoặc một trạng thái. Dùng bảng, mục đánh số, và tên nhất quán để tra nhanh.

---

## 2. Cấu trúc tài liệu chuẩn

Dùng cấu trúc này cho mọi spec. Bỏ mục nào spec không có, nhưng **không đổi thứ tự** và **ghi rõ** là bỏ.

```
0. Thông tin tài liệu (tên, phiên bản, tác giả, ngày, trạng thái)
1. Lịch sử phiên bản (Revision History)
2. Tổng quan
   2.1 Mục đích và phạm vi
   2.2 Thuật ngữ và định nghĩa
   2.3 Tài liệu tham chiếu
3. Tính năng (Features)
   3.1 Tính năng hỗ trợ
   3.2 Tính năng không hỗ trợ (nếu spec nêu)
4. Kiến trúc và sơ đồ khối
   4.1 Sơ đồ khối cấp cao
   4.2 Các thành phần chính và vai trò
   4.3 Quan hệ giữa các thành phần
5. Giao diện (Interface)
   5.1 Danh sách tín hiệu
   5.2 Tham số (parameter/property) và độ rộng
   5.3 Quy ước tín hiệu (active high/low, reset, clock)
6. Mô tả chức năng (theo từng khối)
   6.1 Khối A
   6.2 Khối B
   ...
7. Máy trạng thái (FSM) nếu có
8. Thanh ghi / Bản đồ địa chỉ nếu có
9. Hoạt động hệ thống (Operation / Timing)
   9.1 Kịch bản cơ bản
   9.2 Kịch bản đặc biệt (chờ, lỗi, reset…)
10. Xử lý lỗi và trường hợp biên
11. Ràng buộc và quy tắc sử dụng (constraint)
12. Phụ lục
   12.1 Bảng tóm tắt (cheat sheet)
   12.2 Từ điển thuật ngữ
   12.3 Vấn đề cần làm rõ / mâu thuẫn trong spec
```

---

## 3. Quy tắc viết từng phần

### 3.0. Thông tin tài liệu
- Tên khối/giao thức, phiên bản hiện tại, ngày, tác giả (lấy từ bìa spec).
- Trạng thái: Draft / Release.

### 3.1. Lịch sử phiên bản
Bảng có các cột: Phiên bản | Ngày | Nội dung thay đổi. Giữ đúng ngày và nội dung từ spec gốc.

### 3.2. Tổng quan
- Mục đích: một đến ba câu, nói khối làm gì và dùng ở đâu.
- Phạm vi: nêu rõ những gì tài liệu bao gồm và không bao gồm.
- Thuật ngữ: bảng hai cột (Thuật ngữ | Định nghĩa). Đưa vào mọi viết tắt xuất hiện trong tài liệu.

### 3.3. Tính năng
- Dạng danh sách gạch đầu dòng, mỗi dòng một tính năng, ngắn gọn.
- Nếu spec có tính năng đặt "tùy chọn" (optional) hoặc có tham số cấu hình, nêu rõ.

### 3.4. Kiến trúc
- Chèn sơ đồ khối (hoặc mô tả bằng ASCII/Mermaid nếu không có hình).
- Mỗi thành phần: tên, vai trò một câu, các tín hiệu chính liên quan.
- Mô tả quan hệ: ai khởi tạo, ai phản hồi, luồng dữ liệu theo chiều nào.

### 3.5. Giao diện (quan trọng nhất)
Bảng tín hiệu chuẩn, mỗi tín hiệu một dòng:

| Tín hiệu | Hướng | Nguồn | Độ rộng | Active | Mô tả |
|---|---|---|---|---|---|
| `CLK` | In | Clock source | 1 | Cạnh lên | Clock đồng bộ mọi transfer |
| `RST_N` | In | System | 1 | Thấp | Reset |

Quy tắc:
- **Hướng** (In/Out/Inout) và **nguồn** lấy từ spec. Nếu spec không ghi, để trống và đưa vào mục vấn đề.
- **Độ rộng**: nếu phụ thuộc tham số, ghi tên tham số (ví dụ `ADDR_WIDTH`) và giá trị mặc định nếu có.
- **Active**: ghi rõ mức tích cực (high/low, cạnh lên/xuống).
- Tín hiệu có độ rộng 0 nghĩa là không tồn tại; ghi rõ điều kiện đó.
- Nếu có hai bảng (ví dụ "tín hiệu chuẩn" và "tín hiệu thực tế của thiết kế"), giữ cả hai và ghi chú khác biệt.
- Với tín hiệu gộp bit (bus), mô tả ý nghĩa từng trường bit trong bảng riêng.

### 3.6. Mô tả chức năng theo khối
Mỗi khối một mục con gồm:
- **Chức năng:** một đoạn ngắn.
- **Đầu vào / Đầu ra chính:** liệt kê.
- **Logic / Hành vi:** mô tả theo điều kiện: "Khi A và B thì C". Dùng dạng liệt kê điều kiện, không dùng văn xuôi dài.
- Nếu spec có sơ đồ logic, mô tả lại các đường tín hiệu chính bằng lời và tham chiếu số hình.

### 3.7. Máy trạng thái (nếu có)
- Bảng trạng thái: Trạng thái | Giá trị các tín hiệu đầu ra | Ghi chú.
- Bảng chuyển trạng thái: Từ | Điều kiện | Đến.
- Sơ đồ Mermaid `stateDiagram-v2` hoặc ASCII nếu cần.
- Ghi rõ trạng thái mặc định (reset), và trạng thái nào có thể kéo dài nhiều chu kỳ.
- Ghi rõ **quy tắc ổn định tín hiệu** (signal stability): tín hiệu nào không được đổi giữa các trạng thái.

### 3.8. Thanh ghi và bản đồ địa chỉ (nếu có)
- Bảng thanh ghi: Địa chỉ | Tên | Độ rộng | Quyền (RW/RO/WO) | Giá trị reset | Mô tả.
- Với từng trường bit (field): Bit | Tên | Quyền | Reset | Mô tả.
- Bản đồ địa chỉ: dải địa chỉ của từng khối/slave, và cách giải mã (bit nào chọn đích).
- Nếu địa chỉ có nhiều trường chức năng (ví dụ bit chọn slave, bit chỉ số, bit cấu hình), trình bày bằng bảng và hình.

### 3.9. Hoạt động hệ thống (Timing / Operation)
Đây là phần dễ sai nhất. Quy tắc:
- Mỗi kịch bản một mục: tên kịch bản, điều kiện bắt đầu, các pha, điều kiện kết thúc.
- Mô tả theo **từng chu kỳ** hoặc **từng pha**, không gộp.
- Dùng bảng timing theo chu kỳ khi có thể:

| Chu kỳ | CLK | TRANS | PSELx | PENABLE | PREADY | Ghi chú |
|---|---|---|---|---|---|---|
| 1 | ↑ | 1 | 00 | 0 | – | Bắt đầu transfer |
| 2 | ↑ | 0 | 01 | 0 | – | Pha SETUP |
| 3 | ↑ | 0 | 01 | 1 | 1 | Pha ACCESS, hoàn tất |

- Ghi ví dụ cụ thể từ spec (giá trị dữ liệu, địa chỉ) nếu spec có, để người đọc hiểu.
- Các kịch bản thường gồm: cơ bản (ghi/đọc), có chờ (wait), lỗi (error), reset, và back-to-back nếu giao thức có.

### 3.10. Xử lý lỗi và trường hợp biên
- Liệt kê từng điều kiện lỗi: điều kiện phát hiện | hành vi của thiết kế | tín hiệu báo lỗi.
- Các trường hợp biên: địa chỉ ngoài dải, dữ liệu không căn chỉnh, tín hiệu đồng thời mâu thuẫn, reset giữa transfer.
- Nếu spec không nêu hành vi, ghi "Chưa được quy định".

### 3.11. Ràng buộc và quy tắc sử dụng
Liệt kê các ràng buộc dạng "phải / không được":
- Ví dụ: "Tín hiệu X không được active khi Y."
- Ví dụ: "Hai bus phải cùng độ rộng."
Đây là phần người tích hợp cần đọc kỹ nhất, nên viết rõ và đánh số.

### 3.12. Phụ lục
- **Cheat sheet:** 5–10 quy tắc cốt lõi, ngắn, để tra nhanh.
- **Từ điển:** thuật ngữ, viết tắt, định nghĩa.
- **Vấn đề cần làm rõ:** xem mục 5 dưới đây.

---

## 4. Quy ước trình bày Markdown

- **Tiêu đề:** dùng `#` cho tên tài liệu, `##` cho mục lớn, `###` cho mục con. Đánh số theo spec gốc để đối chiếu.
- **Tên tín hiệu, giá trị, địa chỉ:** đặt trong backtick: `PADDR`, `32'h0000_0008`, `2'b01`.
- **Bảng:** dùng cho mọi danh sách có ≥ 3 thuộc tính.
- **Danh sách điều kiện:** dùng gạch đầu dòng, mỗi điều kiện một dòng, bắt đầu bằng "Khi", "Nếu", hoặc "Trong".
- **Sơ đồ:** ưu tiên Mermaid (`stateDiagram-v2`, `flowchart`, `sequenceDiagram`). Nếu không dùng được, dùng ASCII trong khối code.
- **Hình trong spec gốc:** tham chiếu bằng số hình (Figure X.Y) và mô tả ngắn nội dung, không chèn ảnh trừ khi người dùng yêu cầu.
- **Ghi chú quan trọng:** dùng blockquote `>` hoặc đánh dấu **Lưu ý:**.
- **Số liệu:** giữ nguyên đơn vị và định dạng (hex, bin, dec) của spec.

---

## 5. Mục "Vấn đề cần làm rõ"

Đây là mục bắt buộc nếu spec có bất kỳ điểm nào sau:

| Loại | Ví dụ |
|---|---|
| Lỗi chính tả tên tín hiệu | Tên viết sai so với bảng/hình khác |
| Mâu thuẫn số liệu | Độ sâu 1024 word nhưng địa chỉ max khác |
| Thiếu mô tả | Tính năng được nhắc trong lịch sử phiên bản nhưng không có nội dung |
| Mơ hồ hành vi | Không rõ ưu tiên khi hai tín hiệu cùng active |
| Khác biệt với chuẩn | Hành vi khác với giao thức chuẩn mà không nêu lý do |
| Thiếu định nghĩa | Tham số, bit, hoặc trạng thái không được giải thích |

Với mỗi mục, ghi:
- **Vị trí:** trang/mục/hình trong spec gốc.
- **Mô tả:** điểm gì mâu thuẫn hoặc thiếu.
- **Đề xuất:** cách hiểu có khả năng nhất, *có đánh dấu là suy đoán*.
- **Trạng thái:** Chưa xác nhận.

Không tự quyết định hành vi. Chỉ đề xuất.

---

## 6. Quy trình làm việc đề xuất

1. **Đọc hết spec một lần** để nắm cấu trúc, không viết gì.
2. **Lập danh sách** tên tín hiệu, tham số, thanh ghi, trạng thái từ bảng và hình. Đối chiếu tên giữa các bảng và hình.
3. **Viết khung** theo mục 2 (tiêu đề và mục con), chưa điền nội dung.
4. **Điền bảng giao diện** trước, vì các phần sau tham chiếu đến nó.
5. **Điền mô tả chức năng** từng khối, rồi FSM, rồi thanh ghi nếu có.
6. **Viết kịch bản vận hành** cuối cùng, vì nó dựa trên mọi thứ trước đó.
7. **Ghi mục vấn đề** trong khi làm, không để đến cuối mới nhớ.
8. **Kiểm tra chéo:**
   - Mọi tín hiệu trong bảng có xuất hiện trong mô tả và timing không?
   - Mọi trạng thái FSM có đường vào và đường ra không?
   - Số liệu (độ rộng, dải địa chỉ, số chu kỳ) có nhất quán giữa các mục không?
   - Ví dụ trong timing có khớp với quy tắc không?
9. **Rà soát độ trung thành:** đối chiếu từng con số và tên với spec gốc.

---

## 7. Checklist trước khi nộp

- [ ] Có đủ mục theo cấu trúc mục 2 (hoặc ghi rõ mục bị bỏ).
- [ ] Bảng giao diện có đủ: tên, hướng, nguồn, độ rộng, active, mô tả.
- [ ] Mọi tham số độ rộng đều được ghi tên và giá trị.
- [ ] Không có số liệu nào không truy được về spec gốc.
- [ ] FSM (nếu có) có trạng thái reset, đủ chuyển trạng thái, và quy tắc ổn định tín hiệu.
- [ ] Mỗi kịch bản vận hành có ít nhất một bảng hoặc danh sách theo chu kỳ.
- [ ] Có mục xử lý lỗi và trường hợp biên (hoặc ghi "chưa quy định").
- [ ] Mọi mâu thuẫn, lỗi chính tả, và mơ hồ đều nằm trong mục vấn đề cần làm rõ.
- [ ] Thuật ngữ nhất quán xuyên suốt; viết tắt đều có trong từ điển.
- [ ] Không có đoạn nào sao chép nguyên văn dài từ spec.
- [ ] Phiên bản và ngày khớp với spec gốc.

---

## 8. Mẫu tiêu đề và ví dụ ngắn

```markdown
# [Tên khối/giao thức] — Design Specification

**Phiên bản:** X.Y  |  **Ngày:** DD/MM/YYYY  |  **Tác giả:** ...  |  **Trạng thái:** Draft/Release

## 1. Lịch sử phiên bản
| Phiên bản | Ngày | Nội dung |
|---|---|---|
| X.Y | ... | ... |

## 2. Tổng quan
### 2.1 Mục đích và phạm vi
...
### 2.2 Thuật ngữ và định nghĩa
| Thuật ngữ | Định nghĩa |
|---|---|
| ... | ... |
```

---

## 9. Ghi chú cho AI thực hiện

- Khi nhận spec mới, **bắt đầu bằng mục 6 (quy trình)** và **kiểm tra bằng mục 7 (checklist)** trước khi trả kết quả.
- Nếu spec quá dài, làm từng mục một và báo cho người dùng tiến độ, không cố gắng viết một lần.
- Nếu spec không có một mục nào trong cấu trúc, ghi rõ "Không có trong spec gốc" thay vì bỏ im lặng.
- Khi không chắc một chi tiết, ưu tiên ghi vào mục vấn đề hơn là đoán.
- Giữ giọng văn kỹ thuật, ngắn gọn, khách quan. Tránh lời khen, lời rào đón, và câu văn dài không cần thiết.
