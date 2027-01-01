# Kiri TH28 Pro Max — Native iOS Controller

Ứng dụng iOS native (viết bằng **SwiftUI + CoreBluetooth**) giúp kết nối và điều khiển trực tiếp quạt tản nhiệt sò lạnh **Kiri TH28 Pro Max** (`DS0A...`) qua Bluetooth Low Energy — **không cần WeChat Mini Program**.

## Tính năng

- Giao diện **Liquid Glass chuẩn native iOS 26+** (`GlassEffectContainer`, `.glassEffect`, `.buttonStyle(.glass)`) kết hợp nền chuyển sắc nhiệt động (hỗ trợ fallback đẹp mắt trên iOS 16–18)
- Tùy chọn chế độ **Sáng / Tối / Theo thiết bị** ngay trên thanh công cụ và trong Cài đặt
- Kết nối trực tiếp BLE (Nordic UART Service), hỗ trợ tự động kết nối lại khi mở app
- Hiển thị **nhiệt độ (`°C`)**, **công suất (`W`)** và **điện áp USB-PD (`V`)** thời gian thực
- **Bật / Tắt nguồn** và **Tắt đèn không làm phiền**
- 4 chế độ làm lạnh: **L1 (Thấp)**, **L2 (Trung bình)**, **L3 (Cao)**, **AI Smart**
- **Thanh trượt tốc độ quạt (`1% – 100%`)** và **Chế độ Ép xung (Overclock)**
- **6 chế độ đèn LED RGB** chuẩn theo phần cứng:
  - **Cầu vồng** (không có thanh trượt)
  - **Tài lộc / Chiến thắng / Tàu lượn / Nhịp thở** (thanh trượt **Tốc độ LED RGB `1% – 100%`**)
  - **Đơn sắc** (thanh trượt **Độ sáng LED `1% – 100%`** + chọn màu RGB tùy ý)
- Hiệu chỉnh nhiệt độ mặc định **-64°C (`0x40`)** khớp màn hình LED trên thân quạt (có thể tinh chỉnh thêm trong Cài đặt)

## Cách tải & cài đặt `.ipa` (không cần máy Mac)

1. Vào mục **Releases** ở cột bên phải (hoặc tab **Actions → Build Unsigned iOS IPA**) để tải file `KiriCooler.ipa`.
2. Cài lên iPhone bằng **SideStore**, **AltStore**, **Sideloadly** (trên Windows), hoặc chứng chỉ ký app (**ESign / Feather**).
3. Mở app, cấp quyền **Bluetooth**, thoát Mini Program trong WeChat (để quạt ngắt kết nối cũ), sau đó bấm **Kết nối** và chọn `DS0A...`.

## Giao thức BLE đã giải mã (Kiri TH28 Pro Max)

- **Service UUID (NUS):** `6E400001-B5A3-F393-E0A9-E50E24DCCA9E`
- **Write (Without Response):** `6E400002-B5A3-F393-E0A9-E50E24DCCA9E`
- **Notify:** `6E400003-B5A3-F393-E0A9-E50E24DCCA9E`
- **Định dạng gói tin:** `6A <CMD> <6-byte DeviceID> <LEN> 01 <SEQ> <TS_HI> <TS_LO> <DATA...> <CHK>`
  - Checksum `CHK = (0xFF - sum(payload[9..<end-1])) & 0xFF`
- **Bảng lệnh:**
  - `0xB1`: Đọc trạng thái quạt (nguồn, chế độ, nhiệt độ `raw - 64`, tốc độ quạt, điện áp `raw / 10 V`, công suất `W`)
  - `0xB4`: Bật/tắt nguồn (`0x01` / `0x00`)
  - `0xB5`: Đổi chế độ (`0x11` L1, `0x12` L2, `0x13` L3, `0x14` AI, `0x15` Tùy chỉnh)
  - `0xB6`: Tốc độ quạt (`0x01`–`0x64`, 1–100%; Overclock = `0x64`)
  - `0xB7`: Đèn RGB (`<brightness 0..100> <mode 1..6> <speed 1..100> [R G B]`; `brightness = 0` là tắt đèn)
  - `0xB9`: Đọc trạng thái đèn RGB (`[brightness, mode, speed, R, G, B]`)
