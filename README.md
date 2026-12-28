# FFT Spectrum Analyzer trên FPGA, hiển thị qua VGA

Đề tài xây dựng bộ phân tích phổ âm thanh bằng biến đổi Fourier nhanh (FFT), xử lý trên FPGA và hiển thị kết quả trên màn hình VGA.

- **Sinh viên:** Lương Hải Anh – DT070102
- **Môn học:** Thực tập cơ sở 2
- **Giảng viên hướng dẫn:** ThS. Nguyễn Thanh Ngọc
- **Kit theo báo cáo:** Digilent Arty A7-100T

📄 **[Mở báo cáo đề tài (PDF)](<Báo cáo đề tài/FFT_VGA.pdf>)**

## Sơ đồ xử lý

```text
Âm thanh từ máy tính
        ↓
Python: lấy mẫu, chuẩn hóa và gửi qua USB-UART
        ↓
UART → bộ đệm 1024 mẫu → cửa sổ Hann
        ↓
FFT 1024 điểm → ước lượng biên độ và nén logarit
        ↓
Bộ nhớ phổ → VGA 640 × 480 @ 60 Hz
