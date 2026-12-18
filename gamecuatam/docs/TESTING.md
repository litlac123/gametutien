# HƯỚNG DẪN CHẠY THỬ & KẾT QUẢ KIỂM THỬ (TESTING)

## 1. Cách Mở & Chạy Game Trên Windows (Godot Engine 4.4)
- **Cách 1 (Chơi ngay 1 cú nhấp chuột):** Nhấp đúp file `gamecuatam\CHOI_GAME.bat`.
- **Cách 2 (Mở Godot 4.4 Editor để xem/chỉnh sửa Scene & Code):** Nhấp đúp file `gamecuatam\MO_EDITOR_GODOT44.bat` (hoặc mở Godot 4.4 → **Import** → chọn `gamecuatam\project.godot` → nhấn **`F5`**).

## 2. Kiểm Thử Tự Động Bằng Engine Godot 4.4 Thật (`SmokeTest.tscn`)
Chạy lệnh kiểm thử tự động không giao diện:
```powershell
.\engine\Godot_v4.4-stable_win64_console.exe --headless --path . res://tests/SmokeTest.tscn
```
**Kết quả kiểm thử thực tế (50/50 hạng mục `[OK]`):**
- Khởi tạo 11 Autoload Singletons, nạp 10 bảng JSON, lát 2.083 ô `TileMapLayer` Isometric kín toàn bản đồ `3400×3400`.
- Click-to-Move di chuyển nhân vật, thi triển đủ 4 kỹ năng (*Xuyên Tâm Tiễn*, *Vạn Tiễn*, *Thiên Vũ Tiễn*, *Lướt Ảnh*).
- Tiêu diệt Quái thường, Quái Tinh Anh và Boss khu vực; nhận EXP lên cấp; rơi Vàng, Linh Thạch, Trang Bị và tự nhặt vật phẩm.
- Hoàn thành nhiệm vụ chính tuyến, nhận thưởng và tự mở khóa chương tiếp theo.
- Mặc/tháo 9 ô trang bị, cường hóa `+1`, ghép 3 ngọc lên bậc cao, khảm ngọc vào trang bị, bán đồ và dùng đan dược.
- Đột phá cảnh giới Tiên Hiệp, khai thông Kinh Mạch, tu luyện Tâm Pháp, phân bổ điểm Tiềm Năng.
- Mở đủ 8 phân hệ cửa sổ RPG + hộp thoại NPC Làng Kiếm Hiệp; dịch chuyển qua lại đủ 3 bản đồ (*Tân Thủ Thôn*, *Rừng Trúc Linh Khí*, *Sơn Cốc – Hang Động Linh Thạch*); bật/tắt Auto cày cuốc.
- Lưu game JSON (`user://saves/slot_X.json`), tạo bản sao lưu `.bak`, tải lại đúng tiến trình và tự động khôi phục từ `.bak` khi file lưu chính bị hỏng.

## 2b. Kiểm Thử Đảo Linh Thú
```powershell
.\engine\Godot_v4.4-stable_win64_console.exe --headless --path . res://tests/PetTest.tscn
.\engine\Godot_v4.4-stable_win64_console.exe --headless --fixed-fps 60 --path . res://tests/PetAutoPlayTest.tscn
```
- `PetTest`: 36 hạng mục (vào đảo, quái chia vùng theo cấp, bắt con/trưởng thành, bắt hụt, linh thú đánh quái, nuôi lớn, lưu/tải, tab Linh Thú, phóng sinh).
- `PetAutoPlayTest`: bot Cấp 12 bật Auto 8 phút trên đảo, in mỗi phút số quái hạ, linh thú xuất hiện, chuồng, sát thương linh thú, số lần chết và kẹt.

## 3. Ảnh Chụp Màn Hình Thực Tế (`docs/screenshots/`)
- `01_main_menu.png`: Màn hình chính (3 Ô Lưu & Khởi Tạo Nhân Vật).
- `02_village_hud.png`: Nội thành Tân Thủ Thôn với Trận Pháp Bát Quái, 7 NPC & HUD đầy đủ.
- `03_hunting_field.png`: Cổng Bắc & thảo nguyên săn thú luyện cấp ngoài cổng làng.
- `04_inventory_window.png`: Cửa sổ Nhân Vật, 10 chỉ số, 9 ô trang bị & Túi đồ.
- `05_bamboo_forest.png`: Bản đồ Rừng Trúc Linh Khí (suối trong, rừng trúc, Bia Đá Cổ).
- `06_crystal_cave.png`: Bản đồ Sơn Cốc – Hang Động Linh Thạch (tinh thể phát sáng, Lửa Trại, Trận Pháp).
- `10_dao_linh_thu.png`: Đảo Linh Thú, linh thú xuất chiến đi theo và 2 linh thú chờ thu phục.
- `11_linh_thu_tab.png`: Tab Linh Thú (P): chuồng, nuôi linh thú con, xuất chiến, sổ 20 loài.
