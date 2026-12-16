// ===== Lõi Thế Giới Game: Vòng lặp, Khu vực, Camera, Ánh sáng & Vẽ (Render) =====
import { U, rr, ell, lg, rg } from './utils.js';
import { G, DB, Bus } from './state.js';
import { AudioSys } from './audio.js';
import { Sprites } from '../graphics/sprites.js';
import { FX } from '../graphics/fx.js';
import { CombatSys, Proj } from '../systems/combat.js';
import { SkillSys } from '../systems/skills.js';
import { MonsterSys } from '../systems/monsters.js';
import { InventorySys } from '../systems/inventory.js';
import { ShopSys } from '../systems/shop.js';
import { SaveSys } from '../systems/save.js';

export const Game = {
  _imgCache: {},

  init() {
    G.canvas = document.getElementById('game');
    G.ctx = G.canvas.getContext('2d');
    G.dark = U.makeCanvas(10, 10);
    G.darkCtx = G.dark.getContext('2d');
    G.light = (() => {
      const c = U.makeCanvas(128, 128), x = c.getContext('2d');
      const g = x.createRadialGradient(64, 64, 0, 64, 64, 64);
      g.addColorStop(0, 'rgba(0,0,0,1)');
      g.addColorStop(0.5, 'rgba(0,0,0,0.75)');
      g.addColorStop(1, 'rgba(0,0,0,0)');
      x.fillStyle = g; x.fillRect(0, 0, 128, 128);
      return c;
    })();

    window.addEventListener('resize', () => this.resize());
    this.resize();
    this.bindInput();

    let last = performance.now();
    const loop = (now) => {
      G.dt = Math.min(0.05, (now - last) / 1000);
      last = now;
      if (G.running) {
        if (!G.paused) this.update(G.dt);
        this.render();
        Bus.ui?.update();
      }
      requestAnimationFrame(loop);
    };
    requestAnimationFrame(loop);
  },

  resize() {
    G.dpr = Math.min(window.devicePixelRatio || 1, 1.5);
    G.W = window.innerWidth; G.H = window.innerHeight;
    G.canvas.width = G.W * G.dpr; G.canvas.height = G.H * G.dpr;
    G.canvas.style.width = G.W + 'px'; G.canvas.style.height = G.H + 'px';
    G.dark.width = Math.ceil(G.W / 2); G.dark.height = Math.ceil(G.H / 2);
    G.zoom = U.clamp(Math.min(G.W / 1280, G.H / 760) * 1.05, 0.75, 1.35);

    const v = U.makeCanvas(G.W, G.H), x = v.getContext('2d');
    const g = x.createRadialGradient(G.W / 2, G.H / 2, Math.min(G.W, G.H) * 0.35, G.W / 2, G.H / 2, Math.max(G.W, G.H) * 0.75);
    g.addColorStop(0, 'rgba(0,0,0,0)'); g.addColorStop(1, 'rgba(0,0,0,0.6)');
    x.fillStyle = g; x.fillRect(0, 0, G.W, G.H);
    G.vignette = v;
  },

  bindInput() {
    window.addEventListener('keydown', (e) => {
      if (e.target.tagName === 'INPUT' || e.target.tagName === 'TEXTAREA') return;
      const k = e.key.toLowerCase();
      G.keys[k] = true;
      if (!G.running) return;
      if (['1', '2', '3', '4'].includes(k) && !G.paused) SkillSys.cast(+k - 1);
      else if (k === 'q' && !G.paused) CombatSys.usePotion('hp');
      else if (k === 'e' && !G.paused) CombatSys.usePotion('mp');
      else if (k === 't') Bus.ui?.toggleAuto();
      else if (k === 'c' || k === 'i') Bus.ui?.open('char');
      else if (k === 'k') Bus.ui?.open('skills');
      else if (k === 'b') Bus.ui?.open('shop');
      else if (k === 'm') Bus.ui?.open('map');
      else if (k === 'f' && !G.paused) this.tryInteract();
      else if (k === 'escape') { if (Bus.ui?.modal) Bus.ui.close(); else Bus.ui?.open('menu'); }
      if (k.startsWith('arrow') || k === ' ') e.preventDefault();
    });
    window.addEventListener('keyup', (e) => { G.keys[e.key.toLowerCase()] = false; });
    window.addEventListener('blur', () => { G.keys = {}; G.mouse.down = false; });
    G.canvas.addEventListener('mousemove', (e) => { G.mouse.x = e.clientX; G.mouse.y = e.clientY; G.mouse.lastMove = performance.now(); });
    G.canvas.addEventListener('mousedown', (e) => {
      AudioSys.init();
      if (e.button === 0) {
        if (G.running && !G.paused && this.clickInteractable(e.clientX, e.clientY)) return;
        G.mouse.down = true;
      }
    });
    window.addEventListener('mouseup', () => { G.mouse.down = false; });
    G.canvas.addEventListener('contextmenu', (e) => e.preventDefault());
  },

  aim() {
    const p = G.player;
    const useMouse = !G.auto && performance.now() - G.mouse.lastMove < 4000;
    if (useMouse) return { x: G.mouse.wx, y: G.mouse.wy, ang: Math.atan2(G.mouse.wy - p.y, G.mouse.wx - p.x) };
    let best = null, bd = Infinity;
    for (const m of G.monsters) { if (m.dead) continue; const d = U.dist(p, m); if (d < bd) { bd = d; best = m; } }
    if (best && bd < 700) return { x: best.x, y: best.y - best.r * 0.5, ang: U.ang(p, best), target: best };
    return { x: p.x + Math.cos(p.facing) * 200, y: p.y + Math.sin(p.facing) * 200, ang: p.facing };
  },

  start(slot, data) {
    G.slot = slot; G.player = data;
    CombatSys.initRuntime(G.player);
    ShopSys.ensure();
    this.enterZone(G.player.zone, true);
    G.running = true; G.paused = false;
    Bus.ui?.showHUD();
    Bus.ui?.log(`Chào mừng <b>${data.name}</b> đến với thế giới <b style="color:#ffd76a">Huyền Thoại Săn Quái</b>!`);
    Bus.ui?.log('WASD di chuyển · 1-4 kỹ năng · Q/E bình thuốc · T tự động đánh');
    SaveSys.startAutoSave(20000);
  },

  enterZone(i, first) {
    const p = G.player; p.zone = i;
    const z = DB.ZONES[i], W = DB.WORLD_SIZE, wCfg = DB.monstersCfg.world;
    G.monsters = []; G.projs = []; G.loot = []; G.tele = []; G.timers = []; G.fx = []; G.parts = []; G.decals = []; G.texts = [];
    G.villageTiles = []; G.interactables = [];
    G.boss = null; G.zoneKills = 0;
    p.x = W / 2; p.y = z.theme === 'village' ? W / 2 + 105 : W / 2; p.dash = null;
    G.groundPat = G.ctx.createPattern(Sprites.ground(z), 'repeat');

    G.decos = []; G.flats = []; G.lights = [];
    if (z.theme === 'village') {
      this.buildVillage(W / 2, W / 2);
      for (let k = 0; k < 12; k++) MonsterSys.spawnPack();
      G.cam.x = p.x - G.W / G.zoom / 2;
      G.cam.y = p.y - G.H / G.zoom / 2;
      Bus.ui?.banner(z.name, '4 Cổng Đông–Tây–Nam–Bắc · Ra ngoài cổng săn Thỏ, Gà, Nhím, Heo, Hươu!', '#7dffcc', first ? 3.2 : 2.4);
      Bus.ui?.refreshZone();
      return;
    }

    if (z.theme === 'grass' || z.theme === 'forest') {
      this.buildSpiritForest(i, z);
      for (let k = 0; k < 9; k++) MonsterSys.spawnPack();
      G.cam.x = p.x - G.W / G.zoom / 2;
      G.cam.y = p.y - G.H / G.zoom / 2;
      const f = p.floors[i] || 0;
      Bus.ui?.banner(z.name, `Cấp quái ${z.lv + f * (wCfg.floorLvStep || 4)}+ · Tầng ${f + 1}`, '#ffffff', first ? 2.6 : 2.2);
      Bus.ui?.refreshZone();
      return;
    }

    if (z.theme === 'cave') {
      this.buildCrystalCave(i, z);
      for (let k = 0; k < 9; k++) MonsterSys.spawnPack();
      G.cam.x = p.x - G.W / G.zoom / 2;
      G.cam.y = p.y - G.H / G.zoom / 2;
      const f = p.floors[i] || 0;
      Bus.ui?.banner(z.name, `Phó Bản Linh Thạch · Quái Lv.${z.lv + f * (wCfg.floorLvStep || 4)}+ · Có Rương Kho Báu!`, '#8ae8ff', first ? 2.8 : 2.4);
      Bus.ui?.refreshZone();
      return;
    }

    const R = U.seeded(1000 + i * 17);
    const add = (type, x, y) => {
      const v = Math.floor(R() * 3), spr = Sprites.deco(type, v);
      const o = { type, x, y, spr };
      (spr.flat ? G.flats : G.decos).push(o);
      const L = { lava: [150, '#ff6a1a'], shroom: [110, '#7affe0'], voidcrystal: [120, '#d06aff'], ruin: [80, '#b26aff'], crystal: [90, '#bff4ff'], obsidian: [60, '#ff6a2a'] }[type];
      if (L) G.lights.push({ x, y: y - (spr.flat ? 0 : 30), r: L[0], c: L[1] });
    };
    for (let k = 0; k < 190; k++) {
      const x = 80 + R() * (W - 160), y = 80 + R() * (W - 160);
      if (U.d2(x, y, W / 2, W / 2) < 260 * 260) continue;
      add(z.deco[Math.floor(R() * z.deco.length)], x, y);
    }
    const tall = z.deco.filter(t => !['flower', 'bones', 'lava'].includes(t));
    for (let s = 0; s < W; s += 60) {
      for (const [x, y] of [[s, R() * 50], [s, W - R() * 40], [R() * 50, s], [W - R() * 50, s]]) {
        add(tall[Math.floor(R() * tall.length)], x + R() * 30, y);
      }
    }
    for (let k = 0; k < 9; k++) MonsterSys.spawnPack();
    G.cam.x = p.x - G.W / G.zoom / 2;
    G.cam.y = p.y - G.H / G.zoom / 2;
    const f = p.floors[i] || 0;
    Bus.ui?.banner(z.name, `Cấp quái ${z.lv + f * (wCfg.floorLvStep || 4)}+ · Tầng ${f + 1}`, '#ffffff', first ? 2.6 : 2.2);
    Bus.ui?.refreshZone();
  },

  buildVillage(cx, cy) {
    const W = DB.WORLD_SIZE;
    // 1. Lát kín 100% toàn bản đồ mở rộng (3400x3400) bằng lưới ô Isometric
    const tw = 152, th = 86;
    for (let gx = -36; gx <= 36; gx++) {
      for (let gy = -36; gy <= 36; gy++) {
        const sx = cx + (gx - gy) * (tw * 0.5);
        const sy = cy + (gx + gy) * (th * 0.5);
        if (sx < -tw || sx > W + tw || sy < -th || sy > W + th) continue;

        const dist = Math.hypot(sx - cx, sy - cy);
        const inNorthSouth = Math.abs(sx - cx) < 125;
        const inEastWest = Math.abs(sy - cy) < 110;
        let tile = 'tile_grass';

        if (dist < 220) tile = 'tile_stone';
        else if ((inNorthSouth && Math.abs(sy - cy) < 690) || (inEastWest && Math.abs(sx - cx) < 720)) tile = 'tile_stone';
        else if (dist < 630) tile = 'tile_dirt';
        else if (inNorthSouth || inEastWest) tile = 'tile_dirt';
        G.villageTiles.push({ x: sx, y: sy, tile, w: tw + 6, h: th + 6 });
      }
    }

    // 2. Trận Pháp Bát Quái trung tâm quảng trường
    G.flats.push({ kind: 'vimg', imgName: 'portal', x: cx, y: cy - 25, w: 230, h: 168 });

    const prop = (imgName, x, y, h, shadowR = 0) => G.decos.push({ kind: 'vimg', imgName, x, y, h, shadowR });
    const npc = (imgName, x, y, h, flipDefault = 1) => G.decos.push({ kind: 'npc', imgName, x, y, h, flipDefault });

    // 3. 4 Khu Kiến Trúc Nội Thành (Thương Hội, Lò Rèn, Y Quán, Võ Đường)
    prop('house',   cx - 385, cy + 190, 265, 95);
    prop('lantern', cx - 235, cy + 245, 128, 16);
    prop('jars',    cx - 275, cy + 275, 72, 26);

    prop('house',   cx + 385, cy + 190, 265, 95);
    prop('lantern', cx + 235, cy + 245, 128, 16);
    prop('rack',    cx + 278, cy + 278, 118, 28);

    prop('house',   cx - 385, cy - 210, 255, 92);
    prop('lantern', cx - 240, cy - 155, 128, 16);
    prop('forest/spirit_herb', cx - 280, cy - 125, 66, 16);
    prop('forest/spirit_herb', cx - 495, cy - 140, 62, 16);

    prop('house',   cx + 385, cy - 210, 255, 92);
    prop('lantern', cx + 240, cy - 155, 128, 16);
    prop('rack',    cx + 285, cy - 125, 116, 26);

    // 4. 4 CỔNG LÀNG ĐÔNG - TÂY - NAM - BẮC & Hàng Rào Tre Bao Quanh Nội Thành
    prop('gate',    cx,       cy - 585, 225, 65);
    prop('lantern', cx - 128, cy - 575, 128, 16);
    prop('lantern', cx + 128, cy - 575, 128, 16);

    prop('gate',    cx,       cy + 585, 225, 65);
    prop('lantern', cx - 128, cy + 595, 128, 16);
    prop('lantern', cx + 128, cy + 595, 128, 16);

    prop('gate',    cx - 635, cy + 10,  218, 62);
    prop('lantern', cx - 645, cy - 95,  125, 16);
    prop('lantern', cx - 645, cy + 105, 125, 16);

    prop('gate',    cx + 635, cy + 10,  218, 62);
    prop('lantern', cx + 645, cy - 95,  125, 16);
    prop('lantern', cx + 645, cy + 105, 125, 16);

    for (let k = 0; k < 3; k++) {
      prop('fence', cx - 230 - k * 125, cy - 565 + k * 55, 86, 18);
      prop('fence', cx + 230 + k * 125, cy - 565 + k * 55, 86, 18);
      prop('fence', cx - 230 - k * 125, cy + 565 - k * 55, 86, 18);
      prop('fence', cx + 230 + k * 125, cy + 565 - k * 55, 86, 18);
    }

    // Cây Đào & Cây Tùng nội thành
    prop('peach_tree', cx - 195, cy - 350, 200, 56);
    prop('pine_tree',  cx + 195, cy - 350, 205, 56);
    prop('pine_tree',  cx - 525, cy + 380, 200, 56);
    prop('peach_tree', cx + 525, cy + 380, 200, 56);

    // Rừng đào, tùng & bụi trúc ngoại thành (nơi sinh Thỏ, Gà, Nhím, Heo, Hươu)
    const R = U.seeded(2026);
    const outerPool = ['peach_tree', 'pine_tree', 'forest/bamboo', 'forest/moss_rock', 'forest/fern_bush', 'forest/spirit_herb'];
    for (let k = 0; k < 110; k++) {
      const tx = 140 + R() * (W - 280), ty = 150 + R() * (W - 260);
      if (Math.hypot(tx - cx, ty - cy) < 780) continue;
      if (Math.abs(tx - cx) < 135 || Math.abs(ty - cy) < 125) continue;
      const pick = outerPool[Math.floor(R() * outerPool.length)];
      if (pick === 'forest/spirit_herb') prop(pick, tx, ty, 60, 14);
      else if (pick === 'forest/fern_bush') prop(pick, tx, ty, 68, 22);
      else if (pick === 'forest/moss_rock') prop(pick, tx, ty, 84, 34);
      else prop(pick, tx, ty, 185 + R() * 45, 52);
    }

    // 5. 7 NHÂN VẬT NPC ĐỨNG Ở CÁC VỊ TRÍ KHÁC NHAU TRONG LÀNG
    npc('npcs/elder',      cx + 110, cy - 10,  88, -1);
    npc('npcs/merchant',   cx - 305, cy + 255, 86,  1);
    npc('npcs/blacksmith', cx + 305, cy + 255, 90, -1);
    npc('npcs/healer',     cx - 305, cy - 145, 86,  1);
    npc('npcs/master',     cx + 305, cy - 145, 89, -1);
    npc('npcs/innkeeper',  cx - 165, cy + 435, 87,  1);
    prop('jars',           cx - 220, cy + 448, 66, 22);

    // Lính Gác đứng canh 4 cổng Đông - Tây - Nam - Bắc
    npc('npcs/guard', cx + 92,  cy + 530, 90, -1);
    npc('npcs/guard', cx - 92,  cy - 525, 90,  1);
    npc('npcs/guard', cx - 565, cy + 75,  90,  1);
    npc('npcs/guard', cx + 565, cy + 75,  90, -1);

    // 6. Các Điểm Tương Tác Chức Năng Của Từng NPC
    G.interactables = [
      { id: 'portal',    x: cx,       y: cy - 25,  r: 105, color: '#4ff0b8', title: '🌀 Trưởng Lão · Trận Pháp', hint: '[F] hoặc Nhấp · Mở Bản Đồ Dịch Chuyển', action: 'map' },
      { id: 'shop',      x: cx - 305, y: cy + 255, r: 95,  color: '#ffd76a', title: '🏪 Chủ Thương Hội', hint: '[F] hoặc Nhấp · Mua Đan Dược & Bảo Rương', action: 'shop' },
      { id: 'forge',     x: cx + 305, y: cy + 255, r: 95,  color: '#ff9a3c', title: '🔨 Thợ Rèn Thần Khí', hint: '[F] hoặc Nhấp · Cường Hoá Trang Bị', action: 'forge' },
      { id: 'healer',    x: cx - 305, y: cy - 145, r: 95,  color: '#7affb8', title: '🌿 Y Nữ Dược Sư', hint: '[F] hoặc Nhấp · Hồi 100% HP/MP & Nhận Bình Máu', action: 'healer' },
      { id: 'master',    x: cx + 305, y: cy - 145, r: 95,  color: '#7ab8ff', title: '⚔ Võ Sư Truyền Nghệ', hint: '[F] hoặc Nhấp · Học Kỹ Năng & Ban Phúc Võ Đạo', action: 'master' },
      { id: 'innkeeper', x: cx - 165, y: cy + 435, r: 95,  color: '#ffcf70', title: '🍵 Chủ Quán Trà (Nhiệm Vụ)', hint: '[F] hoặc Nhấp · Nhận/Trả Nhiệm Vụ Săn Quái Tân Thủ', action: 'quest' },
      { id: 'guard_s',   x: cx + 92,  y: cy + 530, r: 80,  color: '#c8d6e8', title: '🛡 Lính Gác Cổng Nam', hint: '[F] · "Ra ngoài 4 cổng có Thỏ, Gà, Nhím, Heo, Hươu!"', action: 'guard' },
      { id: 'guard_n',   x: cx - 92,  y: cy - 525, r: 80,  color: '#c8d6e8', title: '🛡 Lính Gác Cổng Bắc', hint: '[F] · "Phía Bắc có bầy Hươu Sao & Heo Rừng!"', action: 'guard' },
      { id: 'guard_w',   x: cx - 565, y: cy + 75,  r: 80,  color: '#c8d6e8', title: '🛡 Lính Gác Cổng Tây', hint: '[F] · "Phía Tây nhiều Thỏ Rừng & Gà Rừng dễ luyện cấp!"', action: 'guard' },
      { id: 'guard_e',   x: cx + 565, y: cy + 75,  r: 80,  color: '#c8d6e8', title: '🛡 Lính Gác Cổng Đông', hint: '[F] · "Phía Đông có Nhím Gai & Heo Rừng, cẩn thận nhé!"', action: 'guard' },
    ];
  },

  buildSpiritForest(zi, z) {
    const W = DB.WORLD_SIZE, cx = W / 2, cy = W / 2;
    const isDarkForest = z.theme === 'forest';
    const R = U.seeded(3000 + zi * 97);

    // 1. Lát kín 100% toàn bản đồ (2600x2600) bằng 4 ô địa hình Isometric của Rừng Tu Tiên
    const tw = 152, th = 86;
    const caveX = cx + 40, caveY = cy - 620;
    const steleX = cx - 280, steleY = cy - 120;

    for (let gx = -36; gx <= 36; gx++) {
      for (let gy = -36; gy <= 36; gy++) {
        const sx = cx + (gx - gy) * (tw * 0.5);
        const sy = cy + (gx + gy) * (th * 0.5);
        if (sx < -tw || sx > W + tw || sy < -th || sy > W + th) continue;

        let tile = 'forest/tile_grass';
        // Dòng suối uốn lượn tự nhiên chảy qua rừng
        const streamY = cy + 280 + Math.sin(sx * 0.0038 + zi) * 210;
        const onStream = Math.abs(sy - streamY) < 72 && Math.abs(sx - cx) > 120;
        // Sân đá rêu phong quanh Bia Đá Cổ & Cửa Hang Động
        const nearStele = Math.hypot(sx - steleX, (sy - steleY) * 1.35) < 165;
        const nearCave = Math.hypot(sx - caveX, (sy - (caveY + 60)) * 1.35) < 185;
        // Đường mòn đất sỏi nối điểm xuất phát -> Bia Đá -> Cửa Hang Động
        const trailX = cx + Math.sin((sy - cy) * 0.005) * 90;
        const onMainTrail = Math.abs(sx - trailX) < 88 && sy > caveY && sy < cy + 680;
        const onSteleTrail = Math.abs(sy - steleY) < 62 && sx > steleX && sx < cx + 20;

        if (nearStele || nearCave) tile = 'forest/tile_moss_stone';
        else if (onMainTrail || onSteleTrail) tile = 'forest/tile_trail';
        else if (onStream) tile = 'forest/tile_water';

        G.villageTiles.push({ x: sx, y: sy, tile, w: tw + 6, h: th + 6 });
      }
    }

    const prop = (imgName, x, y, h, shadowR = 0) => G.decos.push({ kind: 'vimg', imgName, x, y, h, shadowR });

    // 2. Địa điểm đặc trưng: Cửa Hang Động & Bia Đá Cổ Rêu Phong
    prop('forest/cave', caveX, caveY + 40, 235, 95);
    prop('forest/moss_rock', caveX - 185, caveY + 65, 115, 40);
    prop('forest/moss_rock', caveX + 185, caveY + 55, 120, 42);
    prop('forest/bamboo', caveX - 240, caveY + 20, 210, 42);
    prop('forest/bamboo', caveX + 245, caveY + 15, 215, 42);

    prop('forest/stele', steleX, steleY + 20, 145, 34);
    prop('forest/spirit_herb', steleX - 95, steleY + 35, 68, 16);
    prop('forest/spirit_herb', steleX + 95, steleY + 30, 64, 16);
    G.lights.push({ x: steleX, y: steleY - 25, r: 150, c: '#7affd4' });
    G.lights.push({ x: caveX, y: caveY - 10, r: 140, c: '#66ccff' });

    // 3. Rải Rừng Trúc, Cây Cổ Thụ, Đá Rêu, Dương Xỉ & Hoa Linh Thảo khắp bản đồ
    const pool = isDarkForest
      ? ['forest/bamboo', 'forest/bamboo', 'forest/ancient_tree', 'forest/ancient_tree', 'forest/moss_rock', 'forest/fern_bush', 'forest/spirit_herb']
      : ['forest/bamboo', 'forest/ancient_tree', 'village/peach_tree', 'forest/moss_rock', 'forest/fern_bush', 'forest/fern_bush', 'forest/spirit_herb'];

    for (let k = 0; k < 135; k++) {
      const tx = 110 + R() * (W - 220), ty = 130 + R() * (W - 220);
      if (Math.hypot(tx - cx, ty - cy) < 230) continue;
      if (Math.hypot(tx - caveX, ty - caveY) < 260) continue;
      if (Math.hypot(tx - steleX, ty - steleY) < 175) continue;
      const pick = pool[Math.floor(R() * pool.length)];
      if (pick === 'forest/spirit_herb') {
        prop(pick, tx, ty, 58 + R() * 20, 14);
        G.lights.push({ x: tx, y: ty - 22, r: 110, c: '#7affd4' });
      } else if (pick === 'forest/fern_bush') {
        prop(pick, tx, ty, 66 + R() * 24, 22);
      } else if (pick === 'forest/moss_rock') {
        prop(pick, tx, ty, 82 + R() * 34, 34);
      } else if (pick === 'forest/bamboo') {
        prop(pick, tx, ty, 175 + R() * 45, 36);
      } else {
        prop(pick, tx, ty, 185 + R() * 45, 52);
      }
    }

    // 4. Điểm tương tác: Cửa Hang Động (vào thẳng Hang Động Linh Thạch) & Bia Đá Cổ
    G.interactables = [
      { id: 'cave', x: caveX, y: caveY + 55, r: 115, color: '#8ae8ff', title: '⛰ Cửa Hang Động Linh Thạch', hint: '[F] hoặc Nhấp để tiến vào Phó Bản Hang Động', action: 'enter_cave' },
      { id: 'stele', x: steleX, y: steleY + 30, r: 95, color: '#7affc8', title: '🗿 Bia Đá Cổ Tu Tiên', hint: '[F] hoặc Nhấp để hấp thụ Linh Khí (+Công/Thủ)', action: 'stele' },
    ];
  },

  buildCrystalCave(zi, z) {
    const W = DB.WORLD_SIZE, cx = W / 2, cy = W / 2;
    const R = U.seeded(7000 + zi * 43);

    // 1. Lát kín 100% toàn hang động (2600x2600) bằng 4 ô đá Isometric
    const tw = 152, th = 86;
    const portalX = cx, portalY = cy + 125;
    const campX = cx - 210, campY = cy + 35;
    const chest1 = { x: cx + 480, y: cy - 320 };
    const chest2 = { x: cx - 520, y: cy - 410 };

    for (let gx = -36; gx <= 36; gx++) {
      for (let gy = -36; gy <= 36; gy++) {
        const sx = cx + (gx - gy) * (tw * 0.5);
        const sy = cy + (gx + gy) * (th * 0.5);
        if (sx < -tw || sx > W + tw || sy < -th || sy > W + th) continue;

        let tile = ((gx * 7 + gy * 13) & 3) === 0 ? 'cave/tile_cracked' : 'cave/tile_stone';
        const streamY = cy - 220 + Math.sin(sx * 0.0042) * 190;
        const onStream = Math.abs(sy - streamY) < 68 && Math.abs(sx - cx) > 130;
        const nearRift = Math.hypot(sx - chest1.x, (sy - chest1.y) * 1.3) < 165 ||
                         Math.hypot(sx - chest2.x, (sy - chest2.y) * 1.3) < 165 ||
                         Math.hypot(sx - cx, (sy - (cy - 280)) * 1.3) < 150;

        if (nearRift) tile = 'cave/tile_rift';
        else if (onStream) tile = 'cave/tile_stream';
        G.villageTiles.push({ x: sx, y: sy, tile, w: tw + 6, h: th + 6 });
      }
    }

    // 2. Trận Pháp Rời Hang (nằm phẳng trên nền đá)
    G.flats.push({ kind: 'vimg', imgName: 'cave/portal', x: portalX, y: portalY, w: 220, h: 162 });
    G.lights.push({ x: portalX, y: portalY, r: 170, c: '#4ff0b8' });

    const prop = (imgName, x, y, h, shadowR = 0) => G.decos.push({ kind: 'vimg', imgName, x, y, h, shadowR });

    // 3. Lửa Trại Nghỉ Chân & 2 Rương Kho Báu Hang Động
    prop('cave/campfire', campX, campY + 12, 102, 34);
    G.lights.push({ x: campX, y: campY - 18, r: 210, c: '#ff8a2a' });

    for (const ch of [chest1, chest2]) {
      prop('cave/chest', ch.x, ch.y + 12, 92, 34);
      prop('cave/crystal', ch.x - 105, ch.y - 25, 138, 36);
      prop('cave/crystal', ch.x + 110, ch.y - 15, 128, 34);
      G.lights.push({ x: ch.x, y: ch.y - 15, r: 165, c: '#ffd76a' });
    }

    // Vách đá chặn viền hang động ở 4 cạnh bản đồ
    for (let s = 120; s < W - 100; s += 150) {
      prop('cave/wall', s, 115, 160, 50);
      prop('cave/wall', s, W - 45, 160, 50);
      prop('cave/wall', 95, s, 160, 50);
      prop('cave/wall', W - 95, s, 160, 50);
    }

    // Rải Cụm Linh Thạch lam-tím, Nhũ Đá, Cột Đá Cổ & Vách Đá trong hang
    const pool = ['cave/crystal', 'cave/crystal', 'cave/stalagmite', 'cave/stalagmite', 'cave/pillar', 'cave/wall'];
    for (let k = 0; k < 110; k++) {
      const tx = 190 + R() * (W - 380), ty = 190 + R() * (W - 380);
      if (Math.hypot(tx - cx, ty - cy) < 280) continue;
      if (Math.hypot(tx - chest1.x, ty - chest1.y) < 190) continue;
      if (Math.hypot(tx - chest2.x, ty - chest2.y) < 190) continue;
      const pick = pool[Math.floor(R() * pool.length)];
      if (pick === 'cave/crystal') {
        prop(pick, tx, ty, 115 + R() * 45, 32);
        G.lights.push({ x: tx, y: ty - 38, r: 155, c: R() < 0.5 ? '#5ac8ff' : '#c06aff' });
      } else if (pick === 'cave/pillar') {
        prop(pick, tx, ty, 135 + R() * 30, 36);
      } else if (pick === 'cave/stalagmite') {
        prop(pick, tx, ty, 120 + R() * 45, 38);
      } else {
        prop(pick, tx, ty, 145 + R() * 35, 48);
      }
    }

    // 4. Điểm tương tác trong Hang Động
    G.interactables = [
      { id: 'portal',   x: portalX, y: portalY, r: 105, color: '#4ff0b8', title: '🌀 Trận Pháp Rời Hang', hint: '[F] hoặc Nhấp để mở Bản Đồ / Về Làng', action: 'map' },
      { id: 'campfire', x: campX, y: campY + 12, r: 95, color: '#ff9a3c', title: '🔥 Lửa Trại Nghỉ Chân', hint: '[F] hoặc Nhấp để hồi 100% Máu & Mana', action: 'campfire' },
      { id: 'chest1',   x: chest1.x, y: chest1.y + 12, r: 90, color: '#ffd76a', title: '🎁 Rương Kho Báu Linh Thạch', hint: '[F] hoặc Nhấp để mở kho báu!', action: 'chest' },
      { id: 'chest2',   x: chest2.x, y: chest2.y + 12, r: 90, color: '#ffd76a', title: '🎁 Rương Kho Báu Cổ Đại', hint: '[F] hoặc Nhấp để mở kho báu!', action: 'chest' },
    ];
  },

  triggerInteractable(it) {
    if (!it) return;
    AudioSys.play('click');
    if (it.action === 'forge') {
      if (Bus.ui) { Bus.ui.charTab = 'forge'; Bus.ui.open('char'); }
    } else if (it.action === 'healer') {
      const p = G.player;
      p.hp = p.st.maxHp; p.mp = p.st.maxMp;
      let extra = '';
      if (p.potions.hp < 2) { p.potions.hp += 2; extra = ' & tặng 2 Bình Máu!'; }
      FX.burst(p.x, p.y - 28, '#7affb8', 26, 140, -60);
      FX.text(p.x, p.y - 68, 'HỒI 100% HP & MP!', '#7affb8', 15);
      AudioSys.play('potion');
      Bus.ui?.toast(`🌿 Y Nữ Dược Sư đã chữa trị đầy Máu/Mana${extra}`);
    } else if (it.action === 'master') {
      const p = G.player;
      p.buffs = p.buffs.filter(b => b.id !== 'master');
      p.buffs.push({ id: 'master', name: 'Võ Đạo Chúc Phúc', icon: '⚔', t: 60, dur: 60, atk: 0.15, def: 0.15, aura: '#7ab8ff' });
      FX.ring(p.x, p.y, 14, 120, '#7ab8ff', 0.5, 5);
      AudioSys.play('level');
      Bus.ui?.toast('⚔ Võ Sư ban phúc Võ Đạo (+15% Công/Thủ 60s)!');
      Bus.ui?.open('skills');
    } else if (it.action === 'quest') {
      const p = G.player;
      if (!p.newbieQuest) {
        p.newbieQuest = { goal: 10, count: 0, done: false };
        AudioSys.play('pick');
        Bus.ui?.log('🍵 <b>Nhiệm Vụ Tân Thủ:</b> Ra ngoài 4 cổng làng săn <b>10 quái vật</b> (Thỏ, Gà, Nhím, Heo, Hươu) rồi quay lại gặp Chủ Quán Trà!');
        Bus.ui?.toast('🍵 Đã nhận Nhiệm Vụ: Săn 10 quái ngoài 4 cổng làng!');
      } else if (!p.newbieQuest.done) {
        Bus.ui?.toast(`🍵 Tiến độ Nhiệm Vụ Tân Thủ: ${p.newbieQuest.count} / ${p.newbieQuest.goal} quái ngoài cổng`);
      } else {
        p.newbieQuest = null;
        p.gold += 300;
        CombatSys.gainXp(200);
        const reward = InventorySys.createItem(Math.max(2, p.lv + 1), p.cls, 2);
        if (p.inv.length < InventorySys.maxSize()) { p.inv.push(reward); Bus.ui?.markInvNew(); }
        else InventorySys.dropLoot(p.x, p.y, { kind: 'item', item: reward });
        AudioSys.play('victory');
        Bus.ui?.banner('HOÀN THÀNH NHIỆM VỤ!', '+300 Vàng · +200 EXP · ' + reward.name, '#ffd76a');
        Bus.ui?.log(`🏆 Hoàn thành nhiệm vụ Chủ Quán Trà: +300💰, +200 XP & <span style="color:${DB.RARITY[reward.rarity].color}">[${reward.name}]</span>`);
        SaveSys.save();
      }
    } else if (it.action === 'guard') {
      Bus.ui?.toast('🛡 Bước qua 4 cổng Đông–Tây–Nam–Bắc để săn Thỏ, Gà, Nhím, Heo, Hươu luyện cấp!');
    } else if (it.action === 'enter_cave') {
      const caveIdx = DB.ZONES.findIndex(z => z.theme === 'cave');
      if (caveIdx >= 0) {
        AudioSys.play('ult');
        this.enterZone(caveIdx, false);
        SaveSys.save();
      } else {
        Bus.ui?.open('map');
      }
    } else if (it.action === 'campfire') {
      const p = G.player;
      if (it._cd && G.t < it._cd) {
        Bus.ui?.toast(`Lửa trại đang hồi ấm (${Math.ceil(it._cd - G.t)}s)...`);
        return;
      }
      it._cd = G.t + 20;
      p.hp = p.st.maxHp; p.mp = p.st.maxMp;
      FX.burst(p.x, p.y - 25, '#ffaa44', 28, 140, -60);
      FX.text(p.x, p.y - 65, 'HỒI 100% HP & MP!', '#ffd76a', 15);
      AudioSys.play('potion');
      Bus.ui?.toast('🔥 Nghỉ bên lửa trại: Hồi đầy 100% Máu & Mana!');
    } else if (it.action === 'chest') {
      const p = G.player;
      if (it._cd && G.t < it._cd) {
        Bus.ui?.toast(`Rương đã mở — tái sinh kho báu sau ${Math.ceil(it._cd - G.t)}s`);
        return;
      }
      it._cd = G.t + 90;
      const lv = Math.max(p.lv + 1, DB.ZONES[p.zone].lv + 2);
      const r = InventorySys.rollRarity(p.st.magicFind + 60, 2, 2.2);
      const item = InventorySys.createItem(lv, p.cls, r);
      InventorySys.dropLoot(it.x, it.y, { kind: 'item', item });
      for (let i = 0; i < 6; i++) {
        InventorySys.dropLoot(it.x, it.y, { kind: 'gold', amount: Math.floor((25 + lv * 12) * U.rand(0.8, 1.3)) });
      }
      FX.explosion(it.x, it.y - 10, 95, ['#fff7c0', '#ffd76a', '#ff8a2a']);
      AudioSys.play(r >= 4 ? 'legend' : 'victory');
      Bus.ui?.toast(`🎁 Mở Rương Kho Báu: Rơi [${item.name}] & Vàng!`);
    } else if (it.action === 'stele') {
      const p = G.player;
      if (it._cd && G.t < it._cd) {
        Bus.ui?.toast(`Bia Đá đang tụ lại linh khí (${Math.ceil(it._cd - G.t)}s)...`);
        return;
      }
      it._cd = G.t + 45;
      p.hp = Math.min(p.st.maxHp, p.hp + p.st.maxHp * 0.25);
      p.mp = Math.min(p.st.maxMp, p.mp + p.st.maxMp * 0.25);
      p.buffs = p.buffs.filter(b => b.id !== 'stele');
      p.buffs.push({ id: 'stele', name: 'Linh Khí Cổ Bia', icon: '🗿', t: 15, dur: 15, atk: 0.25, def: 0.2, aura: '#7affd4' });
      FX.ring(it.x, it.y, 18, 160, '#7affd4', 0.6, 6);
      FX.burst(p.x, p.y - 30, '#7affd4', 28, 180, -40);
      AudioSys.play('level');
      Bus.ui?.toast('✨ Hấp thụ Linh Khí Cổ Bia: +25% Công, +20% Thủ (15s)!');
    } else {
      Bus.ui?.open(it.action);
    }
  },

  tryInteract() {
    const p = G.player;
    if (!p || !G.interactables.length) return;
    let best = null, bd = Infinity;
    for (const it of G.interactables) {
      const d = U.dist(p, it);
      if (d <= it.r + 35 && d < bd) { bd = d; best = it; }
    }
    if (best) this.triggerInteractable(best);
  },

  clickInteractable(clientX, clientY) {
    if (!G.interactables.length) return false;
    const wx = G.cam.x + clientX / G.zoom, wy = G.cam.y + clientY / G.zoom;
    for (const it of G.interactables) {
      if (U.d2(wx, wy, it.x, it.y) <= (it.r * 0.9) * (it.r * 0.9)) {
        this.triggerInteractable(it);
        return true;
      }
    }
    return false;
  },

  update(dt) {
    G.t += dt; G.frame++;
    const p = G.player, W = DB.WORLD_SIZE, wCfg = DB.monstersCfg.world;
    p.playTime += dt;

    const ready = [];
    for (const tm of G.timers) { tm.t -= dt; if (tm.t <= 0) ready.push(tm); }
    if (ready.length) {
      G.timers = G.timers.filter(tm => tm.t > 0);
      ready.forEach(tm => tm.fn());
    }

    G.mouse.wx = G.cam.x + G.mouse.x / G.zoom;
    G.mouse.wy = G.cam.y + G.mouse.y / G.zoom;

    CombatSys.updatePlayer(p, dt);
    for (const m of G.monsters) if (!m.dead) MonsterSys.update(m, dt);
    MonsterSys.separateAll();
    G.monsters = G.monsters.filter(m => !m.dead);

    Proj.update(dt);
    InventorySys.updateLoot(dt);
    FX.update(dt);

    const z = DB.ZONES[p.zone];
    const inVillageSafe = z.safe && (!z.safeRadius || U.d2(p.x, p.y, W / 2, W / 2) < z.safeRadius * z.safeRadius);
    if (inVillageSafe) {
      p.hp = Math.min(p.st.maxHp, p.hp + p.st.maxHp * 0.14 * dt);
      p.mp = Math.min(p.st.maxMp, p.mp + p.st.maxMp * 0.18 * dt);
      const portal = G.interactables.find(o => o.id === 'portal');
      if (portal && Math.random() < dt * 16) {
        const a = Math.random() * Math.PI * 2, rr2 = U.rand(18, 72);
        FX.part(portal.x + Math.cos(a) * rr2, portal.y + Math.sin(a) * rr2 * 0.5, U.rand(-12, 12), U.rand(-75, -28), U.pick(['#5affc8', '#a8ffea', '#2ee0a0']), U.rand(2, 4.2), U.rand(0.7, 1.4), { add: true, drag: 0.99 });
      }
    }
    if (z.monsters && z.monsters.length) {
      G.spawnT = (G.spawnT || 0) - dt;
      const normal = G.monsters.filter(m => !m.d.boss).length;
      if (G.spawnT <= 0 && normal < (wCfg.maxNormalMonsters || 34)) {
        G.spawnT = wCfg.spawnInterval || 0.7;
        MonsterSys.spawnPack();
      }
    }

    this.ambient(dt);

    const vw = G.W / G.zoom, vh = G.H / G.zoom;
    const tx = U.clamp(p.x - vw / 2, 0, W - vw);
    const ty = U.clamp(p.y - 20 - vh / 2, 0, W - vh);
    G.cam.x += (tx - G.cam.x) * Math.min(1, dt * 7);
    G.cam.y += (ty - G.cam.y) * Math.min(1, dt * 7);
    G.shake = Math.max(0, G.shake - dt * 40);
  },

  ambient(dt) {
    const z = DB.ZONES[G.player.zone], vw = G.W / G.zoom, vh = G.H / G.zoom, cx = G.cam.x, cy = G.cam.y;
    const rx = () => cx + Math.random() * vw, ry = () => cy + Math.random() * vh;
    const rate = { leaf: 6, petal: 9, firefly: 10, sand: 22, ember: 16, snow: 30, void: 12 }[z.ambient] || 0;
    let n = rate * dt;
    while (n > 0) {
      if (Math.random() < n) {
        switch (z.ambient) {
          case 'leaf': FX.part(rx(), cy - 10, U.rand(20, 60), U.rand(30, 60), U.pick(['#7fc24a', '#c9d84a', '#e8a33a']), U.rand(3, 5), 8, { shape: 'leaf', drag: 1, rot: Math.random() * 6 }); break;
          case 'petal': FX.part(rx(), cy - 10, U.rand(16, 48), U.rand(24, 52), U.pick(['#ffb7cf', '#ffd6e5', '#ff9ab8']), U.rand(3, 5.2), 9, { shape: 'leaf', drag: 1, rot: Math.random() * 6 }); break;
          case 'firefly': FX.part(rx(), ry(), U.rand(-20, 20), U.rand(-20, 20), U.pick(['#d8ff6a', '#8affd0']), U.rand(1.5, 3), U.rand(2, 4), { add: true, drag: 1 }); break;
          case 'sand': FX.part(cx - 10, ry(), U.rand(300, 500), U.rand(-20, 20), 'rgba(255,230,180,0.35)', U.rand(1, 2.5), 3, { drag: 1 }); break;
          case 'ember': FX.part(rx(), cy + vh + 10, U.rand(-20, 20), U.rand(-90, -40), U.pick(['#ff7a1a', '#ffb02a', '#ff4a10']), U.rand(1.5, 3.5), U.rand(4, 8), { add: true, drag: 1 }); break;
          case 'snow': FX.part(rx(), cy - 10, U.rand(-30, 10), U.rand(40, 90), 'rgba(255,255,255,0.85)', U.rand(1.5, 3.5), 12, { drag: 1 }); break;
          case 'void': FX.part(rx(), ry(), U.rand(-10, 10), U.rand(-40, -15), U.pick(['#c86aff', '#ff4a9a', '#6a6aff']), U.rand(1.5, 3), U.rand(2, 4), { add: true, drag: 1 }); break;
        }
      }
      n -= 1;
    }
  },

  render() {
    const ctx = G.ctx, Z = G.zoom, p = G.player, z = DB.ZONES[p.zone];
    const vw = G.W / Z, vh = G.H / Z, cx = G.cam.x, cy = G.cam.y;
    ctx.setTransform(G.dpr, 0, 0, G.dpr, 0, 0);
    ctx.fillStyle = '#000'; ctx.fillRect(0, 0, G.W, G.H);
    const sx = (Math.random() - 0.5) * G.shake, sy = (Math.random() - 0.5) * G.shake;
    ctx.save(); ctx.scale(Z, Z); ctx.translate(-cx + sx, -cy + sy);
    const inView = (x, y, m = 120) => x > cx - m && x < cx + vw + m && y > cy - m && y < cy + vh + m + 120;

    ctx.fillStyle = G.groundPat; ctx.fillRect(cx - 30, cy - 30, vw + 60, vh + 60);
    // Vẽ ô địa hình Isometric của Làng Kiếm Hiệp
    for (const vt of G.villageTiles) {
      if (!inView(vt.x, vt.y, 180)) continue;
      const im = Sprites.villageImg(vt.tile);
      if (im) ctx.drawImage(im, vt.x - vt.w / 2, vt.y - vt.h / 2, vt.w, vt.h);
    }
    for (const f of G.flats) {
      if (!inView(f.x, f.y, 200)) continue;
      if (f.kind === 'vimg') {
        const im = Sprites.villageImg(f.imgName);
        if (im) {
          ctx.drawImage(im, f.x - f.w / 2, f.y - f.h / 2 - 14, f.w, f.h);
          if (f.imgName === 'portal' || f.imgName === 'cave/portal') {
            ctx.save(); ctx.globalCompositeOperation = 'lighter';
            const a = 0.25 + Math.sin(G.t * 3) * 0.1;
            ctx.globalAlpha = a;
            ctx.drawImage(FX.glow('#4ff0b8'), f.x - 130, f.y - 75, 260, 150);
            ctx.restore();
          }
        }
      } else {
        ctx.drawImage(f.spr.img, f.x - f.spr.ox, f.y - f.spr.oy);
      }
    }
    // Vẽ vòng tương tác trong làng (Trận Pháp / Thương Hội / Lò Rèn)
    for (const it of G.interactables) {
      const near = U.dist(p, it) <= it.r + 35;
      ctx.save();
      ctx.strokeStyle = U.rgba(it.color, near ? 0.9 : 0.45);
      ctx.lineWidth = near ? 3 : 1.8;
      ell(ctx, it.x, it.y, it.r * (0.62 + Math.sin(G.t * 3) * 0.03), it.r * 0.32);
      ctx.stroke();
      ctx.restore();
    }

    if (z.theme === 'volcano') {
      ctx.save(); ctx.globalCompositeOperation = 'lighter';
      for (const f of G.flats) {
        if (f.type === 'lava' && inView(f.x, f.y)) {
          ctx.globalAlpha = 0.35 + Math.sin(G.t * 2 + f.x) * 0.15;
          ctx.drawImage(FX.glow('#ff6a1a'), f.x - 110, f.y - 70, 220, 140);
        }
      }
      ctx.restore();
    }

    for (const d of G.decals) {
      const k = d.t / d.dur, a = k > 0.7 ? (1 - k) / 0.3 : 1;
      ctx.save(); ctx.globalAlpha = a;
      if (d.kind === 'scorch') {
        ctx.fillStyle = rg(ctx, d.x, d.y, 1, d.r, ['rgba(20,10,5,0.55)', 'rgba(20,10,5,0)']);
        ell(ctx, d.x, d.y, d.r, d.r * 0.5); ctx.fill();
      } else if (d.kind === 'frost') {
        ctx.fillStyle = rg(ctx, d.x, d.y, 1, d.r, ['rgba(200,240,255,0.5)', 'rgba(150,220,255,0.2)', 'rgba(150,220,255,0)']);
        ell(ctx, d.x, d.y, d.r, d.r * 0.5); ctx.fill();
      }
      ctx.restore();
    }

    FX.drawFx(ctx, 'ground');
    FX.drawTele(ctx);
    this.drawLoot(ctx, inView);

    const list = [];
    for (const d of G.decos) if (inView(d.x, d.y, 160)) list.push({ y: d.y, k: 0, o: d });
    for (const m of G.monsters) if (inView(m.x, m.y)) list.push({ y: m.y, k: 1, o: m });
    list.push({ y: p.y, k: 2, o: p });
    for (const f of G.fx) if (f.layer === 'ent') list.push({ y: f.y, k: 3, o: f });
    list.sort((a, b) => a.y - b.y);

    for (const e of list) {
      if (e.k === 0) {
        const d = e.o;
        if (d.kind === 'npc') {
          const im = Sprites.villageImg(d.imgName);
          if (im) {
            const dh = d.h, dw = dh * (im.naturalWidth / im.naturalHeight);
            const fl = U.dist(p, d) < 220 ? (p.x < d.x ? -1 : 1) : d.flipDefault;
            const breath = 1 + Math.sin(G.t * 2.4 + d.x) * 0.015;
            ctx.fillStyle = 'rgba(0,0,0,0.32)'; ell(ctx, d.x, d.y, 18, 6.5); ctx.fill();
            ctx.save();
            ctx.translate(d.x, d.y);
            ctx.scale(fl, breath);
            ctx.drawImage(im, -dw / 2, -dh + 4, dw, dh);
            ctx.restore();
          }
        } else if (d.kind === 'vimg') {
          const im = Sprites.villageImg(d.imgName);
          if (im) {
            const dh = d.h, dw = dh * (im.naturalWidth / im.naturalHeight);
            if (d.shadowR) { ctx.fillStyle = 'rgba(0,0,0,0.22)'; ell(ctx, d.x, d.y, d.shadowR, d.shadowR * 0.35); ctx.fill(); }
            const cover = Math.abs(p.x - d.x) < dw * 0.38 && p.y < d.y && p.y > d.y - dh + 28;
            if (cover) ctx.globalAlpha = 0.52;
            ctx.drawImage(im, d.x - dw / 2, d.y - dh + 10, dw, dh);
            if (cover) ctx.globalAlpha = 1;
          }
        } else {
          const s = d.spr;
          const cover = Math.abs(p.x - d.x) < s.w * 0.4 && p.y < d.y && p.y > d.y - s.h + 20;
          if (cover) { ctx.globalAlpha = 0.45; ctx.drawImage(s.img, d.x - s.ox, d.y - s.oy); ctx.globalAlpha = 1; }
          else ctx.drawImage(s.img, d.x - s.ox, d.y - s.oy);
        }
      } else if (e.k === 1) this.drawMonster(ctx, e.o);
      else if (e.k === 2) this.drawPlayer(ctx, p);
      else { ctx.save(); e.o.draw(ctx, Math.min(1, e.o.t / e.o.dur), e.o); ctx.restore(); }
    }

    this.drawProjs(ctx);
    FX.drawParts(ctx);
    FX.drawFx(ctx, 'top');
    for (const m of G.monsters) {
      if (inView(m.x, m.y) && !m.d.boss && (m.hp < m.maxHp || m.elite)) this.drawMonsterBar(ctx, m);
    }
    // Nhãn nổi trên các điểm tương tác trong Làng Kiếm Hiệp
    if (G.interactables.length) {
      ctx.save(); ctx.textAlign = 'center'; ctx.lineJoin = 'round';
      for (const it of G.interactables) {
        const near = U.dist(p, it) <= it.r + 35;
        const ly = it.y - (it.id === 'portal' ? 88 : 58) + Math.sin(G.t * 3 + it.x) * 3;
        ctx.font = '800 13px "Be Vietnam Pro", sans-serif';
        ctx.lineWidth = 4; ctx.strokeStyle = 'rgba(8,6,16,0.9)';
        ctx.strokeText(it.title, it.x, ly);
        ctx.fillStyle = it.color; ctx.fillText(it.title, it.x, ly);
        if (near) {
          ctx.font = '700 11px "Be Vietnam Pro", sans-serif';
          ctx.strokeText(it.hint, it.x, ly + 17);
          ctx.fillStyle = '#ffffff'; ctx.fillText(it.hint, it.x, ly + 17);
        }
      }
      ctx.restore();
    }
    FX.drawTexts(ctx);
    ctx.restore();

    if (z.dark > 0) {
      const d = G.darkCtx, s = 0.5;
      d.globalCompositeOperation = 'source-over';
      d.clearRect(0, 0, G.dark.width, G.dark.height);
      d.fillStyle = `rgba(6,4,18,${z.dark})`;
      d.fillRect(0, 0, G.dark.width, G.dark.height);
      d.globalCompositeOperation = 'destination-out';
      const L = (x, y, r, a = 1) => {
        const X = (x - cx) * Z * s, Y = (y - cy) * Z * s, R = r * Z * s;
        d.globalAlpha = a; d.drawImage(G.light, X - R, Y - R, R * 2, R * 2);
      };
      L(p.x, p.y - 20, 340); L(p.x, p.y - 20, 160);
      for (const l of G.lights) if (inView(l.x, l.y, 200)) L(l.x, l.y, l.r * (0.9 + Math.sin(G.t * 3 + l.x) * 0.08), 0.9);
      for (const b of G.projs) L(b.x, b.y, b.kind === 'fireball' ? 160 : b.kind === 'parrow' ? 140 : 70, 0.8);
      for (const m of G.monsters) if (m.d.boss || m.elite) L(m.x, m.y - m.r, m.r * 3, 0.5);
      for (const t of G.tele) L(t.x, t.y, t.R * 1.3, 0.6);
      d.globalAlpha = 1;
      ctx.drawImage(G.dark, 0, 0, G.W, G.H);

      ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = 0.18;
      for (const l of G.lights) {
        if (inView(l.x, l.y, 200)) {
          const X = (l.x - cx) * Z, Y = (l.y - cy) * Z, R = l.r * Z;
          ctx.drawImage(FX.glow(l.c), X - R, Y - R, R * 2, R * 2);
        }
      }
      ctx.restore();
    }

    if (z.theme === 'ice') { ctx.fillStyle = 'rgba(120,180,255,0.07)'; ctx.fillRect(0, 0, G.W, G.H); }
    if (z.theme === 'desert') { ctx.fillStyle = 'rgba(255,170,80,0.06)'; ctx.fillRect(0, 0, G.W, G.H); }
    ctx.drawImage(G.vignette, 0, 0);
    if (p.hp < p.st.maxHp * 0.3 && !p.dead) {
      ctx.fillStyle = `rgba(200,0,0,${0.12 + Math.sin(G.t * 6) * 0.06})`;
      ctx.fillRect(0, 0, G.W, G.H);
    }
  },

  drawPlayer(ctx, p) {
    if (p.dead) return;
    ctx.save(); ctx.translate(p.x, p.y);
    if (p.invul > 0 && !p.dash && Math.floor(G.t * 20) % 2) ctx.globalAlpha = 0.5;
    if (p.hurt > 0) ctx.filter = 'brightness(1.8) saturate(0.4)';
    const buffAura = p.buffs.find(b => b.aura);
    const w = p.equip.weapon;
    let aura = buffAura ? buffAura.aura : null;
    const maxR = Math.max(...DB.SLOT_ORDER.map(s => p.equip[s] ? p.equip[s].rarity : 0));
    if (!aura && maxR >= 4) aura = DB.RARITY[maxR].color;
    Sprites.hero(ctx, { cls: p.cls, facing: p.facing, moving: p.moving, walk: p.walk, t: G.t, atk: p.atkAnim, aura, wTier: w ? w.tier : 0, wRarity: w ? w.rarity : 0 });
    ctx.restore();

    const nameY = p.y - (DB.CLASSES[p.cls].spriteSheet ? 88 : 62);
    ctx.save();
    ctx.font = '700 11px "Be Vietnam Pro", sans-serif'; ctx.textAlign = 'center';
    ctx.lineWidth = 3; ctx.strokeStyle = 'rgba(0,0,0,0.7)';
    ctx.strokeText(p.name, p.x, nameY);
    ctx.fillStyle = '#ffe9a8'; ctx.fillText(p.name, p.x, nameY);
    ctx.restore();
  },

  drawMonster(ctx, m) {
    ctx.save(); ctx.translate(m.x, m.y);
    if (m.spawnT > 0) { const k = 1 - m.spawnT / 0.5; ctx.globalAlpha = k; ctx.scale(k, k); }
    if (m.hitFlash > 0) ctx.filter = 'brightness(2.6)';
    Sprites.monster(ctx, m, G.t);
    ctx.restore();
  },

  drawMonsterBar(ctx, m) {
    const w = Math.max(34, m.r * 2);
    const y = m.y - m.r * (['ghost', 'eye'].includes(m.d.shape) ? 2.9 : 2.4) - 8;
    const x = m.x - w / 2;
    ctx.fillStyle = 'rgba(0,0,0,0.65)'; rr(ctx, x - 1, y - 1, w + 2, 6, 3); ctx.fill();
    ctx.fillStyle = m.elite ? lg(ctx, x, 0, x + w, 0, ['#ffcf3a', '#ff7a1a']) : lg(ctx, x, 0, x + w, 0, ['#ff4a4a', '#c01a2a']);
    rr(ctx, x, y, Math.max(0, w * m.hp / m.maxHp), 4, 2); ctx.fill();
    ctx.font = '700 10px "Be Vietnam Pro", sans-serif'; ctx.textAlign = 'center';
    ctx.lineWidth = 3; ctx.strokeStyle = 'rgba(0,0,0,0.8)';
    const label = (m.elite ? '★ Tinh Anh · ' : '') + `Lv${m.lv} ${m.d.name}`;
    ctx.strokeText(label, m.x, y - 4);
    ctx.fillStyle = m.elite ? '#ffd23a' : '#f0e6e6';
    ctx.fillText(label, m.x, y - 4);
  },

  drawProjs(ctx) {
    ctx.save();
    for (const b of G.projs) {
      ctx.save(); ctx.translate(b.x, b.y); ctx.rotate(Math.atan2(b.vy, b.vx));
      if (b.kind === 'arrow') {
        if (b.glow) { ctx.globalCompositeOperation = 'lighter'; ctx.drawImage(FX.glow(b.glow), -20, -10, 40, 20); ctx.globalCompositeOperation = 'source-over'; }
        ctx.strokeStyle = lg(ctx, -28, 0, 0, 0, ['rgba(255,255,255,0)', b.color]); ctx.lineWidth = 2.2;
        ctx.beginPath(); ctx.moveTo(-28, 0); ctx.lineTo(8, 0); ctx.stroke();
        ctx.fillStyle = '#e8e8f0'; ctx.beginPath(); ctx.moveTo(12, 0); ctx.lineTo(4, -3.5); ctx.lineTo(4, 3.5); ctx.fill();
      } else if (b.kind === 'parrow') {
        ctx.globalCompositeOperation = 'lighter';
        ctx.fillStyle = lg(ctx, -120, 0, 20, 0, ['rgba(255,240,120,0)', 'rgba(255,240,120,0.7)', '#ffffff']);
        ctx.beginPath(); ctx.moveTo(-120, -3); ctx.lineTo(10, -9); ctx.lineTo(34, 0); ctx.lineTo(10, 9); ctx.lineTo(-120, 3); ctx.fill();
        ctx.drawImage(FX.glow('#fff07a'), -40, -40, 80, 80);
      } else if (b.kind === 'fireball') {
        ctx.globalCompositeOperation = 'lighter';
        ctx.drawImage(FX.glow('#ff6a1a'), -40, -40, 80, 80);
        ctx.fillStyle = lg(ctx, -40, 0, 10, 0, ['rgba(255,80,10,0)', 'rgba(255,150,40,0.8)']);
        ctx.beginPath(); ctx.moveTo(-45, 0); ctx.quadraticCurveTo(-10, -16, 10, 0); ctx.quadraticCurveTo(-10, 16, -45, 0); ctx.fill();
        ctx.globalCompositeOperation = 'source-over';
        ctx.fillStyle = rg(ctx, 2, -2, 1, 12, ['#ffffe0', '#ffcf3a', '#ff6a1a']); ell(ctx, 0, 0, 11, 11); ctx.fill();
      } else {
        ctx.globalCompositeOperation = 'lighter';
        const s = b.r * 3.2; ctx.drawImage(FX.glow(b.color), -s, -s, s * 2, s * 2);
        ctx.fillStyle = '#ffffff'; ell(ctx, 0, 0, b.r * 0.5, b.r * 0.5); ctx.fill();
      }
      ctx.restore();
    }
    ctx.restore();
  },

  img(url) {
    let i = this._imgCache[url];
    if (!i) { i = new Image(); i.src = url; this._imgCache[url] = i; }
    return i;
  },

  drawLoot(ctx, inView) {
    for (const l of G.loot) {
      if (!inView(l.x, l.y)) continue;
      const bob = Math.sin(G.t * 3 + l.x) * 2;
      ctx.save();
      ctx.fillStyle = 'rgba(0,0,0,0.3)'; ell(ctx, l.x, l.y + 2, 9, 3.5); ctx.fill();
      if (l.kind === 'gold') {
        ctx.translate(l.x, l.y - l.z - 6 + bob);
        ctx.fillStyle = rg(ctx, -2, -2, 1, 7, ['#fff7c0', '#ffcc33', '#a8740a']);
        ell(ctx, 0, 0, 6, 6 * Math.abs(Math.cos(G.t * 4 + l.x))); ctx.fill();
        ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = 0.5;
        ctx.drawImage(FX.glow('#ffcc33'), -12, -12, 24, 24);
      } else if (l.kind === 'potion') {
        const im = this.img(Sprites.potionIcon(l.type));
        ctx.drawImage(im, l.x - 13, l.y - l.z - 26 + bob, 26, 26);
      } else {
        const it = l.item, c = DB.RARITY[it.rarity].color;
        if (it.rarity >= 2) {
          ctx.save(); ctx.globalCompositeOperation = 'lighter';
          const h = 60 + it.rarity * 40, a = 0.35 + Math.sin(G.t * 3) * 0.1;
          const g = ctx.createLinearGradient(0, l.y - h, 0, l.y);
          g.addColorStop(0, U.rgba(c, 0)); g.addColorStop(1, U.rgba(c, a));
          ctx.fillStyle = g; ctx.fillRect(l.x - 6, l.y - h, 12, h);
          ctx.globalAlpha = 0.6; ctx.drawImage(FX.glow(c), l.x - 30, l.y - 14, 60, 28);
          ctx.restore();
        }
        const im = this.img(Sprites.itemIcon(it));
        ctx.drawImage(im, l.x - 16, l.y - l.z - 30 + bob, 32, 32);
        if (l.z <= 0) {
          ctx.font = '700 10px "Be Vietnam Pro", sans-serif'; ctx.textAlign = 'center';
          ctx.lineWidth = 3; ctx.strokeStyle = 'rgba(0,0,0,0.85)';
          ctx.strokeText(it.name, l.x, l.y - 34 + bob);
          ctx.fillStyle = c; ctx.fillText(it.name, l.x, l.y - 34 + bob);
        }
      }
      ctx.restore();
    }
  },

  drawMinimap(cv) {
    const x = cv.getContext('2d'), S = cv.width, k = S / DB.WORLD_SIZE, z = DB.ZONES[G.player.zone];
    x.clearRect(0, 0, S, S);
    x.fillStyle = z.ground[3]; x.globalAlpha = 0.9; x.fillRect(0, 0, S, S); x.globalAlpha = 1;
    x.fillStyle = 'rgba(0,0,0,0.25)';
    for (const d of G.decos) x.fillRect(d.x * k - 1, d.y * k - 1, 2, 2);
    for (const l of G.loot) {
      if (l.kind === 'item') {
        x.fillStyle = DB.RARITY[l.item.rarity].color;
        x.fillRect(l.x * k - 1.5, l.y * k - 1.5, 3, 3);
      }
    }
    for (const m of G.monsters) {
      if (m.d.boss) continue;
      x.fillStyle = m.elite ? '#ffcc33' : '#ff4a4a';
      x.fillRect(m.x * k - 1, m.y * k - 1, m.elite ? 3 : 2, m.elite ? 3 : 2);
    }
    if (G.boss) {
      x.fillStyle = '#ff2a5a';
      x.beginPath(); x.arc(G.boss.x * k, G.boss.y * k, 4 + Math.sin(G.t * 6), 0, 7); x.fill();
      x.strokeStyle = '#fff'; x.lineWidth = 1; x.stroke();
    }
    const vw = G.W / G.zoom, vh = G.H / G.zoom;
    x.strokeStyle = 'rgba(255,255,255,0.35)';
    x.strokeRect(G.cam.x * k, G.cam.y * k, vw * k, vh * k);
    const p = G.player;
    x.save(); x.translate(p.x * k, p.y * k); x.rotate(p.facing);
    x.fillStyle = '#fff';
    x.beginPath(); x.moveTo(5, 0); x.lineTo(-4, -3.5); x.lineTo(-4, 3.5); x.closePath(); x.fill();
    x.restore();
  },

  quitToTitle() {
    SaveSys.save();
    SaveSys.stopAutoSave();
    G.running = false;
    Bus.ui?.close();
    Bus.ui?.showTitle();
  },
};
