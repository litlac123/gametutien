// ===== Giao diện người dùng (UI Module): Màn hình chính, HUD, 5 Cửa sổ & Tooltip =====
import { U } from '../core/utils.js';
import { G, DB } from '../core/state.js';
import { AudioSys } from '../core/audio.js';
import { Game } from '../core/game.js';
import { Sprites } from '../graphics/sprites.js';
import { CombatSys } from '../systems/combat.js';
import { SkillSys } from '../systems/skills.js';
import { InventorySys } from '../systems/inventory.js';
import { ShopSys } from '../systems/shop.js';
import { MonsterSys } from '../systems/monsters.js';
import { SaveSys } from '../systems/save.js';

const RANDOM_NAMES = [
  'Long Vũ', 'Thiên Kiếm', 'Huyền Băng', 'Lãnh Nguyệt', 'Phong Vân',
  'Hỏa Phượng', 'Tinh Hà', 'Bạch Long', 'Vân Khê', 'Hắc Ảnh',
  'Ngân Tiễn', 'Lôi Đế', 'Cửu Thiên', 'Minh Nguyệt', 'Kiếm Tâm',
];

export const UI = {
  modal: null,
  charTab: 'bag',
  selItem: null,
  forgeItem: null,
  invNew: false,
  selSlot: 0,
  selCls: 'warrior',
  bossTrailHp: 1,
  bannerTimer: null,
  toastTimer: null,
  heroPrevAnim: 0,
  lastChestDrops: null,

  init() {
    this.el = {
      title: document.getElementById('title-screen'),
      slotsView: document.getElementById('slots-view'),
      createView: document.getElementById('create-view'),
      hud: document.getElementById('hud'),
      modalWrap: document.getElementById('modal-wrap'),
      modalBox: document.getElementById('modal-box'),
      tooltip: document.getElementById('tooltip'),
      banner: document.getElementById('banner'),
      toast: document.getElementById('toast'),
      ultFlash: document.getElementById('ult-flash'),
      deathWrap: document.getElementById('death-wrap'),
      logBox: document.getElementById('combat-log'),
      minimap: document.getElementById('minimap'),
    };

    window.addEventListener('mousemove', (e) => {
      this.mx = e.clientX;
      this.my = e.clientY;
      if (this.el.tooltip.classList.contains('show')) this.posTooltip();
    });

    this.el.modalWrap.addEventListener('mousedown', (e) => {
      if (e.target === this.el.modalWrap) this.close();
    });

    this.initTitleParticles();
    this.showTitle();

    const uiLoop = () => {
      this.heroPrevAnim += 0.016;
      if (DB.loaded) {
        this.drawHeroPreview('create-hero-cv', this.selCls, null);
        if (this.modal === 'char' && G.player) {
          this.drawHeroPreview('char-hero-cv', G.player.cls, G.player);
        }
      }
      requestAnimationFrame(uiLoop);
    };
    requestAnimationFrame(uiLoop);
  },

  initTitleParticles() {
    const cv = document.getElementById('title-particles');
    if (!cv) return;
    const ctx = cv.getContext('2d');
    const resize = () => { cv.width = window.innerWidth; cv.height = window.innerHeight; };
    resize();
    window.addEventListener('resize', resize);
    const pts = Array.from({ length: 65 }, () => ({
      x: Math.random() * window.innerWidth,
      y: Math.random() * window.innerHeight,
      r: U.rand(1.2, 3.6),
      vx: U.rand(-18, 18),
      vy: U.rand(-45, -14),
      a: Math.random(),
      c: U.pick(['#ffd76a', '#ff8a3c', '#8fd8ff', '#d49bff']),
    }));
    const step = () => {
      if (!this.el.title.classList.contains('hidden')) {
        ctx.clearRect(0, 0, cv.width, cv.height);
        ctx.globalCompositeOperation = 'lighter';
        for (const p of pts) {
          p.x += p.vx * 0.016; p.y += p.vy * 0.016; p.a += 0.025;
          if (p.y < -10) { p.y = cv.height + 10; p.x = Math.random() * cv.width; }
          if (p.x < -10) p.x = cv.width + 10;
          if (p.x > cv.width + 10) p.x = -10;
          const alpha = 0.35 + Math.sin(p.a) * 0.3;
          ctx.fillStyle = U.rgba(p.c, Math.max(0.05, alpha));
          ctx.beginPath(); ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2); ctx.fill();
        }
      }
      requestAnimationFrame(step);
    };
    requestAnimationFrame(step);
  },

  drawHeroPreview(canvasId, cls, playerObj) {
    const cv = document.getElementById(canvasId);
    if (!cv || cv.offsetParent === null) return;
    const ctx = cv.getContext('2d');
    ctx.clearRect(0, 0, cv.width, cv.height);
    const hasSheet = !!DB.CLASSES[cls].spriteSheet;
    ctx.save();
    ctx.translate(cv.width / 2, cv.height * (hasSheet ? 0.88 : 0.78));
    const sc = hasSheet ? 1.55 : 2.1;
    ctx.scale(sc, sc);
    const w = playerObj && playerObj.equip ? playerObj.equip.weapon : null;
    const maxR = playerObj ? Math.max(...DB.SLOT_ORDER.map(s => playerObj.equip[s] ? playerObj.equip[s].rarity : 0)) : 3;
    const period = this.heroPrevAnim % 4.0;
    const atk = period < 0.45 ? period / 0.45 : -1;
    const moving = hasSheet && period >= 1.2 && period < 3.4;
    Sprites.hero(ctx, {
      cls,
      facing: 0.15,
      moving,
      walk: this.heroPrevAnim * 9,
      t: this.heroPrevAnim,
      atk,
      aura: maxR >= 4 ? DB.RARITY[maxR].color : DB.CLASSES[cls].accent,
      wTier: w ? w.tier : (playerObj ? 0 : 4),
      wRarity: w ? w.rarity : (playerObj ? 0 : 3),
    });
    ctx.restore();
  },

  // ---------- MÀN HÌNH CHÍNH & TẠO NHÂN VẬT ----------
  showTitle() {
    this.hideTooltip();
    this.el.hud.classList.add('hidden');
    this.el.deathWrap.classList.add('hidden');
    this.el.title.classList.remove('hidden');
    this.el.createView.classList.add('hidden');
    this.el.slotsView.classList.remove('hidden');
    this.renderSaveSlots();
  },

  renderSaveSlots() {
    let html = `<div class="slots-grid">`;
    for (let s = 0; s < 3; s++) {
      const data = SaveSys.load(s);
      if (data && DB.CLASSES[data.cls]) {
        const C = DB.CLASSES[data.cls];
        const z = DB.ZONES[data.zone || 0] || DB.ZONES[0];
        const mins = Math.floor((data.playTime || 0) / 60);
        const timeStr = mins >= 60 ? `${Math.floor(mins / 60)}g ${mins % 60}p` : `${mins} phút`;
        html += `
          <div class="save-card has-data" onclick="UI.playSlot(${s})">
            <div class="save-portrait" style="border-color:${C.color}">
              <img src="assets/${data.cls}.jpg" alt="${C.name}">
              <span class="save-lv">Lv.${data.lv}</span>
            </div>
            <div class="save-info">
              <div class="save-name">${this.esc(data.name)}</div>
              <div class="save-cls" style="color:${C.accent}">${C.name} · ${C.title}</div>
              <div class="save-meta">📍 ${z.name}${z.safe ? ' (An Toàn)' : ` (Tầng ${(data.floors[data.zone] || 0) + 1})`}</div>
              <div class="save-meta">💰 ${U.fmt(data.gold || 0)} · ⏱ ${timeStr} · 💀 ${U.fmt(data.kills || 0)}</div>
            </div>
            <div class="save-actions">
              <button class="btn-gold" onclick="event.stopPropagation(); UI.playSlot(${s})">▶ Tiếp Tục</button>
              <button class="btn-danger-sm" title="Xoá nhân vật" onclick="event.stopPropagation(); UI.deleteSlot(${s})">🗑</button>
            </div>
          </div>`;
      } else {
        html += `
          <div class="save-card empty" onclick="UI.openCreate(${s})">
            <div class="empty-plus">✦</div>
            <div class="empty-title">Ô Nhân Vật ${s + 1}</div>
            <div class="empty-sub">Nhấn để khởi tạo anh hùng mới</div>
          </div>`;
      }
    }
    html += `</div>`;
    document.getElementById('slots-container').innerHTML = html;
  },

  playSlot(s) {
    AudioSys.init(); AudioSys.play('click');
    const data = SaveSys.load(s);
    if (!data) { this.openCreate(s); return; }
    Game.start(s, data);
  },

  deleteSlot(s) {
    AudioSys.init(); AudioSys.play('click');
    const d = SaveSys.load(s);
    if (!d) return;
    if (confirm(`Xoá vĩnh viễn nhân vật "${d.name}" (Cấp ${d.lv})?`)) {
      SaveSys.del(s);
      this.renderSaveSlots();
    }
  },

  openCreate(s) {
    AudioSys.init(); AudioSys.play('click');
    this.selSlot = s;
    this.selCls = Object.keys(DB.CLASSES)[0] || 'warrior';
    this.el.slotsView.classList.add('hidden');
    this.el.createView.classList.remove('hidden');
    const inp = document.getElementById('hero-name-input');
    if (!inp.value.trim()) inp.value = U.pick(RANDOM_NAMES);
    this.renderCreateClass();
  },

  backToSlots() {
    AudioSys.play('click');
    this.el.createView.classList.add('hidden');
    this.el.slotsView.classList.remove('hidden');
  },

  randomName() {
    AudioSys.play('click');
    document.getElementById('hero-name-input').value = U.pick(RANDOM_NAMES);
  },

  selectClass(cls) {
    AudioSys.init(); AudioSys.play('click');
    this.selCls = cls;
    this.renderCreateClass();
  },

  renderCreateClass() {
    const cardsHtml = Object.entries(DB.CLASSES).map(([id, c]) => `
      <div class="cls-card ${this.selCls === id ? 'active' : ''}" style="--cls-col:${c.color}; --cls-acc:${c.accent}" onclick="UI.selectClass('${id}')">
        <div class="cls-img-wrap">
          <img src="assets/${id}.jpg" alt="${c.name}">
          <div class="cls-img-overlay"></div>
          <div class="cls-card-title">
            <div class="cls-name">${c.name}</div>
            <div class="cls-sub">${c.title}</div>
          </div>
        </div>
      </div>
    `).join('');
    document.getElementById('cls-cards').innerHTML = cardsHtml;

    const C = DB.CLASSES[this.selCls];
    let ratingsHtml = '';
    for (const [k, v] of Object.entries(C.rating)) {
      ratingsHtml += `
        <div class="rate-row">
          <span>${k}</span>
          <div class="rate-bars">${Array.from({ length: 5 }, (_, i) => `<i class="${i < v ? 'on' : ''}" style="${i < v ? `background:${C.accent}` : ''}"></i>`).join('')}</div>
        </div>`;
    }

    const skillsHtml = C.skills.map((sid) => {
      const sk = DB.SKILLS[sid];
      return `
        <div class="create-sk" onmouseenter="UI.hoverCreateSkill('${sid}')" onmouseleave="UI.hideTooltip()">
          <div class="sk-emblem" style="background:linear-gradient(135deg, ${sk.c1}, ${sk.c2})">${sk.icon}</div>
          <div class="create-sk-meta">
            <div class="create-sk-name">${sk.name} ${sk.ult ? '<span class="ult-tag">ULT</span>' : ''}</div>
            <div class="create-sk-lv">Cấp ${sk.unlock}</div>
          </div>
        </div>`;
    }).join('');

    document.getElementById('cls-detail').innerHTML = `
      <div class="cls-detail-head">
        <div>
          <h3 style="color:${C.accent}">${C.name} — ${C.title}</h3>
          <p class="cls-desc">${C.desc}</p>
        </div>
        <canvas id="create-hero-cv" width="150" height="150"></canvas>
      </div>
      <div class="cls-ratings">${ratingsHtml}</div>
      <div class="cls-sk-label">Bộ Kỹ Năng Độc Quyền</div>
      <div class="create-sk-grid">${skillsHtml}</div>
    `;
  },

  hoverCreateSkill(sid) {
    const sk = DB.SKILLS[sid];
    if (!sk) return;
    this.showRawTooltip(`<div class="tt-name" style="color:${sk.c1}">${sk.icon} ${sk.name}</div><div class="tt-sub">Mở khoá cấp ${sk.unlock} · Hồi chiêu ${sk.cd}s · ${sk.mp} Mana</div><div class="tt-sep"></div><div class="tt-desc">${DB.skillDesc(sid, 1)}</div>`);
  },

  confirmCreate() {
    AudioSys.init(); AudioSys.play('victory');
    const raw = document.getElementById('hero-name-input').value.trim();
    const name = (raw || U.pick(RANDOM_NAMES)).slice(0, 18);
    const p = CombatSys.newPlayer(name, this.selCls);
    Game.start(this.selSlot, p);
    SaveSys.save();
  },

  // ---------- HUD TRONG GAME ----------
  showHUD() {
    this.el.title.classList.add('hidden');
    this.el.hud.classList.remove('hidden');
    const p = G.player, C = DB.CLASSES[p.cls];
    document.getElementById('hud-avatar').src = `assets/${p.cls}.jpg`;
    document.getElementById('hud-avatar-wrap').style.borderColor = C.accent;
    document.getElementById('hud-name').textContent = p.name;
    document.getElementById('hud-cls').textContent = C.name;
    document.getElementById('hud-cls').style.color = C.accent;
    document.getElementById('pot-hp-img').src = Sprites.potionIcon('hp');
    document.getElementById('pot-mp-img').src = Sprites.potionIcon('mp');
    this.buildSkillBar();
    this.refreshZone();
    this.syncAutoBtn();
  },

  buildSkillBar() {
    const p = G.player, ids = DB.CLASSES[p.cls].skills;
    const wrap = document.getElementById('skill-slots');
    wrap.innerHTML = ids.map((id, i) => {
      const sk = DB.SKILLS[id];
      return `
        <div class="act-slot sk-slot ${sk.ult ? 'ult-slot' : ''}" id="hud-sk-${i}"
             onclick="SkillSys.cast(${i})"
             onmouseenter="UI.hoverSkill(${i})"
             onmouseleave="UI.hideTooltip()">
          <div class="sk-bg" style="background:linear-gradient(145deg, ${sk.c1}, ${sk.c2})">
            <span class="sk-ico">${sk.icon}</span>
          </div>
          <div class="cd-curtain" id="hud-sk-cd-${i}"></div>
          <div class="cd-num" id="hud-sk-num-${i}"></div>
          <span class="key-badge">${i + 1}</span>
          <span class="mp-badge">${sk.mp}</span>
          <div class="sk-lock" id="hud-sk-lock-${i}">🔒</div>
        </div>`;
    }).join('');
  },

  hoverSkill(i) {
    if (!G.player) return;
    const p = G.player, id = DB.CLASSES[p.cls].skills[i], sk = DB.SKILLS[id];
    const lv = p.skillLv[id] || 0;
    const effLv = Math.max(1, lv);
    const effCd = DB.skillCooldown(id, effLv, p.st.cdr).toFixed(1);
    const status = lv > 0
      ? `<span style="color:#5ee26a">Cấp ${lv}/${DB.SKILL_MAX}</span>`
      : (p.lv < sk.unlock ? `<span style="color:#ff6a6a">Cần nhân vật cấp ${sk.unlock}</span>` : `<span style="color:#ffd76a">Chưa học (Nhấn K)</span>`);
    this.showRawTooltip(`
      <div class="tt-name" style="color:${sk.c1}">${sk.icon} ${sk.name} <span class="tt-hotkey">[Phím ${i + 1}]</span></div>
      <div class="tt-sub">${status} · 💧 ${sk.mp} Mana · ⏱ ${effCd}s</div>
      <div class="tt-sep"></div>
      <div class="tt-desc">${DB.skillDesc(id, effLv)}</div>
    `);
  },

  skillFlash(i) {
    const el = document.getElementById('hud-sk-' + i);
    if (!el) return;
    el.classList.remove('cast-pop');
    void el.offsetWidth;
    el.classList.add('cast-pop');
  },

  ultFlash(color) {
    const el = this.el.ultFlash;
    el.style.background = `radial-gradient(circle at center, transparent 35%, ${U.rgba(color, 0.45)} 100%)`;
    el.classList.remove('active');
    void el.offsetWidth;
    el.classList.add('active');
  },

  refreshZone() {
    if (!G.player) return;
    const p = G.player, z = DB.ZONES[p.zone], f = p.floors[p.zone] || 0;
    const step = DB.monstersCfg.world.floorLvStep || 4;
    document.getElementById('hud-zone-name').textContent = z.name;
    document.getElementById('hud-zone-sub').textContent = z.safe
      ? '🏮 Khu An Toàn · Hồi Phục'
      : `Tầng ${f + 1} · Quái Lv.${z.lv + f * step}+`;
  },

  toggleAuto() {
    if (!G.running) return;
    AudioSys.init(); AudioSys.play('click');
    G.auto = !G.auto;
    if (G.auto && this.modal && this.modal !== 'menu') G.paused = false;
    this.syncAutoBtn();
    this.toast(G.auto ? '⚔ Tự động chiến đấu: BẬT' : '✋ Tự động chiến đấu: TẮT');
  },

  syncAutoBtn() {
    const btn = document.getElementById('btn-auto');
    if (btn) btn.classList.toggle('on', G.auto);
  },

  toggleSound() {
    AudioSys.init();
    AudioSys.on = !AudioSys.on;
    if (AudioSys.on) AudioSys.play('click');
    document.getElementById('btn-sound').textContent = AudioSys.on ? '🔊' : '🔇';
    if (this.modal === 'menu') this.renderMenuModal();
  },

  update() {
    const p = G.player;
    if (!p) return;
    const st = p.st;

    document.getElementById('hud-lv').textContent = p.lv;
    document.getElementById('hud-power').textContent = '⚜ ' + U.fmt(st.power);
    document.getElementById('hud-gold').textContent = '💰 ' + U.fmt(p.gold);

    const hpPct = U.clamp(p.hp / st.maxHp * 100, 0, 100);
    const mpPct = U.clamp(p.mp / st.maxMp * 100, 0, 100);
    const need = DB.xpNeed(p.lv);
    const xpPct = U.clamp(p.xp / need * 100, 0, 100);

    document.getElementById('hud-hp-fill').style.width = hpPct.toFixed(1) + '%';
    document.getElementById('hud-hp-txt').textContent = `${U.fmt(Math.ceil(p.hp))} / ${U.fmt(st.maxHp)}`;
    document.getElementById('hud-mp-fill').style.width = mpPct.toFixed(1) + '%';
    document.getElementById('hud-mp-txt').textContent = `${U.fmt(Math.ceil(p.mp))} / ${U.fmt(st.maxMp)}`;
    document.getElementById('hud-xp-fill').style.width = xpPct.toFixed(1) + '%';
    document.getElementById('hud-xp-txt').textContent = `Cấp ${p.lv} · EXP ${U.fmt(p.xp)} / ${U.fmt(need)} (${xpPct.toFixed(1)}%)`;

    const buffEl = document.getElementById('hud-buffs');
    if (p.buffs.length) {
      buffEl.innerHTML = p.buffs.map(b => `<div class="buff-pill"><span>${b.icon}</span><b>${b.t.toFixed(1)}s</b></div>`).join('');
    } else if (buffEl.innerHTML) buffEl.innerHTML = '';

    const ids = DB.CLASSES[p.cls].skills;
    for (let i = 0; i < 4; i++) {
      const id = ids[i], sk = DB.SKILLS[id], lv = p.skillLv[id] || 0;
      const cd = p.cd[id] || 0;
      const maxCd = DB.skillCooldown(id, lv, st.cdr);
      const curtain = document.getElementById('hud-sk-cd-' + i);
      const num = document.getElementById('hud-sk-num-' + i);
      const lock = document.getElementById('hud-sk-lock-' + i);
      const slot = document.getElementById('hud-sk-' + i);
      if (!slot) continue;
      lock.style.display = lv > 0 ? 'none' : 'flex';
      slot.classList.toggle('oom', lv > 0 && p.mp < sk.mp);
      if (cd > 0 && lv > 0) {
        curtain.style.height = U.clamp(cd / maxCd * 100, 0, 100) + '%';
        num.textContent = cd >= 1 ? Math.ceil(cd) : cd.toFixed(1);
      } else {
        curtain.style.height = '0%';
        num.textContent = '';
      }
    }

    const potCdMax = DB.itemsCfg.economy.potions.cooldown || 0.8;
    document.getElementById('pot-hp-cnt').textContent = p.potions.hp;
    document.getElementById('pot-mp-cnt').textContent = p.potions.mp;
    const pcd = p.potCd > 0 ? U.clamp(p.potCd / potCdMax * 100, 0, 100) + '%' : '0%';
    document.getElementById('pot-hp-cd').style.height = pcd;
    document.getElementById('pot-mp-cd').style.height = pcd;

    const charBadge = document.getElementById('badge-char');
    const skBadge = document.getElementById('badge-skills');
    charBadge.style.display = (p.statPts > 0 || this.invNew) ? 'block' : 'none';
    charBadge.textContent = p.statPts > 0 ? p.statPts : '!';
    skBadge.style.display = p.skillPts > 0 ? 'block' : 'none';
    skBadge.textContent = p.skillPts;

    const bossHud = document.getElementById('boss-hud');
    const progHud = document.getElementById('boss-prog-hud');
    const progBar = document.getElementById('boss-prog-bar');
    const huntBtn = document.getElementById('btn-go-hunt');
    const curZone = DB.ZONES[p.zone];
    if (curZone && curZone.safe) {
      bossHud.classList.add('hidden');
      progHud.classList.remove('hidden');
      if (progBar) progBar.classList.add('hidden');
      document.getElementById('btn-summon-boss').classList.add('hidden');
      if (huntBtn) huntBtn.classList.remove('hidden');
      const W = DB.WORLD_SIZE;
      const inSafe = !curZone.safeRadius || U.d2(p.x, p.y, W / 2, W / 2) < curZone.safeRadius * curZone.safeRadius;
      const qTxt = p.newbieQuest
        ? (p.newbieQuest.done ? ' · 🍵 Trả NV Chủ Quán Trà!' : ` · 🍵 NV Tân Thủ: ${p.newbieQuest.count}/${p.newbieQuest.goal}`)
        : '';
      document.getElementById('boss-prog-txt').textContent = (inSafe
        ? '🏮 Nội Thành An Toàn (4 Cổng Đông–Tây–Nam–Bắc)'
        : '⚔ Ngoại Thành Luyện Cấp (Thỏ, Gà, Nhím, Heo, Hươu)') + qTxt;
    } else if (G.boss && !G.boss.dead) {
      bossHud.classList.remove('hidden');
      progHud.classList.add('hidden');
      const b = G.boss;
      const ratio = U.clamp(b.hp / b.maxHp, 0, 1);
      this.bossTrailHp = U.lerp(this.bossTrailHp, ratio, 0.08);
      document.getElementById('boss-name').textContent = `☠ ${b.d.name} · Cấp ${b.lv}`;
      document.getElementById('boss-hp-fill').style.width = (ratio * 100).toFixed(2) + '%';
      document.getElementById('boss-hp-trail').style.width = (this.bossTrailHp * 100).toFixed(2) + '%';
      document.getElementById('boss-hp-txt').textContent = `${U.fmt(Math.ceil(b.hp))} / ${U.fmt(b.maxHp)} (${(ratio * 100).toFixed(1)}%)`;
    } else {
      bossHud.classList.add('hidden');
      progHud.classList.remove('hidden');
      if (progBar) progBar.classList.remove('hidden');
      if (huntBtn) huntBtn.classList.add('hidden');
      this.bossTrailHp = 1;
      const req = DB.BOSS_KILLS;
      const ready = G.zoneKills >= req;
      const pct = U.clamp(G.zoneKills / req * 100, 0, 100);
      document.getElementById('boss-prog-fill').style.width = pct + '%';
      const btn = document.getElementById('btn-summon-boss');
      const txt = document.getElementById('boss-prog-txt');
      if (ready) {
        btn.classList.remove('hidden');
        txt.textContent = '🔥 Ấn khí đã tụ đủ!';
      } else {
        btn.classList.add('hidden');
        txt.textContent = `Diệt quái gọi Trùm: ${G.zoneKills} / ${req}`;
      }
    }

    if (G.frame % 2 === 0) Game.drawMinimap(this.el.minimap);

    const mGold = document.getElementById('modal-gold-live');
    if (mGold) mGold.textContent = U.fmt(p.gold);
    if (this.modal === 'shop' && p.shop) {
      const rem = Math.max(0, Math.ceil((p.shop.next - Date.now()) / 1000));
      const tEl = document.getElementById('shop-timer');
      if (tEl) tEl.textContent = `${String(Math.floor(rem / 60)).padStart(2, '0')}:${String(rem % 60).padStart(2, '0')}`;
      if (rem <= 0) { ShopSys.ensure(); this.renderShopModal(); }
    }
  },

  // ---------- THÔNG BÁO, BANNER, LOG, DEATH ----------
  log(html) {
    const box = this.el.logBox;
    if (!box) return;
    const row = document.createElement('div');
    row.className = 'log-row';
    row.innerHTML = html;
    box.appendChild(row);
    while (box.children.length > 32) box.removeChild(box.firstChild);
    box.scrollTop = box.scrollHeight;
  },

  toast(msg) {
    const el = this.el.toast;
    el.textContent = msg;
    el.classList.add('show');
    clearTimeout(this.toastTimer);
    this.toastTimer = setTimeout(() => el.classList.remove('show'), 2200);
  },

  banner(title, sub = '', color = '#ffd76a', dur = 2.5) {
    const el = this.el.banner;
    el.innerHTML = `
      <div class="bn-line" style="background:linear-gradient(90deg, transparent, ${color}, transparent)"></div>
      <div class="bn-title" style="color:${color}; text-shadow:0 0 22px ${U.rgba(color.startsWith('#') ? color : '#ffd76a', 0.65)}">${title}</div>
      ${sub ? `<div class="bn-sub">${sub}</div>` : ''}
      <div class="bn-line" style="background:linear-gradient(90deg, transparent, ${color}, transparent)"></div>
    `;
    el.classList.remove('show');
    void el.offsetWidth;
    el.classList.add('show');
    clearTimeout(this.bannerTimer);
    this.bannerTimer = setTimeout(() => el.classList.remove('show'), dur * 1000);
  },

  death(lost) {
    this.el.deathWrap.classList.remove('hidden');
    document.getElementById('death-lost').textContent = U.fmt(lost);
  },
  deathTick(sec) {
    const el = document.getElementById('death-sec');
    if (el) el.textContent = Math.max(0, sec).toFixed(1);
  },
  hideDeath() {
    this.el.deathWrap.classList.add('hidden');
  },

  markInvNew() {
    if (this.modal !== 'char') this.invNew = true;
    else this.renderCharModal();
  },

  // ---------- TOOLTIP ----------
  showItemTooltip(item, compare) {
    if (!item) return;
    this.showRawTooltip(InventorySys.tooltipHTML(item, compare));
  },

  showRawTooltip(html) {
    const tt = this.el.tooltip;
    tt.innerHTML = html;
    tt.classList.add('show');
    this.posTooltip();
  },

  posTooltip() {
    const tt = this.el.tooltip;
    const pad = 14;
    const rect = tt.getBoundingClientRect();
    let x = (this.mx || 0) + 16;
    let y = (this.my || 0) + 16;
    if (x + rect.width + pad > window.innerWidth) x = (this.mx || 0) - rect.width - 14;
    if (y + rect.height + pad > window.innerHeight) y = window.innerHeight - rect.height - pad;
    if (x < pad) x = pad;
    if (y < pad) y = pad;
    tt.style.left = x + 'px';
    tt.style.top = y + 'px';
  },

  hideTooltip() {
    this.el.tooltip.classList.remove('show');
  },

  // ---------- HỆ THỐNG CỬA SỔ (MODALS) ----------
  open(name) {
    if (!G.running) return;
    AudioSys.init(); AudioSys.play('click');
    if (this.modal === name) { this.close(); return; }
    this.hideTooltip();
    this.modal = name;
    this.el.modalWrap.classList.remove('hidden');
    G.paused = (name === 'menu') || !G.auto;

    if (name === 'char') { this.invNew = false; this.renderCharModal(); }
    else if (name === 'skills') this.renderSkillsModal();
    else if (name === 'shop') { ShopSys.ensure(); this.renderShopModal(); }
    else if (name === 'map') this.renderMapModal();
    else if (name === 'menu') this.renderMenuModal();
  },

  close() {
    if (!this.modal) return;
    AudioSys.play('click');
    this.hideTooltip();
    this.modal = null;
    this.el.modalWrap.classList.add('hidden');
    G.paused = false;
  },

  modalHeader(icon, title, activeTab) {
    const p = G.player;
    const tabs = [
      ['char', '🎒 Nhân Vật (C)'],
      ['skills', '⚡ Kỹ Năng (K)'],
      ['shop', '🏪 Cửa Hàng (B)'],
      ['map', '🗺️ Bản Đồ (M)'],
      ['menu', '⚙️ Hệ Thống'],
    ];
    return `
      <div class="md-header">
        <div class="md-title"><span>${icon}</span> ${title}</div>
        <div class="md-tabs">
          ${tabs.map(([id, lb]) => `<button class="md-tab ${activeTab === id ? 'active' : ''}" onclick="UI.modal=null; UI.open('${id}')">${lb}</button>`).join('')}
        </div>
        <div class="md-gold">💰 <b id="modal-gold-live">${U.fmt(p.gold)}</b></div>
        <button class="md-close" onclick="UI.close()">✕</button>
      </div>`;
  },

  // ---------- 1. NHÂN VẬT, TÚI ĐỒ & LÒ RÈN ----------
  renderCharModal() {
    const p = G.player, maxInv = InventorySys.maxSize();
    CombatSys.computeStats(p);
    const st = p.st, C = DB.CLASSES[p.cls];

    const equipSlotHtml = (slot) => {
      const it = p.equip[slot];
      const R = it ? DB.RARITY[it.rarity] : null;
      const isSel = this.selItem && this.selItem.src === 'equip' && this.selItem.slot === slot;
      return `
        <div class="eq-slot ${it ? 'filled' : ''} ${isSel ? 'selected' : ''}"
             style="${it ? `border-color:${R.color}; box-shadow:inset 0 0 14px ${U.rgba(R.color, 0.28)}` : ''}"
             onclick="UI.clickEquipSlot('${slot}')"
             ondblclick="UI.unequip('${slot}')"
             oncontextmenu="event.preventDefault(); UI.unequip('${slot}')"
             onmouseenter="UI.hoverEquip('${slot}')"
             onmouseleave="UI.hideTooltip()">
          ${it
            ? `<img src="${Sprites.itemIcon(it)}">
               ${it.enh ? `<span class="it-enh">+${it.enh}</span>` : ''}
               <span class="it-lv">Lv${it.ilvl}</span>`
            : `<span class="eq-placeholder">${DB.SLOTS[slot].icon}<small>${DB.SLOTS[slot].name}</small></span>`}
        </div>`;
    };

    const totalAllocated = p.stats.str + p.stats.vit + p.stats.int + p.stats.agi;
    const resetCost = Math.max(100, p.lv * 40);
    const statRows = Object.entries(DB.STAT_INFO).map(([k, inf]) => `
      <div class="stat-alloc-row">
        <div class="sa-name"><span>${inf.icon}</span><div><b>${inf.name}</b><small>${inf.desc}</small></div></div>
        <div class="sa-val">${p.stats[k]}</div>
        <div class="sa-btns">
          <button ${p.statPts < 1 ? 'disabled' : ''} onclick="UI.addStat('${k}', 1)">+1</button>
          <button ${p.statPts < 5 ? 'disabled' : ''} onclick="UI.addStat('${k}', 5)">+5</button>
        </div>
      </div>`).join('');

    const statList = [
      ['Máu tối đa', U.fmt(Math.round(st.maxHp))],
      ['Mana tối đa', U.fmt(Math.round(st.maxMp))],
      ['Tấn công', U.fmt(Math.round(st.atk))],
      ['Phòng thủ', U.fmt(Math.round(st.def))],
      ['Tỉ lệ chí mạng', st.crit.toFixed(1) + '%'],
      ['ST chí mạng', Math.round(st.critDmg) + '%'],
      ['Tốc độ đánh', st.attackRate.toFixed(2) + '/s'],
      ['Tốc độ chạy', Math.round(st.moveSpeed)],
      ['Hút máu', st.lifesteal.toFixed(1) + '%'],
      ['Giảm hồi chiêu', Math.round(st.cdr) + '%'],
      ['ST kỹ năng', '+' + Math.round(st.skillDmg) + '%'],
      ['Tìm vàng / Đồ hiếm', `+${Math.round(st.goldFind)}% / +${Math.round(st.magicFind)}%`],
    ];

    let rightHtml = '';
    if (this.charTab === 'bag') {
      let cells = '';
      for (let i = 0; i < maxInv; i++) {
        const it = p.inv[i];
        if (it) {
          const R = DB.RARITY[it.rarity];
          const eq = p.equip[it.slot];
          const upg = !eq || InventorySys.power(it) > InventorySys.power(eq);
          const isSel = this.selItem && this.selItem.src === 'inv' && this.selItem.item.id === it.id;
          cells += `
            <div class="inv-cell filled ${isSel ? 'selected' : ''}"
                 style="border-color:${R.color}; box-shadow:inset 0 0 12px ${U.rgba(R.color, 0.25)}"
                 onclick="UI.clickInvItem(${i})"
                 ondblclick="UI.equipFromInv(${i})"
                 oncontextmenu="event.preventDefault(); UI.equipFromInv(${i})"
                 onmouseenter="UI.hoverInv(${i})"
                 onmouseleave="UI.hideTooltip()">
              <img src="${Sprites.itemIcon(it)}">
              ${it.enh ? `<span class="it-enh">+${it.enh}</span>` : ''}
              <span class="it-lv">Lv${it.ilvl}</span>
              ${upg ? `<span class="it-upg" title="Mạnh hơn trang bị hiện tại">▲</span>` : ''}
            </div>`;
        } else {
          cells += `<div class="inv-cell"></div>`;
        }
      }

      let selBar = `<div class="sel-item-bar empty-sel">💡 Nhấp chọn trang bị để xem tác vụ, hoặc <b>nhấp đúp / chuột phải</b> để trang bị nhanh.</div>`;
      if (this.selItem && this.selItem.item) {
        const it = this.selItem.item, R = DB.RARITY[it.rarity];
        const isInv = this.selItem.src === 'inv';
        const cmp = isInv ? p.equip[it.slot] : null;
        const diff = cmp ? InventorySys.power(it) - InventorySys.power(cmp) : 0;
        selBar = `
          <div class="sel-item-bar" style="border-color:${R.color}">
            <img class="sel-ico" src="${Sprites.itemIcon(it)}">
            <div class="sel-meta">
              <div class="sel-title" style="color:${R.color}">${it.name} ${it.enh ? `+${it.enh}` : ''} <small>(${R.name} · Lv.${it.ilvl})</small></div>
              <div class="sel-sub">⚜ Lực chiến: <b>${InventorySys.power(it)}</b> ${cmp ? `<span class="${diff >= 0 ? 'up' : 'down'}">(${diff >= 0 ? '▲ +' : '▼ '}${diff} so với đang mặc)</span>` : ''}</div>
            </div>
            <div class="sel-actions">
              ${isInv
                ? `<button class="btn-gold-sm" onclick="UI.equipSelected()">⚔ Trang Bị</button>
                   <button class="btn-blue-sm" onclick="UI.openForgeWithSelected()">🔨 Cường Hoá</button>
                   <button class="btn-danger-sm" onclick="UI.sellSelected()">💰 Bán (${U.fmt(InventorySys.sellPrice(it))})</button>`
                : `<button class="btn-blue-sm" onclick="UI.openForgeWithSelected()">🔨 Cường Hoá</button>
                   <button class="btn-dark-sm" onclick="UI.unequip('${this.selItem.slot}')">⬇ Tháo Ra</button>`}
            </div>
          </div>`;
      }

      rightHtml = `
        <div class="bag-toolbar">
          <div class="sub-tabs">
            <button class="sub-tab active" onclick="UI.switchCharTab('bag')">🎒 Túi Đồ (${p.inv.length}/${maxInv})</button>
            <button class="sub-tab" onclick="UI.switchCharTab('forge')">🔨 Lò Rèn Cường Hoá</button>
          </div>
          <div class="bag-tools">
            <button class="btn-dark-sm" onclick="UI.sortInv()">⇅ Sắp xếp</button>
            <button class="btn-dark-sm" onclick="UI.sellAllBelow(1)">💰 Bán Thường & Tốt</button>
            <button class="btn-dark-sm" onclick="UI.sellAllBelow(2)">💰 Bán ≤ Hiếm</button>
          </div>
        </div>
        <div class="inv-grid">${cells}</div>
        ${selBar}
        <div class="autosell-bar">
          <span>⚙ Tự động bán đồ rơi xuống đất:</span>
          ${[[-1, 'Tắt'], [0, 'Thường'], [1, '≤ Tốt'], [2, '≤ Hiếm']].map(([v, lb]) =>
            `<button class="chip ${p.autoSell === v ? 'on' : ''}" onclick="UI.setAutoSell(${v})">${lb}</button>`
          ).join('')}
        </div>`;
    } else {
      const candidates = [
        ...DB.SLOT_ORDER.filter(s => p.equip[s]).map(s => ({ item: p.equip[s], tag: 'Đang mặc' })),
        ...p.inv.map(it => ({ item: it, tag: 'Trong túi' })),
      ];
      if (!this.forgeItem || !candidates.some(c => c.item.id === this.forgeItem.id)) {
        this.forgeItem = candidates.length ? candidates[0].item : null;
      }
      const fi = this.forgeItem;
      const enhStep = DB.itemsCfg.enhancement.bonusPerLevel;
      let forgeMain = `<div class="forge-empty">Chưa có trang bị nào để cường hoá.</div>`;
      if (fi) {
        const R = DB.RARITY[fi.rarity];
        const cost = InventorySys.enhCost(fi);
        const chance = Math.round(InventorySys.enhChance(fi) * 100);
        const emNow = 1 + fi.enh * enhStep, emNext = 1 + (fi.enh + 1) * enhStep;
        const mainPreview = Object.entries(fi.main).map(([k, val]) => {
          const pct = ['crit', 'speed', 'skillDmg'].includes(k);
          const v0 = Math.round(val * (pct ? 1 : emNow));
          const v1 = Math.round(val * (pct ? 1 : emNext));
          return `<div class="fg-stat-row"><span>${InventorySys.statLabel(k)}</span><b>+${v0}${pct ? '%' : ''} <i class="arr">➜</i> <span class="up">+${v1}${pct ? '%' : ''}</span></b></div>`;
        }).join('');

        forgeMain = `
          <div class="forge-stage">
            <div class="forge-anvil" id="forge-anvil" style="border-color:${R.color}; box-shadow:0 0 28px ${U.rgba(R.color, 0.35)}">
              <img src="${Sprites.itemIcon(fi)}">
              <span class="fg-lv">+${fi.enh}</span>
            </div>
            <div class="forge-name" style="color:${R.color}">${fi.name} <span class="enh">+${fi.enh} ➜ +${fi.enh + 1}</span></div>
            <div class="forge-sub">${R.name} · Cấp ${fi.ilvl} · Lực chiến ${InventorySys.power(fi)}</div>
            <div class="forge-stats">${mainPreview}</div>
            <div class="forge-meta">
              <div>Tỉ lệ thành công: <b style="color:${chance >= 70 ? '#5ee26a' : chance >= 45 ? '#ffd76a' : '#ff6a6a'}">${chance}%</b></div>
              <div>Chi phí: <b style="color:${p.gold >= cost ? '#ffd76a' : '#ff5a5a'}">💰 ${U.fmt(cost)}</b></div>
            </div>
            <div class="forge-note">🛡 Thất bại không làm mất hay giảm cấp trang bị!</div>
            <button class="btn-gold forge-btn" ${p.gold < cost ? 'disabled' : ''} onclick="UI.doEnhance()">🔨 Cường Hoá +${fi.enh + 1}</button>
          </div>`;
      }

      rightHtml = `
        <div class="bag-toolbar">
          <div class="sub-tabs">
            <button class="sub-tab" onclick="UI.switchCharTab('bag')">🎒 Túi Đồ (${p.inv.length}/${maxInv})</button>
            <button class="sub-tab active" onclick="UI.switchCharTab('forge')">🔨 Lò Rèn Cường Hoá</button>
          </div>
        </div>
        <div class="forge-layout">
          <div class="forge-list">
            ${candidates.map(({ item, tag }) => {
              const R = DB.RARITY[item.rarity];
              const act = fi && fi.id === item.id;
              return `
                <div class="fg-item ${act ? 'active' : ''}" onclick="UI.selectForgeItem('${item.id}')">
                  <img src="${Sprites.itemIcon(item)}" style="border-color:${R.color}">
                  <div class="fg-item-info">
                    <div style="color:${R.color}">${item.name} ${item.enh ? `+${item.enh}` : ''}</div>
                    <small>${tag} · ⚜ ${InventorySys.power(item)}</small>
                  </div>
                </div>`;
            }).join('')}
          </div>
          ${forgeMain}
        </div>`;
    }

    this.el.modalBox.innerHTML = `
      ${this.modalHeader('🎒', 'Nhân Vật & Trang Bị', 'char')}
      <div class="md-body char-layout">
        <div class="char-left">
          <div class="hero-stage-card">
            <div class="eq-col">
              ${equipSlotHtml('weapon')}
              ${equipSlotHtml('helmet')}
              ${equipSlotHtml('armor')}
            </div>
            <div class="hero-center-box">
              <canvas id="char-hero-cv" width="150" height="165"></canvas>
              <div class="hc-name">${this.esc(p.name)}</div>
              <div class="hc-cls" style="color:${C.accent}">Cấp ${p.lv} · ${C.name}</div>
              <div class="hc-power">⚜ Lực chiến: <b>${U.fmt(st.power)}</b></div>
            </div>
            <div class="eq-col">
              ${equipSlotHtml('amulet')}
              ${equipSlotHtml('ring')}
              ${equipSlotHtml('boots')}
            </div>
          </div>

          <div class="alloc-card">
            <div class="card-head">
              <span>✦ Tiềm Năng <b class="pts-pill">${p.statPts} điểm</b></span>
              ${totalAllocated > 0 ? `<button class="btn-link" onclick="UI.resetStats()">↺ Tẩy điểm (${U.fmt(resetCost)}💰)</button>` : ''}
            </div>
            ${statRows}
          </div>

          <div class="stats-grid-card">
            ${statList.map(([k, v]) => `<div class="st-line"><span>${k}</span><b>${v}</b></div>`).join('')}
          </div>
        </div>
        <div class="char-right">${rightHtml}</div>
      </div>
    `;
  },

  hoverEquip(slot) {
    const it = G.player.equip[slot];
    if (it) this.showItemTooltip(it, null);
  },
  hoverInv(idx) {
    const it = G.player.inv[idx];
    if (it) this.showItemTooltip(it, G.player.equip[it.slot]);
  },
  clickEquipSlot(slot) {
    const it = G.player.equip[slot];
    if (!it) return;
    AudioSys.play('click');
    this.selItem = { src: 'equip', slot, item: it };
    this.renderCharModal();
  },
  clickInvItem(idx) {
    const it = G.player.inv[idx];
    if (!it) return;
    AudioSys.play('click');
    this.selItem = { src: 'inv', idx, item: it };
    this.renderCharModal();
  },
  equipSelected() {
    if (!this.selItem || this.selItem.src !== 'inv') return;
    const idx = G.player.inv.findIndex(x => x.id === this.selItem.item.id);
    if (idx >= 0) this.equipFromInv(idx);
  },
  equipFromInv(idx) {
    this.hideTooltip();
    const it = InventorySys.equipFromInv(idx, (p) => CombatSys.computeStats(p));
    if (it) {
      this.selItem = { src: 'equip', slot: it.slot, item: it };
      this.renderCharModal();
    }
  },
  unequip(slot) {
    this.hideTooltip();
    if (InventorySys.unequip(slot, (p) => CombatSys.computeStats(p))) {
      this.selItem = null;
      this.renderCharModal();
    }
  },
  sellSelected() {
    if (!this.selItem || this.selItem.src !== 'inv') return;
    InventorySys.sellFromInv(this.selItem.item.id);
    this.selItem = null;
    this.hideTooltip();
    this.renderCharModal();
  },
  sortInv() {
    InventorySys.sortInv();
    this.selItem = null;
    this.renderCharModal();
  },
  sellAllBelow(maxRarity) {
    const { count, total } = InventorySys.sellAllBelow(maxRarity);
    if (!count) { this.toast('Không có vật phẩm phù hợp để bán!'); return; }
    this.selItem = null;
    this.toast(`Đã bán ${count} món, thu về +${U.fmt(total)} vàng!`);
    this.renderCharModal();
  },
  setAutoSell(v) {
    AudioSys.play('click');
    G.player.autoSell = v;
    this.renderCharModal();
  },
  switchCharTab(tab) {
    AudioSys.play('click');
    this.charTab = tab;
    this.renderCharModal();
  },
  openForgeWithSelected() {
    if (!this.selItem || !this.selItem.item) return;
    AudioSys.play('click');
    this.forgeItem = this.selItem.item;
    this.charTab = 'forge';
    this.renderCharModal();
  },
  selectForgeItem(id) {
    AudioSys.play('click');
    const p = G.player;
    const all = [...Object.values(p.equip).filter(Boolean), ...p.inv];
    this.forgeItem = all.find(x => x.id === id) || null;
    this.renderCharModal();
  },
  doEnhance() {
    const res = InventorySys.enhance(this.forgeItem, (p) => CombatSys.computeStats(p));
    if (!res.ok) return;
    this.renderCharModal();
    const anvil = document.getElementById('forge-anvil');
    if (anvil) anvil.classList.add(res.success ? 'enh-ok' : 'enh-fail');
  },
  addStat(k, n) {
    if (CombatSys.addStat(k, n)) this.renderCharModal();
  },
  resetStats() {
    if (CombatSys.resetStats()) this.renderCharModal();
  },

  // ---------- 2. KỸ NĂNG ----------
  renderSkillsModal() {
    const p = G.player, C = DB.CLASSES[p.cls];
    const cards = C.skills.map((id, i) => {
      const sk = DB.SKILLS[id], lv = p.skillLv[id] || 0;
      const effLv = Math.max(1, lv);
      const multNext = Math.round(DB.skillMult(id, Math.min(DB.SKILL_MAX, lv + 1)) * 100);
      const effCd = DB.skillCooldown(id, effLv, p.st.cdr).toFixed(1);
      const lockedByLv = p.lv < sk.unlock;
      const maxed = lv >= DB.SKILL_MAX;
      const canUp = !lockedByLv && !maxed && p.skillPts > 0;

      return `
        <div class="sk-card ${sk.ult ? 'is-ult' : ''} ${lv === 0 ? 'unlearned' : ''}">
          <div class="sk-card-top">
            <div class="sk-big-ico" style="background:linear-gradient(145deg, ${sk.c1}, ${sk.c2})">
              <span>${sk.icon}</span>
              <b>Phím ${i + 1}</b>
            </div>
            <div class="sk-head-info">
              <div class="sk-title" style="color:${sk.c1}">${sk.name}</div>
              <div class="sk-tags">
                <span>💧 ${sk.mp} Mana</span>
                <span>⏱ ${effCd}s hồi</span>
                <span class="sk-lv-pill">${lv > 0 ? `Cấp ${lv} / ${DB.SKILL_MAX}` : `Mở ở cấp ${sk.unlock}`}</span>
              </div>
            </div>
          </div>
          <div class="sk-desc-box">${DB.skillDesc(id, effLv)}</div>
          ${lv > 0 && !maxed && sk.mult > 0 ? `<div class="sk-next">▲ Cấp kế tiếp: Sát thương tăng lên <b>${multNext}%</b> & giảm ${(DB.skillsCfg.cdrPerLevel * 100).toFixed(1)}% hồi chiêu</div>` : ''}
          <div class="sk-card-foot">
            ${maxed
              ? `<button class="btn-dark-sm" disabled>✦ Đã Đạt Cấp Tối Đa</button>`
              : lockedByLv
                ? `<button class="btn-dark-sm" disabled>🔒 Yêu cầu nhân vật Cấp ${sk.unlock}</button>`
                : `<button class="btn-gold-sm" ${canUp ? '' : 'disabled'} onclick="UI.upgradeSkill('${id}')">${lv === 0 ? '🔓 Học Kỹ Năng (1 điểm)' : '⬆ Nâng Cấp (+1)'}</button>`}
          </div>
        </div>`;
    }).join('');

    this.el.modalBox.innerHTML = `
      ${this.modalHeader('⚡', 'Bí Kíp Kỹ Năng — ' + C.name, 'skills')}
      <div class="md-body">
        <div class="sk-top-bar">
          <div>Mỗi cấp nhân vật nhận <b>${DB.classesCfg.levelCurve.skillPointsPerLv} điểm kỹ năng</b>. Trí Tuệ và trang bị tăng thêm <b>+${Math.round(p.st.skillDmg)}% ST kỹ năng</b>.</div>
          <div class="pts-pill big">Điểm kỹ năng khả dụng: ${p.skillPts}</div>
        </div>
        <div class="sk-cards-grid">${cards}</div>
      </div>
    `;
  },

  upgradeSkill(id) {
    if (SkillSys.upgrade(id)) this.renderSkillsModal();
  },

  // ---------- 3. CỬA HÀNG & BẢO RƯƠNG ----------
  renderShopModal() {
    const p = G.player;
    ShopSys.ensure();
    const hpP = ShopSys.potionPrice('hp'), mpP = ShopSys.potionPrice('mp');
    const chP = ShopSys.chestPrice(), rfP = ShopSys.refreshPrice();
    const ptCfg = DB.itemsCfg.economy.potions;
    const rem = Math.max(0, Math.ceil((p.shop.next - Date.now()) / 1000));
    const timerStr = `${String(Math.floor(rem / 60)).padStart(2, '0')}:${String(rem % 60).padStart(2, '0')}`;

    const gearHtml = p.shop.items.map((it, idx) => {
      if (!it) return `<div class="shop-gear sold"><span>Đã Mua</span></div>`;
      const R = DB.RARITY[it.rarity];
      const price = InventorySys.buyPrice(it);
      const eq = p.equip[it.slot];
      const diff = eq ? InventorySys.power(it) - InventorySys.power(eq) : InventorySys.power(it);
      return `
        <div class="shop-gear" style="border-color:${U.rgba(R.color, 0.55)}"
             onmouseenter="UI.hoverShop(${idx})"
             onmouseleave="UI.hideTooltip()">
          <div class="sg-top">
            <img src="${Sprites.itemIcon(it)}" style="border-color:${R.color}">
            <div class="sg-info">
              <div class="sg-name" style="color:${R.color}">${it.name}</div>
              <div class="sg-sub">${R.name} · Lv.${it.ilvl} · ⚜ ${InventorySys.power(it)} <span class="${diff >= 0 ? 'up' : 'down'}">(${diff >= 0 ? '▲+' : '▼'}${diff})</span></div>
            </div>
          </div>
          <button class="btn-gold-sm" ${p.gold < price ? 'disabled' : ''} onclick="UI.buyShopItem(${idx})">💰 ${U.fmt(price)}</button>
        </div>`;
    }).join('');

    this.el.modalBox.innerHTML = `
      ${this.modalHeader('🏪', 'Thương Hội & Bảo Rương', 'shop')}
      <div class="md-body shop-layout">
        <div class="shop-supplies">
          <div class="supply-card">
            <img src="${Sprites.potionIcon('hp')}">
            <div class="sup-info">
              <b>Bình Máu Lớn</b>
              <small>Hồi tức thì ${Math.round(ptCfg.hpHealPct * 100)}% Máu tối đa · Đang có: <b>${p.potions.hp}</b></small>
            </div>
            <div class="sup-btns">
              <button class="btn-gold-sm" ${p.gold < hpP ? 'disabled' : ''} onclick="UI.buyPotion('hp', 1)">+1 (${U.fmt(hpP)}💰)</button>
              <button class="btn-gold-sm" ${p.gold < hpP * 10 ? 'disabled' : ''} onclick="UI.buyPotion('hp', 10)">+10 (${U.fmt(hpP * 10)}💰)</button>
            </div>
          </div>

          <div class="supply-card">
            <img src="${Sprites.potionIcon('mp')}">
            <div class="sup-info">
              <b>Bình Mana Tinh Khiết</b>
              <small>Hồi tức thì ${Math.round(ptCfg.mpHealPct * 100)}% Mana tối đa · Đang có: <b>${p.potions.mp}</b></small>
            </div>
            <div class="sup-btns">
              <button class="btn-gold-sm" ${p.gold < mpP ? 'disabled' : ''} onclick="UI.buyPotion('mp', 1)">+1 (${U.fmt(mpP)}💰)</button>
              <button class="btn-gold-sm" ${p.gold < mpP * 10 ? 'disabled' : ''} onclick="UI.buyPotion('mp', 10)">+10 (${U.fmt(mpP * 10)}💰)</button>
            </div>
          </div>

          <div class="supply-card chest-card">
            <div class="chest-emblem">🎁</div>
            <div class="sup-info">
              <b style="color:#ffd76a">Bảo Rương Thợ Săn (Cấp ${p.lv + 1})</b>
              <small>Mở trang bị ngẫu nhiên từ <span style="color:#5ee26a">Tốt</span> đến <span style="color:#ff3d6e">Thần Thoại</span>! Tỉ lệ hiếm cao!</small>
            </div>
            <div class="sup-btns">
              <button class="btn-gold-sm" ${p.gold < chP ? 'disabled' : ''} onclick="UI.buyChest(1)">Mở x1 (${U.fmt(chP)}💰)</button>
              <button class="btn-gold" ${p.gold < chP * 5 ? 'disabled' : ''} onclick="UI.buyChest(5)">✦ Mở x5 (${U.fmt(chP * 5)}💰)</button>
            </div>
          </div>
          <div id="chest-results"></div>
        </div>

        <div class="shop-gears-col">
          <div class="shop-gears-head">
            <span>⚔ Trang Bị Tuyển Chọn (Làm mới sau <b id="shop-timer">${timerStr}</b>)</span>
            <button class="btn-blue-sm" ${p.gold < rfP ? 'disabled' : ''} onclick="UI.refreshShop()">↻ Làm Mới (${U.fmt(rfP)}💰)</button>
          </div>
          <div class="shop-gears-grid">${gearHtml}</div>
        </div>
      </div>
    `;
  },

  hoverShop(idx) {
    const it = G.player.shop && G.player.shop.items[idx];
    if (it) this.showItemTooltip(it, G.player.equip[it.slot]);
  },
  buyPotion(type, n) {
    if (ShopSys.buyPotion(type, n)) this.renderShopModal();
  },
  buyShopItem(idx) {
    this.hideTooltip();
    if (ShopSys.buyItem(idx)) this.renderShopModal();
  },
  refreshShop() {
    if (ShopSys.refresh()) this.renderShopModal();
  },
  buyChest(n) {
    const drops = ShopSys.openChest(n);
    if (!drops) return;
    this.lastChestDrops = drops;
    this.renderShopModal();
    const box = document.getElementById('chest-results');
    if (box) {
      box.innerHTML = `
        <div class="chest-drop-box">
          <div class="cdb-title">✨ Vật phẩm nhận được:</div>
          <div class="cdb-row">
            ${drops.map((it, idx) => {
              const R = DB.RARITY[it.rarity];
              return `<div class="cdb-item" style="border-color:${R.color}; box-shadow:0 0 14px ${U.rgba(R.color, 0.35)}"
                           onmouseenter="UI.hoverChestDrop(${idx})"
                           onmouseleave="UI.hideTooltip()">
                        <img src="${Sprites.itemIcon(it)}">
                        <span style="color:${R.color}">${it.name}</span>
                      </div>`;
            }).join('')}
          </div>
        </div>`;
    }
  },
  hoverChestDrop(idx) {
    const it = this.lastChestDrops && this.lastChestDrops[idx];
    if (it && G.player) this.showItemTooltip(it, G.player.equip[it.slot]);
  },

  // ---------- 4. BẢN ĐỒ THẾ GIỚI ----------
  renderMapModal() {
    const p = G.player, step = DB.monstersCfg.world.floorLvStep || 4;
    const cards = DB.ZONES.map((z, i) => {
      const unlocked = z.safe || z.dungeon || i <= p.maxZone;
      const cur = i === p.zone;
      if (z.safe) {
        return `
          <div class="zone-card ${cur ? 'current' : ''}">
            <div class="zc-banner" style="background:linear-gradient(135deg, #2d7a5b, #14382c)">
              <span class="zc-lv" style="color:#7dffcc">🏮 Khu An Toàn</span>
              ${cur ? `<span class="zc-here">📍 Đang ở đây</span>` : ''}
            </div>
            <div class="zc-body">
              <div class="zc-name">${z.name}</div>
              <div class="zc-mons">🏪 Thương Hội · 🔨 Lò Rèn Thần Khí · 🌀 Trận Pháp Bát Quái</div>
              <div class="zc-boss" style="color:#7dffcc">💚 Hồi phục Máu & Mana cực nhanh, không có quái vật</div>
              <button class="${cur ? 'btn-blue-sm' : 'btn-gold-sm'} zc-btn" onclick="UI.travelZone(${i})">
                ${cur ? '↻ Về Quảng Trường Làng' : '🏮 Hồi Thành Về Làng'}
              </button>
            </div>
          </div>`;
      }
      const maxF = p.maxFloors[i] || 0;
      const selF = p.floors[i] || 0;
      const bossName = DB.MONSTERS[z.boss].name;
      const mons = z.monsters.map(m => DB.MONSTERS[m].name).join(' · ');
      const prevZ = DB.ZONES[i - 1];
      const prevBoss = prevZ && prevZ.boss ? DB.MONSTERS[prevZ.boss].name : '';

      return `
        <div class="zone-card ${cur ? 'current' : ''} ${unlocked ? '' : 'locked'}">
          <div class="zc-banner" style="background:linear-gradient(135deg, ${z.ground[0]}, ${z.ground[3]})">
            <span class="zc-lv">Cấp ${z.lv + selF * step}+</span>
            ${cur ? `<span class="zc-here">📍 Đang ở đây</span>` : ''}
          </div>
          <div class="zc-body">
            <div class="zc-name">${z.name}</div>
            <div class="zc-mons">🐾 ${mons}</div>
            <div class="zc-boss">☠ Trùm: <b>${bossName}</b></div>
            ${unlocked ? `
              <div class="zc-floor">
                <span>Độ khó:</span>
                <div class="floor-stepper">
                  <button ${selF <= 0 ? 'disabled' : ''} onclick="UI.changeFloor(${i}, -1)">◀</button>
                  <b>Tầng ${selF + 1} / ${maxF + 1}</b>
                  <button ${selF >= maxF ? 'disabled' : ''} onclick="UI.changeFloor(${i}, 1)">▶</button>
                </div>
              </div>
              <button class="${cur ? 'btn-blue-sm' : 'btn-gold-sm'} zc-btn" onclick="UI.travelZone(${i})">
                ${cur ? '↻ Tải Lại Khu Vực' : '⚡ Dịch Chuyển'}
              </button>
            ` : `<div class="zc-lock-msg">🔒 Hạ gục <b>${prevBoss}</b> ở ${prevZ.name} để mở khoá</div>`}
          </div>
        </div>`;
    }).join('');

    this.el.modalBox.innerHTML = `
      ${this.modalHeader('🗺️', 'Bản Đồ Lục Địa', 'map')}
      <div class="md-body">
        <div class="map-tip">💡 Hạ Trùm khu vực để mở vùng đất mới và mở khoá <b>Tầng độ khó cao hơn</b> (+${step} cấp quái, +${Math.round(DB.monstersCfg.world.floorXpBonus * 100)}% EXP và trang bị cấp cao hơn mỗi tầng!).</div>
        <div class="zones-grid">${cards}</div>
      </div>
    `;
  },

  changeFloor(zi, delta) {
    const p = G.player, maxF = p.maxFloors[zi] || 0;
    p.floors[zi] = U.clamp((p.floors[zi] || 0) + delta, 0, maxF);
    AudioSys.play('click');
    this.renderMapModal();
  },

  travelZone(zi) {
    if (zi > G.player.maxZone) return;
    AudioSys.play('ult');
    this.close();
    Game.enterZone(zi, false);
    SaveSys.save();
  },

  // ---------- 5. MENU HỆ THỐNG ----------
  renderMenuModal() {
    const p = G.player;
    const mins = Math.floor((p.playTime || 0) / 60);
    const secs = Math.floor((p.playTime || 0) % 60);
    this.el.modalBox.innerHTML = `
      ${this.modalHeader('⚙️', 'Hệ Thống & Hướng Dẫn', 'menu')}
      <div class="md-body menu-layout">
        <div class="menu-stats-card">
          <h4>📜 Hồ Sơ Thợ Săn</h4>
          <div class="st-line"><span>Anh hùng</span><b>${this.esc(p.name)} (Cấp ${p.lv})</b></div>
          <div class="st-line"><span>Lực chiến</span><b>⚜ ${U.fmt(p.st.power)}</b></div>
          <div class="st-line"><span>Quái vật đã hạ</span><b>${U.fmt(p.kills)}</b></div>
          <div class="st-line"><span>Trùm đã tiêu diệt</span><b>${U.fmt(p.bossKills)}</b></div>
          <div class="st-line"><span>Thời gian phiêu lưu</span><b>${mins}p ${secs}s</b></div>
        </div>

        <div class="menu-keys-card">
          <h4>⌨ Phím Tắt Điều Khiển</h4>
          <div class="key-grid">
            <div><kbd>W A S D</kbd> / <kbd>Chuột trái</kbd> Di chuyển</div>
            <div><kbd>1</kbd> <kbd>2</kbd> <kbd>3</kbd> <kbd>4</kbd> Thi triển kỹ năng</div>
            <div><kbd>Q</kbd> / <kbd>E</kbd> Dùng Bình Máu / Mana</div>
            <div><kbd>T</kbd> Bật / Tắt Tự động cày cuốc</div>
            <div><kbd>C</kbd> hoặc <kbd>I</kbd> Nhân vật, Túi đồ & Lò rèn</div>
            <div><kbd>K</kbd> Kỹ năng · <kbd>B</kbd> Cửa hàng · <kbd>M</kbd> Bản đồ</div>
          </div>
        </div>

        <div class="menu-btns-row">
          <button class="btn-dark-sm" onclick="UI.exportSaveFile()">⬇ Xuất File Save (.json)</button>
          <button class="btn-blue-sm" onclick="UI.toggleSound()">${AudioSys.on ? '🔊 Âm Thanh: BẬT' : '🔇 Âm Thanh: TẮT'}</button>
          <button class="btn-gold-sm" onclick="SaveSys.save(); UI.toast('💾 Đã lưu tiến trình thành công!')">💾 Lưu Game Ngay</button>
          <button class="btn-danger-sm" onclick="Game.quitToTitle()">🏠 Về Màn Hình Chính</button>
        </div>
      </div>
    `;
  },

  exportSaveFile() {
    const json = SaveSys.exportJSON();
    if (!json) return;
    const blob = new Blob([json], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `htsq_${G.player.name}_lv${G.player.lv}.json`;
    a.click();
    URL.revokeObjectURL(url);
    this.toast('⬇ Đã xuất file sao lưu nhân vật!');
  },

  esc(s) {
    return String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  },
};
