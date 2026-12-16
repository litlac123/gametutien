# DANH SÁCH CÔNG VIỆC & LỘ TRÌNH (TASKS) — HUYỀN GIỚI: TU TIÊN KÝ

## Trạng Thái Triển Khai MVP (Phiên bản 0.1.0 — Godot 4.4)
- [x] **Giai đoạn 1 — Khởi tạo dự án:** Tạo `project.godot` chuẩn Godot 4.4, cây thư mục module hoá, tài liệu GDD & Kiến trúc.
- [x] **Giai đoạn 2 — Nhân vật Nữ Cung Thủ Click-to-Move:** `CharacterBody2D`, di chuyển chuột trái (Click-to-Move) + hỗ trợ `WASD`, hoạt ảnh 8-frame Run + Idle + Attack + Hit + Lướt Ảnh, `Camera2D` bám mượt.
- [x] **Giai đoạn 3 — 3 Bản đồ Isometric:** `TileMapLayer` Isometric + `Y-Sort` cho *Tân Thủ Thôn (4 cổng Đông–Tây–Nam–Bắc)*, *Rừng Trúc Linh Khí*, *Hang Động Linh Thạch*.
- [x] **Giai đoạn 4 — Chiến đấu & Kỹ năng:** Đánh thường + 4 kỹ năng Cung thủ nâng cấp được (*Xuyên Tâm Tiễn, Vạn Tiễn, Thiên Vũ Tiễn, Lướt Ảnh*), 10 chỉ số (có Chính xác & Né tránh), chữ sát thương nổi.
- [x] **Giai đoạn 5 — Quái vật & Boss:** 10 loài quái + 3 Boss khu vực (*Hỏa Hồ, Cổ Thụ Yêu Vương, Băng Giao Ma Tướng*), AI State Machine 8 trạng thái, Spawner hồi sinh.
- [x] **Giai đoạn 6 — Vật phẩm, Trang bị 9 ô & Cường hoá/Ép ngọc:** 7 phẩm chất, túi đồ xếp chồng, khoá đồ, so sánh lực chiến, cường hoá bằng Vàng + Đá Cường Hoá, khảm & ghép Ngọc, Cửa hàng.
- [x] **Giai đoạn 7 — Cấp độ, Tu luyện Cảnh giới & Kinh mạch:** Level 1–30, 5 đại cảnh giới (*Luyện Khí → Hóa Thần*), khai thông 6 Kinh mạch & Tâm pháp.
- [x] **Giai đoạn 8 — Nhiệm vụ & 7 NPC:** Hội thoại tiếng Việt, chuỗi nhiệm vụ cốt truyện Cổ Ngọc Huyền Giới & nhiệm vụ phụ/săn boss, bảng theo dõi trên HUD.
- [x] **Giai đoạn 9 — Auto/AFK & Lưu/Tải an toàn:** Chế độ Auto cày cuốc (`Phím T`), tính thưởng AFK ngoại tuyến có giới hạn, Lưu/Tải 3 ô nhân vật kèm file sao lưu `.bak`.

## Lộ Trình Giai Đoạn Tiếp Theo (0.2.0+)
- [ ] **Giai đoạn 10 — Mở rộng nội dung:** Hoàn thiện bộ hoạt ảnh cho 3 nghề *Kiếm Khách, Pháp Sư, Chiến Binh*; mở khoá 3 bản đồ cấp cao (*Ma Vực, Tiên Sơn, Cấm Địa*); thêm Linh Thú đi theo & Thú Cưỡi, Nghề phụ Câu cá / Luyện đan.
- [ ] **Giai đoạn 11 — Tối ưu & Đóng gói:** Cân bằng sâu đường cong kinh tế cấp 30–70, thêm nhạc nền `.ogg` riêng từng vùng, xuất bản gói cài đặt Windows `.exe`.
