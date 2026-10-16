# 05 - KẾ HOẠCH TRIỂN KHAI & DEMO TRÊN FPGA (FPGA DEPLOYMENT & DEMO PLAN)

## 1. Mô Hình Kết Nối Trình Diễn (Demonstration Setup)

Để gây ấn tượng mạnh với Ban Giám Khảo, kiến trúc demo được chia thành 2 phần:
1. **Laptop Host (Dashboard & Traffic Generator):** Giao diện đồ họa hiển thị luồng cảm biến thời gian thực và biểu đồ hiệu năng.
2. **Bo Mạch FPGA (Secure Edge Gateway SoC):** Thực thi SoC Dual-Core RISC-V + Multi-Context ASCON phần cứng thật.

```text
+-------------------------------------------------------------+
|                      LAPTOP / HOST                          |
|  [Python GUI Dashboard / Web Streamlit]                    |
|  - Sensor Traffic Generator (Air / Parking / Water / Light) |
|  - Real-time Cycles / Throughput Comparison Charts          |
|  - Tamper Injection & Zeroize Control Buttons               |
+------------------------------+------------------------------+
                               |
                   USB-UART (115200 / 921600 Baud)
                               |
+------------------------------v------------------------------+
|                   FPGA EVALUATION BOARD                     |
|  (Xilinx Artix-7 Basys3/Arty-A7 / Zynq / Intel DE10-Lite)   |
|                                                             |
|  [ SoC Top-Level Hardware ]                                 |
|  - Core 0 & Core 1 RISC-V                                   |
|  - L1 DCache MESI Coherent Snoop Bus                        |
|  - Multi-Context ASCON AEAD Accelerator (CRF 4-Context)      |
|  - Selective Coherent DMA Engine                            |
|                                                             |
|  [ On-Board Visual Indicators ]                             |
|  - LED[0]: Heartbeat Core 0       - LED[2]: Context ID [0]  |
|  - LED[1]: Heartbeat Core 1       - LED[3]: Context ID [1]  |
|  - LED[4]: DMA Active             - LED[7]: Tamper Alert!   |
+-------------------------------------------------------------+
```

---

## 2. Kịch Bản 3 Màn Trình Diễn Trực Tiếp (Step-by-Step Live Demo)

### 🎬 Màn 1: Trình diễn Đa Luồng Cảm Biến Đô Thị Thông Minh
1. **Thao tác:** Khởi chạy file `dashboard.py` trên Laptop.
2. **Diễn biến:**
   * Laptop gửi liên tục các gói tin từ 4 cảm biến (Air Quality, Parking, Water, Street Light) qua cổng USB-UART.
   * SoC trên FPGA nhận gói $\rightarrow$ Firmware gọi `ascon_select_context(sensor_id)` $\rightarrow$ DMA tự động mã hóa và xuất Tag xác thực $\rightarrow$ Gửi ngược về Laptop.
   * Trên Dashboard: 4 đồng hồ đo hiển thị giá trị cảm biến giải mã chính xác với nhãn xanh **"Authenticated & Encrypted (Context 0..3)"**.
   * Trên FPGA: Đèn LED Context `LED[3:2]` đổi trạng thái liên tục theo từng gói tin.

### 🎬 Màn 2: So sánh Trực Tiếp "Multi-Context vs Single-Context" (Điểm nhấn Kỹ thuật)
1. **Thao tác:** Gạt công tắc trên Dashboard từ **"Multi-Context Mode"** sang **"Legacy Single-Context Mode"**.
2. **Diễn biến:**
   * Ở chế độ Single-Context, firmware phải nạp lại toàn bộ 12 thanh ghi Key/Nonce qua MMIO.
   * **Hiệu ứng thị giác:** Biểu đồ chu kỳ (Cycles Counter) trên Dashboard nhảy vọt lên gấp **12 lần**, tốc độ xử lý gói tin (FPS) bị tụt rõ rệt.
   * Gạt lại sang **"Multi-Context Mode"**: Biểu đồ độ trễ tụt sâu xuống mức tối thiểu, FPS tăng vọt trở lại.

