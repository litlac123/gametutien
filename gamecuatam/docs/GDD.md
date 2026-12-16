# TÀI LIỆU THIẾT KẾ TRÒ CHƠI (GDD) — HUYỀN GIỚI: TU TIÊN KÝ

## 1. Tổng Quan Dự Án
- **Tên dự án:** HUYỀN GIỚI – TU TIÊN KÝ (`gamecuatam`)
- **Nền tảng & Engine:** Windows PC (mở rộng Android sau), **Godot Engine 4.4** (GDScript).
- **Góc nhìn & Đồ họa:** 2D Isometric 3/4, phong cách Anime Kiếm Hiệp – Tiên Hiệp Trung Hoa sắc nét (Cel-shading), sắp xếp chiều sâu `Y-Sort` chuẩn theo gót chân.
- **Cơ chế điều khiển chính:** **Click-to-Move** (chuột trái di chuyển / chọn mục tiêu bắn liên hoàn / tương tác NPC & vật thể; chuột phải hoặc phím `1-4` thi triển kỹ năng theo hướng chuột; `Q/E` dùng đan dược; `T` bật/tắt Tự động cày cuốc; vẫn hỗ trợ `WASD` song song khi muốn né chiêu tay).

## 2. Cốt Truyện Chính (8 Chương)
Người chơi xuất thân là một đệ tử ngoại môn tại **Tân Thủ Thôn**. Trong lần tiến vào di tích **Hang Động Linh Thạch**, nhân vật vô tình thức tỉnh **Cổ Ngọc Huyền Giới** — cổ vật có khả năng tụ linh khí, mở ký ức thượng cổ và chỉ điểm bí cảnh.
1. **Chương 1:** Dấu Ấn Cổ Ngọc tại Tân Thủ Thôn (săn thú ngoại thành, gặp Trưởng Lão).
2. **Chương 2:** Thử Thách Ngoại Môn (tiêu diệt Hỏa Hồ quấy nhiễu vùng biên).
3. **Chương 3:** Bước Vào Rừng Trúc Linh Khí (thu thập Linh Thảo, giải mã Bia Đá Cổ).
4. **Chương 4:** Khám Phá Sơn Cốc – Hang Động Linh Thạch (khai mở kho báu, chạm trán Băng Giao Ma Tướng).
5. **Chương 5–8 (Mở rộng):** Môn Phái Tranh Phong → Ma Vực Thức Tỉnh → Tiên Sơn Bí Cảnh → Đối Đầu Cổ Ma.

## 3. Hệ Thống Nghề Nghiệp (Kiến Trúc Mở 4 Nghề)
Toàn bộ thông số nghề nghiệp nằm tại `data/characters/classes.json`:
1. **Cung Thủ (Hoàn thiện đầy đủ trong MVP):** Tầm xa, tốc đánh & chí mạng cao, linh hoạt né đòn. Sử dụng bộ hoạt ảnh Sprite Sheet nữ cung thủ áo xanh ngọc bích.
2. **Kiếm Khách (Định nghĩa dữ liệu mở rộng):** Cận chiến tốc độ, combo kiếm khí.
3. **Pháp Sư (Định nghĩa dữ liệu mở rộng):** Nguyên tố diện rộng, khống chế băng/lôi.
4. **Chiến Binh (Định nghĩa dữ liệu mở rộng):** Thương pháp phòng ngự cao, sinh lực lớn.

## 4. Chỉ Số, Cấp Độ & Tu Luyện Cảnh Giới
- **Cấp độ MVP:** Level 1–30 (công thức EXP luỹ tiến cấu hình trong JSON, có thể mở lên 70+).
- **10 Chỉ số cốt lõi:** `HP` (Sinh lực), `MP` (Nội lực), `ATK` (Công kích), `DEF` (Phòng thủ), `CRIT` (Tỷ lệ chí mạng), `CRIT_DMG` (ST chí mạng), `ASPD` (Tốc độ đánh), `MOVE_SPEED` (Tốc chạy), `ACCURACY` (Chính xác), `EVASION` (Né tránh).
- **5 Đại Cảnh Giới Tu Tiên (`data/cultivation/realms.json`):**
  - *Luyện Khí* (Tầng 1–9) → *Trúc Cơ* → *Kim Đan* → *Nguyên Anh* → *Hóa Thần*.
  - Đột phá tiêu hao **Linh Thạch** & nguyên liệu; nếu thất bại không mất trang bị mà được **cộng điểm Chúc Phúc tăng tỷ lệ thành công** cho lần đột phá kế tiếp.
