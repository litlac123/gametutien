# Huyền Thoại Săn Quái — Fantasy Action RPG

Tựa game Action-RPG cày cuốc trên nền tảng Web (HTML5 Canvas 2D + WebAudio + ES Modules), tách biệt rõ ràng từng hệ thống nghiệp vụ và dữ liệu cân bằng JSON.

## Cách Khởi Chạy
- Nhấp đúp vào **`CHOI_GAME.bat`** (tự bật máy chủ cục bộ Python và mở trình duyệt tại `http://localhost:8765`).
- Hoặc chạy lệnh trong thư mục dự án:
  ```bash
  python -m http.server 8765
  ```
  sau đó truy cập `http://localhost:8765`.

## Cấu Trúc Thư Mục
```text
lamgame/
├── index.html                 # Giao diện gốc & nạp ES Module entry point
├── CHOI_GAME.bat              # Trình khởi chạy nhanh 1-click
├── README.md                  # Tài liệu cấu trúc & hướng dẫn cân bằng game
├── assets/                    # Tranh nền & chân dung 3 hệ nhân vật
│   ├── title_bg.jpg
│   ├── warrior.jpg
│   ├── mage.jpg
│   └── archer.jpg
├── css/
│   └── style.css              # Chủ đề Fantasy tối-vàng kim & hiệu ứng HUD
├── data/                      # Dữ liệu cân bằng game thuần JSON (sửa & F5 để áp dụng ngay)
│   ├── classes.json           # Hệ nhân vật, chỉ số gốc, tăng trưởng, đường cong EXP & Tiềm năng
│   ├── monsters.json          # 24 loài quái, Trùm, 6 đại lục (zones) & tỉ lệ rơi đồ/Tinh anh
│   ├── items.json             # 6 phẩm chất, 6 ô trang bị, 14 dòng phụ, công thức cường hoá & cửa hàng
│   └── skills.json            # Thông số 12 kỹ năng (sát thương, mana, hồi chiêu, phạm vi, mô tả)
└── src/
    ├── main.js                # Khởi tạo, nạp toàn bộ JSON (DB.loadAll) & kết nối các hệ thống
    ├── core/
    │   ├── state.js           # Trạng thái runtime (G), kho dữ liệu (DB) & Bus liên kết
    │   ├── utils.js           # Tiện ích toán học, RNG có seed, hình học Canvas
    │   ├── audio.js           # Bộ tổng hợp âm thanh WebAudio
    │   └── game.js            # Vòng lặp game, thế giới, camera, chiếu sáng & render
    ├── graphics/
    │   ├── sprites.js         # Vẽ thủ tục nhân vật, 24 quái vật, cảnh vật, mặt đất & icon
    │   └── fx.js              # Hệ thống hạt, chữ sát thương, vệt chém, vòng ma pháp
    ├── systems/               # 6 Module nghiệp vụ độc lập
    │   ├── combat.js          # Chiến đấu, sát thương, đạn bay, hồi sinh & AI tự động cày
    │   ├── skills.js          # Kiểm tra mana/hồi chiêu, nâng cấp & hiệu ứng 12 kỹ năng
    │   ├── inventory.js       # Sinh vật phẩm, túi đồ, trang bị, cường hoá & nhặt đồ rơi
    │   ├── shop.js            # Cửa hàng trang bị, bình thuốc & Bảo Rương Gacha
    │   ├── monsters.js        # Sinh quái, Tinh anh, AI quái, triệu hồi & chiêu thức Trùm
    │   └── save.js            # Lưu/Tải 3 ô nhân vật, tự động lưu & Xuất/Nhập JSON
    └── ui/
        └── ui.js              # Màn hình chính, HUD, Tooltip & 5 Cửa sổ hệ thống
```

## Hướng Dẫn Chỉnh Cân Bằng Nhanh (Không Cần Sửa Code)
Mọi thông số cân bằng nằm trong thư mục `data/`:
- **Muốn quái khoẻ/yếu hơn hoặc chỉnh tỉ lệ rơi đồ:** Mở `data/monsters.json` chỉnh `scaling.hpFormula`, `scaling.atkFormula`, `scaling.drops`, hoặc `world.bossKillsRequired`.
- **Muốn tăng/giảm sức mạnh kỹ năng hoặc thời gian hồi chiêu:** Mở `data/skills.json` chỉnh `cd`, `mp`, `mult`, `params` của từng kỹ năng. Mô tả trong game sẽ tự cập nhật theo số mới.
- **Muốn chỉnh tỉ lệ ra đồ Thần Thoại, giá cường hoá hoặc giá cửa hàng:** Mở `data/items.json` chỉnh `rarities[].w`, `enhancement`, và `economy`.
- **Muốn chỉnh chỉ số 3 hệ nhân vật hoặc tốc độ lên cấp:** Mở `data/classes.json` chỉnh `levelCurve`, `statAllocation`, hoặc `classes.<tên>.base/grow`.
