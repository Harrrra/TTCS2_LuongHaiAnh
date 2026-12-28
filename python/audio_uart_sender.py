import time
import numpy as np
import serial
import serial.tools.list_ports
from scipy.signal import resample_poly

try:
    import sounddevice as sd
    HAS_AUDIO = True
except ImportError:
    HAS_AUDIO = False

# ==============================================================================
# CẤU HÌNH HỆ THỐNG KHỚP VỚI KIẾN TRÚC RTL TRÊN KIT ARTY A7-100T
# ==============================================================================
BAUD_RATE   = 1_000_000   # 1 Mbaud, chuẩn 8N1 (10 us / byte)
FS_TARGET   = 32_000      # Tần số lấy mẫu mục tiêu: 32 kHz (dải tần 0..16 kHz)
N_FFT       = 1024        # Kích thước 1 khung mẫu: 1024 byte (chu kỳ 32 ms)
GAIN        = 1.5         # Hệ số khuếch đại số (chỉnh theo mức âm lượng nguồn phát)
COM_PORT    = None        # Để None để tự nhận diện cổng USB-UART của kit Arty A7

def find_arty_port():
    """Tự động tìm cổng COM của mạch cầu nối FTDI USB-UART trên kit Arty A7."""
    ports = serial.tools.list_ports.comports()
    for p in ports:
        desc = (p.description or "").upper()
        if "USB" in desc or "UART" in desc or "FTDI" in desc or "DIGILENT" in desc:
            return p.device
    return ports[0].device if ports else None

def quantize_and_pack(samples_float: np.ndarray, gain: float = 1.0) -> bytes:
    """
    Chuẩn hóa tín hiệu thực [-1.0, 1.0] sang định dạng 8-bit nhị phân lệch (0..255, tâm 128)
    khớp với phép trừ bù tâm s[n] = u[n] - 128 trong top_fft_vga.vhd.
    """
    scaled = np.round(127.0 * gain * samples_float) + 128.0
    clipped = np.clip(scaled, 0, 255).astype(np.uint8)
    return clipped.tobytes()

def generate_test_frame(frame_idx: int) -> np.ndarray:
    """
    Tạo khung tín hiệu đa tần chuẩn kiểm thử (1000 Hz + 4000 Hz + quét tần số động)
    khi chạy chế độ giả lập nguồn phát không cần card âm thanh.
    """
    t = (np.arange(N_FFT) + frame_idx * N_FFT) / FS_TARGET
    f_sweep = 500.0 + 3500.0 * (0.5 + 0.5 * np.sin(2.0 * np.pi * 0.25 * t[0]))
    sig = (
        0.55 * np.sin(2.0 * np.pi * 1000.0 * t) +     # Đỉnh cố định tại bin 32 (1000 Hz)
        0.25 * np.sin(2.0 * np.pi * 4000.0 * t) +     # Đỉnh cố định tại bin 128 (4000 Hz)
        0.20 * np.sin(2.0 * np.pi * f_sweep * t)      # Đỉnh di động kiểm tra đáp ứng thời gian thực
    )
    return sig

def stream_from_audio_loopback(ser: serial.Serial):
    """
    Thu âm thanh hệ thống ở 48 kHz (WASAPI loopback / Stereo Mix), lọc FIR chống chồng phổ
    hạ tần số lấy mẫu 48 kHz -> 32 kHz (tỷ số 2/3) và truyền liên tục từng khung 1024 byte.
    """
    fs_in = 48_000
    block_in = int(N_FFT * fs_in / FS_TARGET)  # 1536 mẫu @ 48 kHz -> 1024 mẫu @ 32 kHz

    # Tìm thiết bị thu loopback trên Windows (nếu hỗ trợ)
    device_idx = None
    extra_settings = None
    for idx, dev in enumerate(sd.query_devices()):
        name = dev["name"].lower()
        if dev["max_input_channels"] > 0 and ("loopback" in name or "stereo mix" in name):
            device_idx = idx
            break
    if device_idx is None and hasattr(sd, "WasapiSettings"):
        try:
            default_out = sd.default.device[1]
            device_idx = default_out
            extra_settings = sd.WasapiSettings(loopback=True)
        except Exception:
            device_idx = None

    print(f"[INFO] Bắt đầu thu âm thanh (fs_in={fs_in} Hz -> {FS_TARGET} Hz) và truyền UART {BAUD_RATE} bps...")
    with sd.InputStream(
        samplerate=fs_in,
        channels=1,
        dtype="float32",
        blocksize=block_in,
        device=device_idx,
        extra_settings=extra_settings,
    ) as stream:
        while True:
            t0 = time.perf_counter()
            indata, _ = stream.read(block_in)
            mono = indata[:, 0]

            # Lọc FIR đa pha chống chồng phổ và lấy mẫu lại tỷ số 2/3 (48 kHz -> 32 kHz)
            resampled = resample_poly(mono, up=2, down=3)[:N_FFT]

            # Đóng gói 1024 byte và gửi dồn qua UART (mất ~10.24 ms @ 1 Mbaud)
            payload = quantize_and_pack(resampled, gain=GAIN)
            ser.write(payload)
            ser.flush()

            # Đảm bảo khoảng nghỉ đường truyền > 5 ms để FPGA tự đồng bộ ranh giới khung
            elapsed = time.perf_counter() - t0
            if elapsed < 0.032:
                time.sleep(0.032 - elapsed)

def stream_synthetic_signal(ser: serial.Serial):
    """Phát luồng tín hiệu thử nghiệm chuẩn (1 kHz + 4 kHz + sóng quét) xuống kit Arty A7."""
    print(f"[INFO] Đang phát luồng tín hiệu chuẩn (1 kHz + 4 kHz + Sweep) qua {ser.port} @ {BAUD_RATE} bps...")
    frame_idx = 0
    while True:
        t0 = time.perf_counter()
        sig = generate_test_frame(frame_idx)
        payload = quantize_and_pack(sig, gain=0.95)

        # Truyền dồn 1024 byte trong ~10.24 ms, sau đó nghỉ ~21.76 ms (> 5 ms ngưỡng frame_sync)
        ser.write(payload)
        ser.flush()

        frame_idx += 1
        elapsed = time.perf_counter() - t0
        if elapsed < 0.032:
            time.sleep(0.032 - elapsed)

def main():
    port = COM_PORT or find_arty_port()
    if not port:
        raise RuntimeError("Không tìm thấy cổng COM của kit Arty A7-100T. Hãy kiểm tra cáp micro-USB.")

    print(f"[OK] Kết nối kit Arty A7-100T tại cổng {port} (Baudrate: {BAUD_RATE}, 8N1)")
    with serial.Serial(port=port, baudrate=BAUD_RATE, bytesize=serial.EIGHTBITS,
                       parity=serial.PARITY_NONE, stopbits=serial.STOPBITS_ONE, timeout=1) as ser:
        time.sleep(0.1)  # Chờ ổn định đường truyền UART
        try:
            if HAS_AUDIO:
                try:
                    stream_from_audio_loopback(ser)
                except Exception as e:
                    print(f"[WARN] Không mở được thiết bị thu âm hệ thống ({e}). Chuyển sang phát tín hiệu chuẩn.")
                    stream_synthetic_signal(ser)
            else:
                stream_synthetic_signal(ser)
        except KeyboardInterrupt:
            print("\n[STOP] Đã dừng truyền dữ liệu tới FPGA.")

if __name__ == "__main__":
    main()