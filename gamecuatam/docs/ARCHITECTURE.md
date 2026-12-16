# KIẾN TRÚC KỸ THUẬT GODOT 4.4 — HUYỀN GIỚI: TU TIÊN KÝ

## 1. Phân Tích Phụ Thuộc Hệ Thống (Dependency Graph)
Kiến trúc tuân thủ nguyên tắc **1 chiều từ trên xuống, thông báo ngược lên qua `EventBus` (Signals)** để không xảy ra phụ thuộc vòng tròn và sẵn sàng tách Server-authoritative khi nâng cấp Multiplayer:

```text
[Tầng UI: HUD, InventoryUI, CultivationUI, QuestUI, ShopUI, MapUI, DialogueUI]
        │ (gọi API)                             ▲ (nhận Signal)
        ▼                                       │
[Tầng Quản Lý Nghiệp Vụ (Managers): Player, Combat, Inventory, Equipment, Quest, Drop, Save]
        │                                       ▲
        ▼                                       │
[Tầng Thực Thể Scene (Actors & World): IsoWorld, TileMapLayer, PlayerBody, MonsterAI, BossAI, NPC, LootDrop]
        │
        ▼
[Tầng Hạt Nhân (Core Foundation): EventBus, DataManager (JSON Loader), AudioManager]
```

## 2. Danh Sách Autoload Singletons (11 Hệ Thống Tách Biệt)
1. `EventBus` (`scripts/core/EventBus.gd`): Trung tâm tín hiệu toàn cục (lên cấp, nhận vật phẩm, cập nhật máu/mana, tiến độ nhiệm vụ, thông báo toast/banner).
2. `DataManager` (`scripts/core/DataManager.gd`): Nạp và kiểm tra toàn bộ dữ liệu JSON trong `res://data/` khi khởi động.
3. `AudioManager` (`scripts/core/AudioManager.gd`): Tổng hợp âm thanh chiến đấu, nhặt đồ, lên cấp, đột phá cảnh giới bằng `AudioStreamGenerator` (hoạt động ngay cả khi chưa có file `.ogg` ngoài, dễ dàng thay bằng file âm thanh thật).
4. `PlayerManager` (`scripts/player/PlayerManager.gd`): Quản lý hồ sơ nhân vật, cấp độ, EXP, Vàng, Linh Thạch, Cảnh giới Tu luyện, Kinh mạch, Tâm pháp và tổng hợp 10 chỉ số.
5. `InventoryManager` (`scripts/inventory/InventoryManager.gd`): Quản lý túi đồ xếp chồng (stackable), lọc, sắp xếp, khoá vật phẩm, sử dụng đan dược, ghép ngọc.
6. `EquipmentManager` (`scripts/equipment/EquipmentManager.gd`): Quản lý 9 ô trang bị, sinh trang bị theo 7 phẩm chất, so sánh lực chiến, cường hoá và khảm ngọc.
7. `CombatManager` (`scripts/combat/CombatManager.gd`): Công thức sát thương, chính xác/né tránh, chí mạng, hiệu ứng kỹ năng và đạn đạo.
8. `DropManager` (`scripts/inventory/DropManager.gd`): Xử lý bảng rơi vật phẩm (`data/drop_tables/drop_tables.json`), vàng, linh thạch, đan dược, đá cường hoá và ngọc.
9. `QuestManager` (`scripts/quests/QuestManager.gd`): Quản lý nhiệm vụ Chính tuyến, Phụ tuyến, Hằng ngày, Săn Boss và hội thoại NPC mở khoá theo tiến trình.
10. `SaveManager` (`scripts/save_system/SaveManager.gd`): Lưu/Tải 3 ô nhân vật ra `user://saves/slot_X.json`, tự tạo bản sao lưu `.bak` chống hỏng dữ liệu và kiểm tra schema trước khi nạp.
11. `GameManager` (`scripts/core/GameManager.gd`): Quản lý trạng thái trò chơi (Main Menu / In-Game / Pause), chuyển bản đồ (`SceneManager`), hệ thống Auto cày cuốc & thưởng AFK khi quay lại game.

## 3. Kỹ Thuật Isometric, Click-to-Move & Y-Sort Trong Godot 4.4
- **Địa hình `TileMapLayer`:** `IsoMapBuilder.gd` khởi tạo `TileSet` hình thoi (`TILE_SHAPE_ISOMETRIC`, `TILE_LAYOUT_DIAMOND_DOWN`, kích thước `152×86`) trực tiếp từ các texture PNG đã tách nền trong `res://assets/maps/`.
- **Sắp xếp chiều sâu `Y-Sort`:** Node `EntitiesRoot` bật `y_sort_enabled = true`; mọi `Sprite2D` của Nhân vật, NPC, Quái, Boss, Nhà gỗ, Cổng làng, Rừng trúc, Cây cổ thụ đều đặt `offset` sao cho gốc `(0, 0)` của Node nằm đúng tại mặt đất/chân đế.
- **Click-to-Move thông minh:**
  - Nhấp chuột trái xuống mặt đất: Hiển thị vòng chỉ điểm đến, nhân vật chạy mượt 8 hướng và tự trượt qua vật cản (`CharacterBody2D.move_and_slide()`).
  - Nhấp chuột trái vào Quái/Boss: Đặt làm mục tiêu khoá (`locked_target`), tự di chuyển vào tầm bắn của Cung thủ rồi dừng lại bắn liên hoàn.
  - Nhấp chuột trái vào NPC / Trận pháp / Rương / Lửa trại: Tự chạy tới khoảng cách tương tác rồi kích hoạt hội thoại hoặc chức năng.
