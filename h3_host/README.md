# `h3_host` — Chương trình Host Python Giao tiếp & Kiểm chứng (`gateway_client.py`)

`gateway_client.py` là công cụ phía máy tính (Host) dùng để gửi các khung gói tin UART tới **EcoSecure Gateway** (trên board FPGA **PYNQ-Z2** ở tốc độ `115200 baud, 8N1`), sau đó tự động giải mã/đối chiếu kết quả **ciphertext** và **Tag 128-bit** với mô hình chuẩn **ASCON-AEAD128** tích hợp sẵn.

---

## 1. Thành phần trong Thư mục

- `gateway_client.py`: Chương trình chính hỗ trợ kiểm thử offline (`--dry-run`), mã hóa/giải mã trực tiếp, kiểm tra Fail-Closed (`--tamper-decrypt`), đọc bộ đếm PPA (`--metrics`), lặp nhiều gói với tăng Nonce (`--repeat`) và chế độ DMA (`--dma-length 1024/8192`).
- `run_gateway_client.ps1`: Script PowerShell hỗ trợ chạy nhanh trên Windows (COM port).
- `tests/`: Bộ unit test cho client và mô hình tham chiếu ASCON.

---

## 2. Yêu cầu Cài đặt

- Python 3.8+
- Chỉ cần cài `pyserial` khi kết nối vật lý tới board qua cổng UART/COM:
  ```bash
  pip install pyserial
  ```

---

## 3. Các Lệnh Kiểm thử Thông dụng

```bash
# Kiểm thử logic đóng gói & tham chiếu ASCON (không cần cắm board)
python3 h3_host/gateway_client.py --dry-run

# Mã hóa gói tin qua UART trên Linux / Windows
python3 h3_host/gateway_client.py --port /dev/ttyUSB0
python3 h3_host/gateway_client.py --port COM6 --stream 0 --timeout 5

# Giải mã hợp lệ & kiểm thử Fail-Closed (sửa 1 bit Tag -> bắt buộc trả TAG_FAIL, 0 byte data)
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --decrypt
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --tamper-decrypt

# Đổi chế độ nguồn PERF/ECO & đọc/xóa bộ đếm chu kỳ phần cứng (PPA Monitor)
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --power-mode perf
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --metrics
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --clear-metrics

# Kiểm thử luồng lặp 100 gói (tăng Nonce mỗi lần, test chu kỳ ngủ WFI -> đánh thức)
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --repeat 100 --inter-request-ms 100

# Kiểm thử chế độ DMA 1 KiB / 8 KiB (opcode 5 & 6)
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --dma-length 1024 --timeout 20
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --dma-length 8192 --decrypt --timeout 60
```

*(Lưu ý: Thời gian truyền UART 115200 bps được tách riêng khỏi thông lượng tính toán của DMA/lõi ASCON bên trong SoC).*
