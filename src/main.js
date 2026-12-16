// ===== Điểm khởi chạy ứng dụng (Entry Point — ES Modules + JSON Data Loader) =====
import { G, DB, Bus } from './core/state.js';
import { Game } from './core/game.js';
import { AudioSys } from './core/audio.js';
import { CombatSys } from './systems/combat.js';
import { SkillSys } from './systems/skills.js';
import { InventorySys } from './systems/inventory.js';
import { ShopSys } from './systems/shop.js';
import { MonsterSys } from './systems/monsters.js';
import { SaveSys } from './systems/save.js';
import { UI } from './ui/ui.js';

// Gắn Bus để các module hệ thống giao tiếp sạch với UI & Game mà không phụ thuộc vòng
Bus.ui = UI;
Bus.game = Game;

// Gắn vào window cho các sự kiện HTML & dễ kiểm thử cân bằng trong DevTools
Object.assign(window, {
  G, DB, Game, AudioSys, UI,
  CombatSys, SkillSys, InventorySys, ShopSys, MonsterSys, SaveSys,
});

async function bootstrap() {
  try {
    await DB.loadAll('./data');
    Game.init();
    UI.init();
  } catch (err) {
    console.error('Lỗi khởi động game:', err);
    const box = document.getElementById('slots-container');
    if (box) {
      box.innerHTML = `
        <div style="text-align:center; padding:24px; color:#ffb4b4; line-height:1.6;">
          <h3 style="color:#ffd76a; margin-bottom:8px;">⚠ Không thể nạp dữ liệu JSON (data/*.json)</h3>
          <p>Trình duyệt chặn tải ES Modules / JSON khi mở trực tiếp bằng giao thức <code>file://</code>.</p>
          <p style="margin-top:8px;">Hãy chạy file <b>CHOI_GAME.bat</b> trong thư mục game rồi mở <b>http://localhost:8765</b> nhé!</p>
          <small style="opacity:0.7; display:block; margin-top:10px;">Chi tiết: ${err.message}</small>
        </div>`;
    }
  }
}

window.addEventListener('load', bootstrap);
