# HUYỀN GIỚI – TU TIÊN KÝ (`gamecuatam`)
**Engine:** Godot Engine 4.4 (`GDScript`)  
**Thể loại:** RPG 2D Isometric Cày Cuốc · Kiếm Hiệp – Tiên Hiệp · Click-to-Move  
**Ngôn ngữ mặc định:** Tiếng Việt 100%

Dự án **`gamecuatam`** là bản kết hợp hoàn chỉnh giữa toàn bộ kho tài nguyên đồ họa 2D Anime Isometric Kiếm Hiệp của dự án `lamgame` và kiến trúc hệ thống chuyên sâu của **Master Prompt: HUYỀN GIỚI – TU TIÊN KÝ**.

---

## 1. Hướng Dẫn Chạy Game Ngay Trên Windows (1 Cú Click)

Thư mục dự án đã tích hợp sẵn bộ chạy chính thức **Godot Engine 4.4 (`win64`)** tại `engine/` để bạn chạy ngay lập tức mà không cần cài đặt thêm:

- **Chơi game ngay:** Nhấp đúp vào **`CHOI_GAME.bat`** trong thư mục `d:\lamgame\gamecuatam\`.
- **Mở trình chỉnh sửa Godot 4.4 Editor:** Nhấp đúp vào **`MO_EDITOR_GODOT44.bat`** (hoặc mở Godot 4.4 của bạn → **Import** → chọn `d:\lamgame\gamecuatam\project.godot` → nhấn **F5**).

---

## 2. Cơ Chế Điều Khiển (Click-to-Move Chuẩn ARPG)

- **Chuột Trái xuống đất (hoặc giữ Chuột Trái):** Nhân vật chạy mượt 8 khung hình tới vị trí chỉ định.
- **Chuột Trái vào Quái / Boss:** Khóa mục tiêu (vòng đỏ dưới chân), tự chạy vào tầm cung và liên tục bắn tên từ đúng đầu mũi tên.
- **Chuột Trái vào NPC / Trận Pháp / Bia Đá Cổ / Lửa Trại / Rương Kho Báu:** Tự động chạy lại gần và mở hội thoại / kích hoạt.
- **Chuột Phải hoặc Phím `1`, `2`, `3`, `4`:** Thi triển 4 tuyệt kỹ Cung Thủ (*Xuyên Tâm Tiễn*, *Vạn Tiễn*, *Thiên Vũ Tiễn*, *Lướt Ảnh*).
- **Phím `Q` / `E`:** Sử dụng *Hồi Huyết Đan* (HP) / *Tụ Khí Đan* (MP).
- **Phím `T`:** Bật / Tắt **Tự Động Cày Cuốc (Auto)** (tự tìm quái, tự dùng kỹ năng, tự uống thuốc).
- **Phím `F`:** Tương tác nhanh với NPC hoặc vật thể gần nhất.
- **Phím tắt 8 cửa sổ:** `I` / `C` (Túi Đồ & 9 Ô Trang Bị) · `G` (Cường Hóa & Ngọc) · `K` (Kỹ Năng) · `U` (Tu Luyện Cảnh Giới/Kinh Mạch/Tâm Pháp) · `J` (Nhiệm Vụ) · `B` (Thương Hội) · `M` (Bản Đồ) · `ESC` (Hệ Thống & Lưu Game).

---

## 3. Kiểm Thử Tự Động & Hồ Sơ Tài Liệu (`docs/` & `tests/`)

- `tests/SmokeTest.tscn` (`tests/SmokeTest.gd`): Kịch bản kiểm thử tự động 50+ chốt kiểm tra toàn bộ vòng lặp MVP trên Godot 4.4.
- `tests/ScreenshotTest.tscn` (`tests/ScreenshotTest.gd`): Tự động chụp ảnh thực tế 6 màn hình tại `docs/screenshots/`.
- `docs/GDD.md`: Tài liệu thiết kế trò chơi (Game Design Document).
- `docs/ARCHITECTURE.md`: Kiến trúc 11 Autoload Singletons, EventBus & Data-Driven JSON.
- `docs/TASKS.md`: Danh sách hạng mục công việc theo lộ trình 11 giai đoạn.
- `docs/TESTING.md`: Hướng dẫn chạy thử & kết quả kiểm thử thực tế trên Godot 4.4.
- `docs/CHANGELOG.md`: Nhật ký phiên bản.
