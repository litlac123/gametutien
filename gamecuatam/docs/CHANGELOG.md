# NHẬT KÝ PHIÊN BẢN (CHANGELOG)

## [0.2.2] - 2026-12-18 — Thoát game sạch, Auto tránh Boss quá cấp
### Đã sửa
- Thoát game không còn "ObjectDB instances leaked at exit": AudioManager nhả 2 kênh âm thanh (AudioStreamGeneratorPlayback) và chờ luồng âm thanh dọn xong rồi mới thoát; đóng cửa sổ thì lưu game trước.
- Tab Linh Thú: đóng hoặc đổi tab thì hủy lượt "bấm lần nữa để thả".
- Auto không chạy đi đánh Boss vượt Cấp + 3 ở mọi bản đồ (Boss đuổi tới gần thì vẫn đánh trả).
- SmokeTest: sửa 2 hạng mục kiểm tra sai điểm (nhà gỗ, lòng suối Rừng Trúc), giờ đạt hết.
- Thêm `tests/AutoBossTest.tscn`, `tests/QuitTest.tscn`; mọi bài test gọi `AudioManager.shutdown_for_quit()` trước khi thoát.

## [0.2.1] - 2026-12-18 — Sửa lỗi Linh Thú
### Đã sửa
- Cho ăn linh thú đã chạm trần cấp (Cấp người chơi + 5) và đầy EXP không còn bị trừ Vàng / Thanh Linh Thảo; nút hiện "Đạt Trần Cấp".
- Phóng Sinh phải bấm 2 lần mới thả.
- Đảo Linh Thú: 65% quái mới sinh ở vùng hợp cấp người chơi, thú vượt Cấp + 5 đứng yên ngoài màn hình được dọn trước; Auto không chạy đi đánh thú vượt Cấp + 3 (chỉ đánh trả khi bị tấn công ở gần).
- Linh thú đi theo đường tìm đường của bản đồ (không xuyên nhà, rào, suối) và không đánh quái khi chủ đang ở khu an toàn.
- Auto hút đồ rơi xa bằng tầm đứng bắn, không còn sót đồ.
- Thêm `tests/PetBugTest.tscn` (21 hạng mục); `PetAutoPlayTest` nhận `-- --lv=8` và đếm thú Cấp 22+ gần tâm đảo.

## [0.2.0] - 2026-12-18 — Đảo Linh Thú & hệ thống Linh Thú
### Đã thêm
- Bản đồ mới **Đảo Linh Thú** (Cấp 8 – 30, mở ở Bản Đồ M): hòn đảo giữa biển, quảng trường an toàn ở giữa có Linh Thú Sư, Lửa Trại và Trận Pháp. Càng ra gần bờ thú càng mạnh.
- **20 loài linh thú** chia 4 phẩm: Phàm Thú, Linh Thú, Huyền Thú, Thần Thú (dữ liệu ở `data/pets/pets.json`).
- Hạ linh thú hoang có tỷ lệ xuất hiện **linh thú trưởng thành** (3%, bắt được 60%) hoặc **linh thú con** (6%, bắt chắc chắn). Phẩm càng cao càng hiếm, Tinh Anh gấp đôi. Bấm vào để thu phục, sau 45 giây thì nó bỏ đi.
- **Chuồng Linh Thú (P)**: tối đa 12 con. Linh thú con lớn dần khi đánh quái (+3 khi dắt theo, +1 khi ở chuồng) hoặc cho ăn bằng Vàng / Thanh Linh Thảo; đủ 100 điểm thì trưởng thành, tư chất cao hơn con bắt sẵn.
- Linh thú trưởng thành **xuất chiến**: đi theo và tự đánh quái quanh người chơi, nhận EXP để lên cấp (tối đa Cấp người chơi + 5). Phóng sinh nhận Linh Thạch. Sổ 20 loài ghi các loài đã bắt.
- Auto (T) tự chạy tới bắt linh thú vừa xuất hiện, tự cho con mạnh nhất xuất chiến; trên đảo ưu tiên đánh thú không quá Cấp + 3.
- Kiểm thử `tests/PetTest.tscn`, bot chơi thử `tests/PetAutoPlayTest.tscn`, chụp ảnh `tests/PetScreenshot.tscn`.

## [0.1.0] - 2026-12-16 — Bản Kết Hợp `lamgame` + `HUYỀN GIỚI – TU TIÊN KÝ` (Godot 4.4 MVP)
### Đã thêm
- Khởi tạo dự án Godot 4.4 hoàn chỉnh tại `gamecuatam/` với kiến trúc 11 Autoload tách biệt và dữ liệu thuần JSON trong `data/`.
- Chuyển giao toàn bộ tài nguyên đồ họa 2D Anime Isometric sắc nét từ `lamgame` (Nữ Cung Thủ chạy 8 khung hình, 7 NPC kiếm hiệp, 3 bộ Tileset Làng / Rừng Trúc / Hang Động Linh Thạch, 10 loài quái & 3 Boss khu vực).
- Lập trình cơ chế **Click-to-Move** (di chuyển, khoá mục tiêu tự bắn, tự chạy lại gần NPC/Cổng/Rương để tương tác) kết hợp chế độ **Tự động cày cuốc (Auto)** và thưởng **AFK**.
- Hoàn thiện hệ thống **9 Ô Trang Bị**, **7 Phẩm Chất**, **Cường Hóa + Ép Ngọc**, **Tu Luyện 5 Cảnh Giới + Kinh Mạch + Tâm Pháp**, **Nhiệm Vụ Cốt Truyện & Hội Thoại NPC**, và **Lưu/Tải 3 ô có sao lưu `.bak`**.