### 🎬 Màn 3: Thử nghiệm Tấn công Chỉnh sửa Dữ liệu & Tính Năng Fail-Closed
1. **Thao tác:** Nhấn nút **"Inject Tamper (Sửa 1 Byte)"** trên Dashboard.
2. **Diễn biến:**
   * Gói tin bị sửa đổi gửi xuống FPGA $\rightarrow$ ASCON Core phát hiện Authentication Tag không khớp.
   * Cơ chế **Fail-Closed phần cứng** lập tức khóa đường xuất Plaintext ra RAM/UART.
   * **Đèn LED đỏ `LED[7]` trên FPGA bật sáng** $\rightarrow$ Dashboard cảnh báo đỏ **"CRITICAL: Data Tampered - Packet Dropped"**.

---

## 3. Mã Nguồn Script Python Dashboard Mẫu (`host_dashboard.py`)

Lưu script này trên Laptop để kết nối và điều khiển FPGA qua UART:

```python
import serial
import time
import struct

# Cấu hình cổng COM kết nối FPGA
SERIAL_PORT = "/dev/ttyUSB1" # Hoặc "COM3" trên Windows
BAUD_RATE   = 115200

def main():
    try:
        ser = serial.Serial(SERIAL_PORT, BAUD_RATE, timeout=1)
        print(f"[HOST] Connected to GreenEdge-ASCON Gateway on {SERIAL_PORT}")
    except Exception as e:
        print(f"[HOST] Error opening port: {e}")
        return

    # Danh sách 4 nhóm cảm biến
    sensors = [
        {"ctx": 0, "name": "Air Quality", "data": b"PM2.5:18.5,CO2:420"},
        {"ctx": 1, "name": "Parking Slot", "data": b"Slot#42:OCCUPIED"},
        {"ctx": 2, "name": "Water Meter",  "data": b"pH:7.2,Turb:1.1NTU"},
        {"ctx": 3, "name": "Street Light", "data": b"DIM_LEVEL:80%,OK"}
    ]

    print("[HOST] Starting Smart-City Multi-Context Traffic Simulation...\n")
    
    for i in range(20):
        sensor = sensors[i % 4]
        ctx_id = sensor["ctx"]
        payload = sensor["data"]
        
        # Đóng gói frame: [Header: 0xAA] [Context_ID: 1B] [Length: 1B] [Payload]
        frame = bytearray([0xAA, ctx_id, len(payload)]) + payload
        
        start_time = time.perf_counter()
        ser.write(frame)
        
        # Đọc kết quả phản hồi từ FPGA: [0x55] [Context_ID] [Status: 0=OK, 1=Fail] [Tag: 16B]
        resp = ser.read(19)
        elapsed_us = (time.perf_counter() - start_time) * 1e6

        if len(resp) >= 3 and resp[0] == 0x55:
            status = "PASS (Authenticated)" if resp[2] == 0 else "FAIL (Tampered)"
            tag_hex = resp[3:].hex()
            print(f"[{sensor['name']:<12}] Ctx={ctx_id} | Status={status} | Tag={tag_hex[:8]}... | Latency={elapsed_us:.1f}us")
        else:
            print(f"[{sensor['name']:<12}] Ctx={ctx_id} | Response Timeout")
            
        time.sleep(0.2)

    ser.close()

if __name__ == "__main__":
    main()
```

---

## 4. Checklist Tổng Hợp Phần Cứng (FPGA Synthesis Checklist)

1. **Bộ công cụ:** Vivado (cho Xilinx Artix-7/Zynq) hoặc Quartus Prime (cho Intel Cyclone/DE10).
2. **File Top-Level:** Chọn `paper2/paper2_2/ecosecure_gateway/src/soc_hs.v` làm Top module.
3. **Clock Target:** 50 MHz – 100 MHz (Clock 100 MHz lý tưởng cho Artix-7 -1 speed grade).
4. **Ước tính tài nguyên FPGA (Estimated Resource Utilization):**
   * **LUTs:** $\approx 8,500 - 12,000$ LUTs (Bao gồm Dual-Core RV32IM, L1 Cache MESI và ASCON-CRF IP).
   * **Flip-Flops (FF):** $\approx 6,000 - 8,000$ FFs.
   * **BRAM:** $\approx 32 - 64$ BRAM blocks (cho 64KB IMEM + 64KB DMEM + Cache lines).
