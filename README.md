# GridMate

Tweak tuỳ chỉnh màn hình chính và Dock cho iPhone jailbreak rootless (iOS 15–16, Dopamine / palera1n).

## Tính năng
- Số hàng, số cột màn hình chính; Dock 1–4 hàng, số cột tuỳ ý
- Kích thước icon 0.5–1.3x; tên app và số thông báo thu nhỏ theo
- Khoảng cách hàng/cột (màn hình chính và Dock), dời lưới lên/xuống
- Ẩn nền Dock, hiện tên icon Dock, ẩn tên icon màn hình chính
- Ẩn ô Tìm kiếm, ẩn chấm chuyển trang
- Số thông báo tối đa 99+
- Nút X trong đa nhiệm: đóng tất cả app (giữ app đang phát nhạc)
- Vuốt lên icon để mở app phụ (Zalo → Zalo 2…)
- Hiệu ứng chuyển trang: khối 3D, mờ dần, bay lần lượt, lật thẻ
- Gợn sóng + rung nhẹ khi chạm icon
- Khoá app bằng Face ID / mật mã iPhone, che app bị khoá trong đa nhiệm
- Tăng tốc hiệu ứng mở/đóng app, tắt màn hình chính thu nhỏ
- Lưu / khôi phục bố cục icon, khoá bố cục khi respring
- **Bảng chỉnh trực tiếp trên màn hình chính**: chạm 2 lần bằng 2 ngón
- Cử chỉ: chạm 2 lần vào chỗ trống để khoá máy, vuốt xuống để mở thông báo, vuốt 2 ngón xuống để mở Tìm kiếm

## Cài đặt
Tải `packages/GridMate_2.4.0_rootless.deb`, mở bằng Filza hoặc Sileo, rồi respring.
Cài đặt nằm ở **Cài đặt → GridMate**.

## Build
```sh
export THEOS=~/theos
make package FINALPACKAGE=1
```
Phụ thuộc: `mobilesubstrate` (ElleKit), `preferenceloader`.
