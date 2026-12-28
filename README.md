# FFT Spectrum Analyzer trên FPGA, hiển thị qua VGA

Đề tài xây dựng bộ phân tích phổ âm thanh bằng biến đổi Fourier nhanh (FFT), xử lý trên FPGA và hiển thị kết quả trên màn hình VGA.

- **Sinh viên:** Lương Hải Anh – DT070102
- **Môn học:** Thực tập cơ sở 2
- **Giảng viên hướng dẫn:** ThS. Nguyễn Thanh Ngọc
- **Kit theo báo cáo:** Digilent Arty A7-100T

📄 **[Mở báo cáo đề tài (PDF)](<Báo cáo đề tài/FFT_VGA.pdf>)**

## Các thư mục mã nguồn

| Thư mục | File / nội dung | Chức năng |
|---|---|---|
| `vhdl/` | `top_fft_vga.vhd`, `uart_rx.vhd`, `hann_rom.vhd`, `mag_log_mapper.vhd`, `vga_spectrum.vhd` | RTL VHDL: kết nối hệ thống, nhận UART, tạo cửa sổ Hann, xử lý biên độ và xuất hình VGA. |
| `sim/` | `top_fft_vga_tb.vhd` | Testbench tạo dữ liệu kiểm thử và mô phỏng hoạt động của thiết kế. |
| `python/` | Chương trình Python gửi âm thanh | Thu/chuẩn hóa mẫu âm thanh và gửi dữ liệu tới FPGA qua USB-UART. |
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



