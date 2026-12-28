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
## Chức năng các khối trong hệ thống

Dữ liệu đi qua các khối theo thứ tự: nhận mẫu âm thanh → chuẩn bị mẫu → phân tích FFT → chuyển kết quả thành độ cao cột phổ → xuất hình VGA.

### 1. `python/` — Thu và gửi âm thanh từ máy tính

Chương trình Python lấy mẫu âm thanh, chuẩn hóa mẫu về định dạng mà thiết kế FPGA sử dụng, sau đó truyền dữ liệu đến kit qua USB-UART. Tốc độ truyền và tần số lấy mẫu cần khớp với cấu hình trong chương trình và RTL.

### 2. `uart_rx.vhd` — Nhận dữ liệu UART

Khối UART nhận từng byte mẫu từ máy tính theo giao thức nối tiếp, kiểm tra khung truyền rồi báo dữ liệu hợp lệ cho khối xử lý tiếp theo. Thiết kế sử dụng UART 1 Mbaud theo cấu hình của đề tài.

### 3. `hann_rom.vhd` — Tạo hệ số cửa sổ Hann

Các mẫu âm thanh được lưu thành một khung 1024 mẫu. Trước khi đưa vào FFT, khối này tạo hệ số cửa sổ Hann để nhân với từng mẫu. Cửa sổ Hann giúp giảm hiện tượng rò phổ khi phân tích một khung tín hiệu hữu hạn.

### 4. `xfft_0.xci` — IP FFT của Xilinx

Đây là file cấu hình IP FFT 1024 điểm, không phải module RTL do đề tài tự viết. IP thực hiện biến đổi FFT trên dữ liệu mẫu và cung cấp các thành phần thực, ảo cùng thông tin bin phổ cho khối xử lý tiếp theo. Cần dùng phiên bản Vivado tương thích để tạo hoặc tái tạo IP.

### 5. `mag_log_mapper.vhd` — Ước lượng và ánh xạ biên độ

Khối này dùng các thành phần thực và ảo của FFT để ước lượng độ lớn từng bin, sau đó ánh xạ kết quả sang giá trị 8-bit phù hợp với độ cao cột phổ trên màn hình. Cách ánh xạ theo thang logarit giúp thể hiện được tín hiệu có biên độ lớn nhỏ khác nhau.

### 6. Bộ nhớ phổ — Lưu dữ liệu để vẽ

Các giá trị phổ được lưu lại để khối VGA có thể đọc trong lúc quét màn hình. Vì tín hiệu đầu vào là thực, hệ thống tập trung xử lý và hiển thị 512 bin phổ đầu tiên của FFT 1024 điểm.

### 7. `vga_spectrum.vhd` — Quét màn hình và vẽ phổ

Khối VGA tạo tín hiệu đồng bộ ngang/dọc và màu ảnh theo vị trí pixel. Với mỗi bin, giá trị biên độ trong bộ nhớ được dùng để xác định chiều cao cột phổ hiển thị ở chế độ VGA 640 × 480 @ 60 Hz.

### 8. `top_fft_vga.vhd` — Kết nối toàn hệ thống

Đây là module đỉnh, nối UART, khối tạo cửa sổ Hann, IP FFT, khối ánh xạ biên độ, bộ nhớ phổ và bộ điều khiển VGA. Các cổng vào/ra của module này được liên kết với chân FPGA thông qua file constraint trong `constraints/`.

### 9. `constraints/` — Ánh xạ chân FPGA

File `.xdc` khai báo chân FPGA cho clock, reset, UART, LED và các tín hiệu VGA. Cần kiểm tra file này đúng với phiên bản kit đang sử dụng trước khi tổng hợp hoặc nạp thiết kế.

## Kiểm thử mô phỏng

`sim/top_fft_vga_tb.vhd` tạo clock và reset, gửi dữ liệu kiểm thử qua UART rồi quan sát các bin phổ. Kịch bản kiểm tra tập trung vào bin 32 (1000 Hz), bin 128 (4000 Hz) và bin 64 (mức nền). Kết quả mô phỏng giúp kiểm tra luồng dữ liệu và hành vi của thiết kế trước khi chạy trên kit.