- **Kinh Mạch & Tâm Pháp:** Khai thông 6 mạch (*Nhâm, Đốc, Xung, Đới, Âm Duy, Dương Duy*) cộng thẳng chỉ số vĩnh viễn và kích hoạt Tâm Pháp chuyên biệt.

## 5. Bộ Kỹ Năng Nữ Cung Thủ (`data/skills/archer_skills.json`)
- **Tên Thường (Đánh cơ bản):** Bắn tên linh khí vào mục tiêu đã khoá.
- **Kỹ năng 1 — Xuyên Tâm Tiễn:** Mũi tên ánh sáng xuyên thẳng hàng loạt kẻ địch, sát thương lớn.
- **Kỹ năng 2 — Vạn Tiễn Tề Phát (Đa Tiễn):** Phóng loạt tên hình quạt quét sạch đám đông.
- **Kỹ năng 3 — Thiên Vũ Tiễn:** Triệu hồi trận pháp mưa tên trút xuống vùng chỉ định.
- **Kỹ năng 4 — Lướt Ảnh:** Lướt nhanh về hướng con trỏ chuột (miễn thương ngắn) và cường hoá 100% chí mạng cho các phát bắn tiếp theo.

## 6. Thế Giới & Bản Đồ (3 Khu Vực MVP + Mở Rộng 6 Khu)
1. **Tân Thủ Thôn (Lv 1–10):** Nội thành an toàn có **4 Cổng Đông – Tây – Nam – Bắc**, Trận Pháp Bát Quái và **7 NPC chức năng** (*Trưởng Lão, Chủ Thương Hội, Thợ Rèn, Y Nữ Dược Sư, Võ Sư, Chủ Quán Trà, Lính Gác*). Ngoài 4 cổng là bãi săn tân thủ (*Thỏ Yêu, Gà Rừng, Nhím Gai, Heo Rừng, Hươu Sao, Sói Yêu, Nhện Độc*) và **Boss Hỏa Hồ**.
2. **Rừng Trúc Linh Khí (Lv 10–20):** Rừng trúc, suối ngầm, Hoa Linh Thảo phát sáng, Bia Đá Cổ ban phúc, Cửa Hang Động, quái *Thanh Xà Yêu, Nhện Độc, Sói Yêu* và **Boss Cổ Thụ Yêu Vương**.
3. **Hang Động Linh Thạch – Sơn Cốc (Lv 20–30):** Nền đá nứt linh khí, tinh thể lam-tím phát sáng, Lửa Trại hồi phục, 2 Rương Kho Báu, Trận Pháp Rời Hang, quái *Thạch Quái Linh Thạch, Huyết Dực Ma Dơi* và **Boss Băng Giao Ma Tướng** (2 giai đoạn chiến đấu).
4. **Định nghĩa mở rộng trong dữ liệu:** *Ma Vực (35–50)*, *Tiên Sơn (50–70)*, *Cấm Địa (70+)*.

## 7. Trang Bị 9 Ô, 7 Phẩm Chất, Cường Hóa & Ép Ngọc
- **9 Ô Trang Bị:** Vũ khí, Mũ, Áo, Quần, Giày, Nhẫn, Dây chuyền, Ngọc bội, Pháp bảo.
- **7 Bậc Phẩm Chất:** Phổ thông → Tinh xảo → Hiếm → Sử thi → Truyền thuyết → Thần khí → Tiên khí.
- **Cường Hóa & Ép Ngọc:** Dùng Vàng + Đá Cường Hóa nâng cấp `+1..+15`; khảm 5 loại Ngọc (*Công, Thủ, Sinh Lực, Chí Mạng, Tốc Đánh*) và ghép 3 viên ngọc cùng cấp lên bậc cao hơn.
