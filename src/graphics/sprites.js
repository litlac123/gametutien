// ===== Đồ hoạ thủ tục: nhân vật, 24 loài quái, cảnh vật, mặt đất & icon vật phẩm =====
import { U, rr, ell, lg, rg } from '../core/utils.js';
import { DB } from '../core/state.js';

export const Sprites = {
  _sheetImgs: {},
  _getSheet(url) {
    if (!url) return null;
    let img = this._sheetImgs[url];
    if (!img) {
      img = new Image();
      img.src = url;
      this._sheetImgs[url] = img;
    }
    return img.complete && img.naturalWidth > 0 ? img : null;
  },

  villageImg(name) {
    return this._getSheet(name.includes('/') ? `assets/${name}.png` : `assets/village/${name}.png`);
  },

  // ---------------- NHÂN VẬT ----------------
  hero(ctx, o) {
    const C = DB.CLASSES[o.cls], t = o.t;
    const fl = Math.cos(o.facing) < 0 ? -1 : 1;
    const walk = o.moving ? o.walk : 0;
    const bob = o.moving ? Math.abs(Math.sin(walk)) * 2.5 : Math.sin(t * 2.5) * 0.8;
    // bóng
    ctx.fillStyle = 'rgba(0,0,0,0.33)'; ell(ctx, 0, 0, C.spriteSheet ? 18 : 15, C.spriteSheet ? 6.5 : 5.5); ctx.fill();
    if (o.aura) {
      ctx.save(); ctx.globalCompositeOperation = 'lighter';
      const a = 0.35 + Math.sin(t * 4) * 0.12;
      ctx.fillStyle = rg(ctx, 0, 0, 2, 30, [U.rgba(o.aura, a), U.rgba(o.aura, 0)]);
      ell(ctx, 0, 0, 30, 11); ctx.fill();
      ctx.strokeStyle = U.rgba(o.aura, 0.6); ctx.lineWidth = 1.5;
      ell(ctx, 0, 0, 20 + Math.sin(t * 3) * 2, 7); ctx.stroke();
      ctx.restore();
    }

    // Nếu hệ nhân vật có cấu hình Sprite Sheet PNG trong data/classes.json -> vẽ bằng hoạt ảnh Sprite Sheet
    if (C.spriteSheet) {
      const cfg = C.spriteSheet;
      const runImg = this._getSheet(cfg.run);
      const idleImg = this._getSheet(cfg.idle);
      const atkImg = this._getSheet(cfg.attack);
      const dh = cfg.drawHeight || 86;
      const dw = dh * (cfg.frameW / cfg.frameH);

      if (runImg || idleImg || atkImg) {
        ctx.save();
        ctx.scale(fl, 1);
        ctx.imageSmoothingEnabled = true;
        if (o.atk >= 0 && atkImg) {
          const k = Math.sin(o.atk * Math.PI);
          ctx.scale(1 + k * 0.045, 1 - k * 0.02);
          ctx.drawImage(atkImg, 0, 0, atkImg.naturalWidth, atkImg.naturalHeight, -dw / 2, -dh + 4, dw, dh);
        } else if (o.moving && runImg) {
          const frames = cfg.runFrames || 8;
          const fi = Math.floor(Math.abs(walk) * 1.15) % frames;
          const sw = runImg.naturalWidth / frames;
          const sh = runImg.naturalHeight;
          ctx.drawImage(runImg, fi * sw, 0, sw, sh, -dw / 2, -dh + 4, dw, dh);
        } else if (idleImg) {
          const breath = 1 + Math.sin(t * 2.6) * 0.014;
          ctx.scale(1, breath);
          ctx.drawImage(idleImg, 0, 0, idleImg.naturalWidth, idleImg.naturalHeight, -dw / 2, -dh + 4, dw, dh);
        } else if (runImg) {
          const sw = runImg.naturalWidth / (cfg.runFrames || 8);
          ctx.drawImage(runImg, 0, 0, sw, runImg.naturalHeight, -dw / 2, -dh + 4, dw, dh);
        }
        ctx.restore();
        return;
      }
    }
    ctx.save(); ctx.scale(fl, 1);
    const la = fl > 0 ? o.facing : Math.PI - o.facing;
    const ls = Math.sin(walk) * 5;
    const by = -bob;
    const robe = o.cls === 'mage';

    // áo choàng phía sau
    const wave = Math.sin(t * 5 + walk) * 3;
    if (o.cls === 'warrior' || o.cls === 'archer') {
      ctx.fillStyle = o.cls === 'warrior' ? lg(ctx, 0, -28, 0, -2, ['#c0392b', '#6e1410']) : lg(ctx, 0, -28, 0, -2, ['#2f8a4a', '#123f22']);
      ctx.beginPath(); ctx.moveTo(-6, -28 + by); ctx.quadraticCurveTo(-16 - wave, -14 + by, -15 - wave * 1.5, -3);
      ctx.lineTo(-2, -5); ctx.lineTo(2, -26 + by); ctx.closePath(); ctx.fill();
    }
    if (o.cls === 'archer') { // ống tên
      ctx.save(); ctx.translate(-7, -24 + by); ctx.rotate(-0.4);
      ctx.fillStyle = '#6b3f1f'; rr(ctx, -3, -4, 6, 16, 2); ctx.fill();
      ctx.fillStyle = '#f2f2f2'; for (let i = 0; i < 3; i++) { ctx.beginPath(); ctx.moveTo(-2 + i * 2, -4); ctx.lineTo(-3 + i * 2, -10); ctx.lineTo(-1 + i * 2, -10); ctx.fill(); }
      ctx.restore();
    }
    // chân
    ctx.lineCap = 'round'; ctx.lineWidth = 5.5;
    ctx.strokeStyle = robe ? '#2a2350' : (o.cls === 'warrior' ? '#4a4f5a' : '#5a4228');
    ctx.beginPath(); ctx.moveTo(-4, -12 + by); ctx.lineTo(-4 + ls, -2); ctx.moveTo(4, -12 + by); ctx.lineTo(4 - ls, -2); ctx.stroke();
    ctx.fillStyle = o.cls === 'warrior' ? '#2b2f38' : '#3b2614';
    ell(ctx, -3 + ls, -1.5, 4.5, 2.6); ctx.fill(); ell(ctx, 5 - ls, -1.5, 4.5, 2.6); ctx.fill();

    // cánh tay sau
    ctx.strokeStyle = U.shade(C.skin, -0.15); ctx.lineWidth = 4.5;
    ctx.beginPath(); ctx.moveTo(-6, -24 + by); ctx.lineTo(-9 - ls * 0.4, -15 + by); ctx.stroke();

    // thân
    if (robe) {
      ctx.fillStyle = lg(ctx, 0, -30, 0, -2, ['#5d6cff', '#2b2a8a', '#1a1550']);
      ctx.beginPath(); ctx.moveTo(-8, -29 + by); ctx.lineTo(8, -29 + by); ctx.lineTo(12, -3); ctx.quadraticCurveTo(0, 0, -12, -3); ctx.closePath(); ctx.fill();
      ctx.strokeStyle = '#ffd36a'; ctx.lineWidth = 1.5;
      ctx.beginPath(); ctx.moveTo(-11.5, -4); ctx.quadraticCurveTo(0, -1, 11.5, -4); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(0, -28 + by); ctx.lineTo(0, -3); ctx.stroke();
    } else {
      const body = o.cls === 'warrior' ? ['#dfe5ee', '#8c96a6', '#525a68'] : ['#5fbf6a', '#2f7a3a', '#1d4a24'];
      ctx.fillStyle = lg(ctx, 0, -30 + by, 0, -11 + by, body);
      rr(ctx, -9, -30 + by, 18, 19, 6); ctx.fill();
      if (o.cls === 'warrior') {
        ctx.fillStyle = lg(ctx, 0, -28, 0, -10, ['#e74c3c', '#8e1c12']);
        rr(ctx, -3.5, -28 + by, 7, 17, 2); ctx.fill();
        ctx.fillStyle = '#f6c445'; ell(ctx, 0, -24 + by, 2.4, 2.4); ctx.fill();
        // giáp vai
        ctx.fillStyle = lg(ctx, 0, -32, 0, -24, ['#f2f5f9', '#7d8796']);
        ell(ctx, 7, -27 + by, 6, 4.5); ctx.fill(); ell(ctx, -7, -27 + by, 6, 4.5); ctx.fill();
        ctx.strokeStyle = '#f6c445'; ctx.lineWidth = 1; ell(ctx, 7, -27 + by, 6, 4.5); ctx.stroke();
      }
    }
    // thắt lưng
    ctx.fillStyle = '#4a2f18'; ctx.fillRect(-9, -14 + by, 18, 3);
    ctx.fillStyle = '#f6c445'; ctx.fillRect(-1.5, -14.5 + by, 3, 4);

    // đầu
    const hx = 1, hy = -39 + by;
    ctx.fillStyle = rg(ctx, hx + 2, hy - 3, 1, 13, [U.shade(C.skin, 0.25), C.skin, U.shade(C.skin, -0.2)]);
    ell(ctx, hx, hy, 11, 11); ctx.fill();
    // tóc / mũ
    if (o.cls === 'warrior') {
      ctx.fillStyle = C.hair;
      ctx.beginPath(); ctx.moveTo(-10, hy + 1); ctx.lineTo(-11, hy - 8); ctx.lineTo(-6, hy - 9); ctx.lineTo(-5, hy - 15); ctx.lineTo(0, hy - 11);
      ctx.lineTo(4, hy - 16); ctx.lineTo(6, hy - 10); ctx.lineTo(12, hy - 11); ctx.lineTo(10, hy - 4); ctx.lineTo(4, hy - 7); ctx.lineTo(-6, hy - 5); ctx.lineTo(-7, hy + 3); ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#d63a2a'; ctx.fillRect(-10, hy - 6, 21, 3);
      ctx.strokeStyle = '#d63a2a'; ctx.lineWidth = 2.5; ctx.beginPath(); ctx.moveTo(-10, hy - 5); ctx.quadraticCurveTo(-16, hy - 3 + wave, -20, hy + 2 + wave); ctx.stroke();
    } else if (o.cls === 'mage') {
      ctx.fillStyle = C.hair;
      ctx.beginPath(); ctx.moveTo(-10, hy - 4); ctx.quadraticCurveTo(-14, hy + 10, -8, hy + 16); ctx.lineTo(-3, hy + 4); ctx.lineTo(-2, hy - 6); ctx.closePath(); ctx.fill();
      // nón phù thuỷ
      ctx.fillStyle = lg(ctx, 0, hy - 30, 0, hy - 4, ['#8a6cff', '#3a2a9a']);
      ell(ctx, hx, hy - 6, 16, 4.5); ctx.fill();
      ctx.beginPath(); ctx.moveTo(-9, hy - 7); ctx.quadraticCurveTo(-2, hy - 22, -10 - wave, hy - 30); ctx.quadraticCurveTo(4, hy - 20, 11, hy - 7); ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#ffd36a'; ctx.fillRect(-9, hy - 9, 20, 2.5);
      ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.fillStyle = '#fff6b0';
      ell(ctx, 2, hy - 16, 1.6, 1.6); ctx.fill(); ell(ctx, -4, hy - 21, 1.1, 1.1); ctx.fill(); ctx.restore();
    } else {
      ctx.fillStyle = C.hair;
      ctx.beginPath(); ctx.moveTo(-10, hy - 2); ctx.quadraticCurveTo(-12, hy + 12, -4, hy + 14); ctx.lineTo(-2, hy - 4); ctx.closePath(); ctx.fill();
      ctx.fillStyle = lg(ctx, 0, hy - 14, 0, hy + 6, ['#3aa85a', '#1d5a2e']);
      ctx.beginPath(); ctx.moveTo(-12, hy + 6); ctx.quadraticCurveTo(-14, hy - 14, 2, hy - 13); ctx.quadraticCurveTo(12, hy - 12, 11, hy - 5);
      ctx.quadraticCurveTo(4, hy - 9, -2, hy - 6); ctx.quadraticCurveTo(-6, hy, -6, hy + 8); ctx.closePath(); ctx.fill();
      ctx.fillStyle = C.skin; ctx.beginPath(); ctx.moveTo(-3, hy - 1); ctx.lineTo(-9, hy - 9); ctx.lineTo(-2, hy - 4); ctx.fill();
    }
    // mắt
    ctx.fillStyle = '#1b1b2a';
    ell(ctx, hx + 3, hy + 1, 1.7, 2.4); ctx.fill(); ell(ctx, hx + 8, hy + 1, 1.5, 2.3); ctx.fill();
    ctx.fillStyle = o.cls === 'mage' ? '#9ad8ff' : '#fff';
    ell(ctx, hx + 3.5, hy, 0.7, 0.7); ctx.fill(); ell(ctx, hx + 8.4, hy, 0.6, 0.6); ctx.fill();
    ctx.fillStyle = 'rgba(255,120,120,0.35)'; ell(ctx, hx + 7, hy + 5, 2.4, 1.3); ctx.fill();

    // vũ khí + tay trước
    const sx = 4, sy = -25 + by;
    let wa = la;
    if (o.atk >= 0 && o.cls === 'warrior') wa = la - 1.6 + o.atk * 3.0;
    const hx2 = sx + Math.cos(wa) * 9, hy2 = sy + Math.sin(wa) * 9;
    ctx.strokeStyle = C.skin; ctx.lineWidth = 4.5;
    ctx.beginPath(); ctx.moveTo(sx, sy); ctx.lineTo(hx2, hy2); ctx.stroke();
    ctx.save(); ctx.translate(hx2, hy2); ctx.rotate(wa);
    Sprites.weapon(ctx, C.weapon, o.wTier || 0, o.wRarity || 0, t, o.atk);
    ctx.restore();
    ctx.fillStyle = C.skin; ell(ctx, hx2, hy2, 2.8, 2.8); ctx.fill();
    ctx.restore();
  },

  weapon(ctx, type, tier, rarity, t, atk) {
    const col = DB.TIER_COLORS[tier] || '#ccc';
    const rc = DB.RARITY[rarity].color;
    if (rarity >= 3) { ctx.shadowColor = rc; ctx.shadowBlur = 10 + Math.sin(t * 5) * 4; }
    if (type === 'sword') {
      ctx.fillStyle = lg(ctx, 0, -3, 0, 3, [U.shade(col, 0.6), col, U.shade(col, -0.4)]);
      ctx.beginPath(); ctx.moveTo(5, -2.6); ctx.lineTo(30, -2.2); ctx.lineTo(36, 0); ctx.lineTo(30, 2.2); ctx.lineTo(5, 2.6); ctx.closePath(); ctx.fill();
      ctx.strokeStyle = 'rgba(255,255,255,0.6)'; ctx.lineWidth = 0.8; ctx.beginPath(); ctx.moveTo(6, -0.5); ctx.lineTo(31, -0.3); ctx.stroke();
      ctx.shadowBlur = 0;
      ctx.fillStyle = '#e8b63a'; rr(ctx, 3, -6, 3, 12, 1.2); ctx.fill();
      ctx.fillStyle = '#5a3218'; ctx.fillRect(-5, -1.5, 8, 3);
      ctx.fillStyle = rc; ell(ctx, -6, 0, 2.2, 2.2); ctx.fill();
    } else if (type === 'staff') {
      ctx.strokeStyle = lg(ctx, -10, 0, 30, 0, ['#3a220f', '#7a4a22', '#3a220f']); ctx.lineWidth = 3;
      ctx.beginPath(); ctx.moveTo(-12, 0); ctx.lineTo(26, 0); ctx.stroke();
      ctx.strokeStyle = '#e8b63a'; ctx.lineWidth = 2; ctx.beginPath(); ctx.arc(30, 0, 6, 0.6, Math.PI * 2 - 0.6); ctx.stroke();
      const oc = rarity >= 2 ? rc : '#7fd6ff';
      ctx.shadowColor = oc; ctx.shadowBlur = 14;
      ctx.fillStyle = rg(ctx, 29, -1.5, 0.5, 5, ['#ffffff', oc, U.shade(oc, -0.5)]);
      ell(ctx, 30, 0, 4.4 + Math.sin(t * 6) * 0.5, 4.4 + Math.sin(t * 6) * 0.5); ctx.fill();
      ctx.shadowBlur = 0;
    } else if (type === 'bow') {
      const pull = atk >= 0 ? Math.sin(atk * Math.PI) * 6 : 0;
      ctx.strokeStyle = lg(ctx, 0, -18, 0, 18, [U.shade(col, 0.3), U.shade(col, -0.3), U.shade(col, 0.3)]); ctx.lineWidth = 3;
      ctx.beginPath(); ctx.arc(-4, 0, 17, -1.15, 1.15); ctx.stroke();
      ctx.shadowBlur = 0;
      const ex = -4 + Math.cos(1.15) * 17, ey = Math.sin(1.15) * 17;
      ctx.strokeStyle = 'rgba(240,240,240,0.85)'; ctx.lineWidth = 0.9;
      ctx.beginPath(); ctx.moveTo(ex, -ey); ctx.lineTo(ex - 4 - pull, 0); ctx.lineTo(ex, ey); ctx.stroke();
      if (atk >= 0 && atk < 0.6) { ctx.strokeStyle = '#e8d8b0'; ctx.lineWidth = 1.5; ctx.beginPath(); ctx.moveTo(ex - 4 - pull, 0); ctx.lineTo(16, 0); ctx.stroke(); }
    }
    ctx.shadowBlur = 0;
  },

  // ---------------- QUÁI VẬT ----------------
  monster(ctx, m, t) {
    const d = m.d, s = m.r, c0 = d.c[0], c1 = d.c[1];
    const fl = m.dir < 0 ? -1 : 1;
    const tt = t + m.seed;
    const moving = m.moving;
    // bóng
    const fly = ['ghost', 'eye'].includes(d.shape) || (d.wings && d.shape !== 'humanoid');
    ctx.fillStyle = 'rgba(0,0,0,0.3)'; ell(ctx, 0, 0, s * 0.95, s * 0.35); ctx.fill();
    if (m.elite || d.boss) {
      ctx.save(); ctx.globalCompositeOperation = 'lighter';
      const ac = d.boss ? '#ff3a3a' : '#ffcc33';
      ctx.strokeStyle = U.rgba(ac, 0.5 + Math.sin(tt * 4) * 0.2); ctx.lineWidth = 2;
      ell(ctx, 0, 0, s * 1.15, s * 0.42); ctx.stroke();
      ctx.fillStyle = rg(ctx, 0, 0, 1, s * 1.3, [U.rgba(ac, 0.28), U.rgba(ac, 0)]); ell(ctx, 0, 0, s * 1.3, s * 0.5); ctx.fill();
      ctx.restore();
    }
    ctx.save(); ctx.scale(fl, 1);
    if (d.sprite) {
      const im = Sprites.villageImg(d.sprite);
      if (im) {
        const dh = (d.drawH || s * 2.4) * (m.elite ? 1.25 : 1);
        const dw = dh * (im.naturalWidth / im.naturalHeight);
        const hop = moving ? Math.abs(Math.sin(tt * 9)) * s * 0.25 : 0;
        const breath = moving ? 1 : 1 + Math.sin(tt * 3) * 0.025;
        const lunge = m.atkAnim > 0 ? Math.sin((m.atkAnim / 0.35) * Math.PI) * 8 : 0;
        ctx.translate(lunge, -hop);
        if (moving) ctx.rotate(Math.sin(tt * 9) * 0.06);
        ctx.scale(1, breath);
        ctx.drawImage(im, -dw / 2, -dh + 4, dw, dh);
      } else {
        const fn = Sprites.mShapes[d.shape];
        if (fn) fn(ctx, m, s, c0, c1, tt, moving);
      }
    } else {
      const fn = Sprites.mShapes[d.shape];
      if (fn) fn(ctx, m, s, c0, c1, tt, moving);
    }
    ctx.restore();
    if (m.freeze > 0) {
      ctx.save(); ctx.globalAlpha = 0.55;
      ctx.fillStyle = lg(ctx, 0, -s * 2, 0, 0, ['rgba(220,250,255,0.9)', 'rgba(120,200,255,0.6)']);
      ctx.beginPath(); ctx.moveTo(-s, 0); ctx.lineTo(-s * 1.1, -s * 1.2); ctx.lineTo(-s * 0.4, -s * 2.1); ctx.lineTo(s * 0.5, -s * 1.9); ctx.lineTo(s * 1.1, -s * 1.1); ctx.lineTo(s, 0); ctx.closePath(); ctx.fill();
      ctx.strokeStyle = 'rgba(255,255,255,0.9)'; ctx.lineWidth = 1.2; ctx.stroke();
      ctx.restore();
    }
    if (m.stun > 0) {
      const hy = -s * (fly ? 2.6 : 2.2);
      for (let i = 0; i < 3; i++) {
        const a = tt * 5 + i * 2.09;
        ctx.fillStyle = '#ffe14a'; ctx.font = '11px sans-serif'; ctx.textAlign = 'center';
        ctx.fillText('★', Math.cos(a) * s * 0.6, hy + Math.sin(a) * 4);
      }
    }
  },

  eyes(ctx, x, y, r, col = '#fff', pupil = '#111', gap = 1) {
    ctx.fillStyle = col; ell(ctx, x, y, r, r * 1.2); ctx.fill(); ell(ctx, x + r * 2.4 * gap, y, r * 0.9, r * 1.1); ctx.fill();
    ctx.fillStyle = pupil; ell(ctx, x + r * 0.35, y + r * 0.1, r * 0.55, r * 0.7); ctx.fill(); ell(ctx, x + r * 2.4 * gap + r * 0.3, y + r * 0.1, r * 0.5, r * 0.65); ctx.fill();
  },
  glowEyes(ctx, x, y, r, col, gap = 2.6) {
    ctx.save(); ctx.shadowColor = col; ctx.shadowBlur = 8; ctx.fillStyle = col;
    ell(ctx, x, y, r, r * 0.7); ctx.fill(); ell(ctx, x + r * gap, y, r * 0.9, r * 0.65); ctx.fill(); ctx.restore();
  },
  crown(ctx, x, y, w) {
    ctx.save(); ctx.shadowColor = '#ffd84a'; ctx.shadowBlur = 10;
    ctx.fillStyle = lg(ctx, 0, y - w * 0.6, 0, y, ['#fff3a0', '#ffc21a', '#b07a00']);
    ctx.beginPath(); ctx.moveTo(x - w / 2, y); ctx.lineTo(x - w / 2, y - w * 0.4); ctx.lineTo(x - w / 4, y - w * 0.2); ctx.lineTo(x, y - w * 0.6);
    ctx.lineTo(x + w / 4, y - w * 0.2); ctx.lineTo(x + w / 2, y - w * 0.4); ctx.lineTo(x + w / 2, y); ctx.closePath(); ctx.fill();
    ctx.shadowBlur = 0; ctx.fillStyle = '#ff3a5a'; ell(ctx, x, y - w * 0.18, w * 0.08, w * 0.08); ctx.fill();
    ctx.restore();
  },

  mShapes: {
    slime(ctx, m, s, c0, c1, t, mv) {
      const sq = Math.sin(t * (mv ? 9 : 4));
      const w = s * (1.05 + sq * 0.08), h = s * (1.05 - sq * 0.1);
      ctx.fillStyle = rg(ctx, -s * 0.3, -h * 1.1, s * 0.1, s * 1.5, [U.shade(c0, 0.5), c0, c1]);
      ctx.beginPath(); ctx.moveTo(-w, -2);
      ctx.bezierCurveTo(-w, -h * 1.6, w, -h * 1.6, w, -2); ctx.quadraticCurveTo(0, 3, -w, -2); ctx.fill();
      ctx.fillStyle = 'rgba(255,255,255,0.55)'; ell(ctx, -w * 0.4, -h * 0.95, w * 0.22, h * 0.14, -0.5); ctx.fill();
      Sprites.eyes(ctx, w * 0.05, -h * 0.65, s * 0.13, '#fff', '#13301c');
      ctx.strokeStyle = '#13301c'; ctx.lineWidth = Math.max(1, s * 0.05);
      ctx.beginPath(); ctx.arc(w * 0.25, -h * 0.4, s * 0.12, 0.2, Math.PI - 0.2); ctx.stroke();
      if (m.d.crown) Sprites.crown(ctx, 0, -h * 1.15, s * 0.8);
    },
    mushroom(ctx, m, s, c0, c1, t, mv) {
      const b = mv ? Math.abs(Math.sin(t * 8)) * s * 0.12 : 0;
      ctx.fillStyle = '#4a3a2a'; ell(ctx, -s * 0.35, -2, s * 0.25, s * 0.15); ctx.fill(); ell(ctx, s * 0.35, -2, s * 0.25, s * 0.15); ctx.fill();
      ctx.fillStyle = lg(ctx, 0, -s * 1.1, 0, 0, [c1, U.shade(c1, -0.2)]);
      rr(ctx, -s * 0.45, -s * 1.1 - b, s * 0.9, s * 1.05, s * 0.3); ctx.fill();
      Sprites.eyes(ctx, -s * 0.05, -s * 0.6 - b, s * 0.11, '#fff', '#2a1a10');
      ctx.fillStyle = rg(ctx, -s * 0.3, -s * 1.6 - b, s * 0.1, s * 1.4, [U.shade(c0, 0.4), c0, U.shade(c0, -0.45)]);
      ctx.beginPath(); ctx.moveTo(-s * 1.1, -s * 0.95 - b); ctx.bezierCurveTo(-s * 1.1, -s * 2.1 - b, s * 1.1, -s * 2.1 - b, s * 1.1, -s * 0.95 - b);
      ctx.quadraticCurveTo(0, -s * 0.7 - b, -s * 1.1, -s * 0.95 - b); ctx.fill();
      ctx.fillStyle = 'rgba(255,250,235,0.92)';
      [[-0.5, -1.35, 0.18], [0.15, -1.6, 0.14], [0.6, -1.2, 0.16], [-0.1, -1.15, 0.1]].forEach(([x, y, r]) => { ell(ctx, x * s, y * s - b, r * s, r * s * 0.8); ctx.fill(); });
    },
    beast(ctx, m, s, c0, c1, t, mv) {
      const ph = t * (mv ? 12 : 2);
      const lw = Math.max(2, s * 0.2);
      ctx.lineCap = 'round'; ctx.strokeStyle = U.shade(c0, -0.35); ctx.lineWidth = lw;
      for (let i = 0; i < 4; i++) {
        const x = (i < 2 ? -0.55 : 0.5) * s + (i % 2) * s * 0.15; const sw = mv ? Math.sin(ph + i * 1.6) * s * 0.25 : 0;
        ctx.beginPath(); ctx.moveTo(x, -s * 0.55); ctx.lineTo(x + sw, -1); ctx.stroke();
      }
      // đuôi
      ctx.strokeStyle = c0; ctx.lineWidth = s * 0.22;
      ctx.beginPath(); ctx.moveTo(-s * 0.8, -s * 0.85); ctx.quadraticCurveTo(-s * 1.4, -s * 1.1 + Math.sin(t * 6) * 3, -s * 1.5, -s * 1.5); ctx.stroke();
      ctx.fillStyle = lg(ctx, 0, -s * 1.3, 0, -s * 0.3, [U.shade(c0, 0.25), c0, c1]);
      ell(ctx, 0, -s * 0.85, s * 0.95, s * 0.48); ctx.fill();
      // đầu
      const hx = s * 0.85, hy = -s * 1.15 + (mv ? Math.sin(ph) * 1.5 : 0);
      ctx.fillStyle = lg(ctx, 0, hy - s * 0.5, 0, hy + s * 0.4, [U.shade(c0, 0.3), c0]);
      ell(ctx, hx, hy, s * 0.45, s * 0.4); ctx.fill();
      ctx.beginPath(); ctx.moveTo(hx + s * 0.2, hy - s * 0.15); ctx.lineTo(hx + s * 0.85, hy + s * 0.05); ctx.lineTo(hx + s * 0.2, hy + s * 0.3); ctx.fill();
      ctx.fillStyle = '#1a1a1a'; ell(ctx, hx + s * 0.82, hy + s * 0.04, s * 0.08, s * 0.07); ctx.fill();
      ctx.fillStyle = U.shade(c0, -0.2);
      ctx.beginPath(); ctx.moveTo(hx - s * 0.3, hy - s * 0.2); ctx.lineTo(hx - s * 0.2, hy - s * 0.75); ctx.lineTo(hx + s * 0.05, hy - s * 0.3); ctx.fill();
      ctx.beginPath(); ctx.moveTo(hx, hy - s * 0.3); ctx.lineTo(hx + s * 0.15, hy - s * 0.8); ctx.lineTo(hx + s * 0.3, hy - s * 0.25); ctx.fill();
      Sprites.glowEyes(ctx, hx + s * 0.1, hy - s * 0.08, s * 0.08, m.d.fire ? '#ffcc33' : '#ff4a3a', 2.2);
      if (m.d.fire) {
        ctx.save(); ctx.globalCompositeOperation = 'lighter';
        for (let i = 0; i < 5; i++) {
          const fx = -s * 0.6 + i * s * 0.3, fh = s * (0.4 + Math.abs(Math.sin(t * 9 + i * 1.7)) * 0.5);
          ctx.fillStyle = rg(ctx, fx, -s * 1.25, 1, fh, ['rgba(255,230,120,0.9)', 'rgba(255,90,20,0.5)', 'rgba(255,40,0,0)']);
          ell(ctx, fx, -s * 1.25 - fh * 0.3, s * 0.2, fh * 0.7); ctx.fill();
        }
        ctx.restore();
      }
    },
    humanoid(ctx, m, s, c0, c1, t, mv) {
      const d = m.d, ph = t * (mv ? 10 : 2);
      const ls = mv ? Math.sin(ph) * s * 0.25 : 0;
      const bob = mv ? Math.abs(Math.sin(ph)) * s * 0.08 : Math.sin(t * 2) * s * 0.03;
      const k = s / 20;
      if (d.wings) {
        const fl = Math.sin(t * 8) * 0.3;
        ctx.fillStyle = lg(ctx, 0, -40 * k, 0, -10 * k, [U.shade(c0, -0.1), U.shade(c0, -0.55)]);
        for (const sd of [-1, 1]) {
          ctx.save(); ctx.translate(-2 * k, -28 * k); ctx.rotate(sd * (0.4 + fl) - 0.2); ctx.scale(sd < 0 ? -1 : 1, 1);
          ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(22 * k, -14 * k); ctx.lineTo(18 * k, -2 * k); ctx.lineTo(24 * k, 4 * k); ctx.lineTo(14 * k, 6 * k); ctx.lineTo(16 * k, 12 * k); ctx.closePath(); ctx.fill();
          ctx.restore();
        }
      }
      ctx.lineCap = 'round'; ctx.lineWidth = 5.5 * k; ctx.strokeStyle = U.shade(c1, -0.2);
      ctx.beginPath(); ctx.moveTo(-4 * k, -12 * k); ctx.lineTo(-4 * k + ls, -2); ctx.moveTo(4 * k, -12 * k); ctx.lineTo(4 * k - ls, -2); ctx.stroke();
      const by = -bob;
      // thân
      ctx.fillStyle = lg(ctx, 0, -30 * k, 0, -10 * k, [U.shade(d.helm ? c1 : c1, 0.25), c1, U.shade(c1, -0.35)]);
      if (d.helm) ctx.fillStyle = lg(ctx, 0, -30 * k, 0, -10 * k, [U.shade(c0, 0.5), c0, U.shade(c0, -0.4)]);
      rr(ctx, -9 * k, -30 * k + by, 18 * k, 19 * k, 6 * k); ctx.fill();
      if (d.wraps) {
        ctx.strokeStyle = 'rgba(120,100,60,0.6)'; ctx.lineWidth = 1.2 * k;
        for (let i = 0; i < 5; i++) { ctx.beginPath(); ctx.moveTo(-9 * k, (-28 + i * 4) * k + by); ctx.lineTo(9 * k, (-26 + i * 4) * k + by); ctx.stroke(); }
      }
      // đầu
      const skin = d.wraps ? c0 : (d.helm ? c0 : c0);
      const hy = -39 * k + by;
      ctx.fillStyle = rg(ctx, 2 * k, hy - 3 * k, 1, 13 * k, [U.shade(skin, 0.3), skin, U.shade(skin, -0.3)]);
      ell(ctx, 1 * k, hy, 11 * k, 10.5 * k); ctx.fill();
      if (d.ears) {
        ctx.beginPath(); ctx.moveTo(-6 * k, hy - 2 * k); ctx.lineTo(-17 * k, hy - 8 * k); ctx.lineTo(-8 * k, hy + 3 * k); ctx.fill();
        ctx.beginPath(); ctx.moveTo(8 * k, hy - 2 * k); ctx.lineTo(18 * k, hy - 8 * k); ctx.lineTo(10 * k, hy + 3 * k); ctx.fill();
      }
      if (d.horns) {
        ctx.fillStyle = lg(ctx, 0, hy - 18 * k, 0, hy - 6 * k, ['#fff3d0', '#6a5a4a']);
        ctx.beginPath(); ctx.moveTo(-6 * k, hy - 7 * k); ctx.quadraticCurveTo(-12 * k, hy - 14 * k, -8 * k, hy - 20 * k); ctx.lineTo(-2 * k, hy - 9 * k); ctx.fill();
        ctx.beginPath(); ctx.moveTo(5 * k, hy - 8 * k); ctx.quadraticCurveTo(12 * k, hy - 14 * k, 10 * k, hy - 21 * k); ctx.lineTo(9 * k, hy - 6 * k); ctx.fill();
      }
      if (d.wraps) {
        ctx.strokeStyle = 'rgba(120,100,60,0.55)'; ctx.lineWidth = 1.2 * k;
        for (let i = 0; i < 4; i++) { ctx.beginPath(); ctx.moveTo(-10 * k, hy + (-7 + i * 4) * k); ctx.lineTo(11 * k, hy + (-5 + i * 4) * k); ctx.stroke(); }
        Sprites.glowEyes(ctx, 3 * k, hy, 1.6 * k, '#ffe066', 3);
      } else if (d.helm) {
        ctx.fillStyle = lg(ctx, 0, hy - 12 * k, 0, hy + 8 * k, ['#eaf8ff', c0, U.shade(c0, -0.4)]);
        ctx.beginPath(); ctx.arc(1 * k, hy, 12 * k, Math.PI, 0); ctx.lineTo(13 * k, hy + 6 * k); ctx.lineTo(-11 * k, hy + 6 * k); ctx.closePath(); ctx.fill();
        ctx.fillStyle = '#0b1830'; ctx.fillRect(0, hy - 1 * k, 12 * k, 3 * k);
        Sprites.glowEyes(ctx, 4 * k, hy + 0.5 * k, 1.5 * k, '#7ff0ff', 3);
        ctx.fillStyle = '#cfefff'; ctx.beginPath(); ctx.moveTo(-2 * k, hy - 11 * k); ctx.lineTo(1 * k, hy - 22 * k); ctx.lineTo(4 * k, hy - 11 * k); ctx.fill();
      } else {
        const ec = d.horns ? '#ffdd33' : '#ff3b2a';
        if (d.boss) Sprites.glowEyes(ctx, 3 * k, hy, 1.7 * k, '#ffe14a', 3);
        else Sprites.glowEyes(ctx, 3 * k, hy, 1.7 * k, ec, 3);
        ctx.fillStyle = '#2a0a0a'; ctx.fillRect(4 * k, hy + 5 * k, 6 * k, 1.4 * k);
      }
      if (d.crown) {
        // khăn pharaoh
        ctx.fillStyle = lg(ctx, 0, hy - 12 * k, 0, hy + 14 * k, [c1, U.shade(c1, -0.3)]);
        ctx.beginPath(); ctx.moveTo(-11 * k, hy - 4 * k); ctx.lineTo(-14 * k, hy + 14 * k); ctx.lineTo(-6 * k, hy + 12 * k); ctx.lineTo(-4 * k, hy - 6 * k); ctx.fill();
        ctx.strokeStyle = c0; ctx.lineWidth = 1.5 * k;
        for (let i = 0; i < 4; i++) { ctx.beginPath(); ctx.moveTo(-12 * k, hy + i * 4 * k); ctx.lineTo(-5 * k, hy + i * 4 * k - 1); ctx.stroke(); }
        Sprites.crown(ctx, 1 * k, hy - 8 * k, 16 * k);
      }
      // tay + vũ khí
      const atk = m.atkAnim > 0 ? (1 - m.atkAnim / 0.35) : -1;
      let wa = -0.6; if (atk >= 0) wa = -1.8 + atk * 2.8;
      const sx = 4 * k, sy = -25 * k + by;
      const hx = sx + Math.cos(wa) * 9 * k, hy2 = sy + Math.sin(wa) * 9 * k;
      ctx.strokeStyle = U.shade(skin, -0.1); ctx.lineWidth = 4.5 * k;
      ctx.beginPath(); ctx.moveTo(sx, sy); ctx.lineTo(hx, hy2); ctx.stroke();
      ctx.save(); ctx.translate(hx, hy2); ctx.rotate(wa);
      if (d.weapon === 'dagger') {
        ctx.fillStyle = '#c9d0d8'; ctx.beginPath(); ctx.moveTo(2 * k, -2 * k); ctx.lineTo(16 * k, 0); ctx.lineTo(2 * k, 2 * k); ctx.fill();
        ctx.fillStyle = '#5a3a1a'; ctx.fillRect(-4 * k, -1.5 * k, 6 * k, 3 * k);
      } else if (d.weapon === 'sword') {
        ctx.scale(k, k); Sprites.weapon(ctx, 'sword', d.helm ? 6 : 7, 0, t, -1);
      } else if (d.ranged) {
        ctx.strokeStyle = '#4a2a14'; ctx.lineWidth = 2.5 * k; ctx.beginPath(); ctx.moveTo(-8 * k, 0); ctx.lineTo(22 * k, 0); ctx.stroke();
        ctx.shadowColor = d.ranged.color; ctx.shadowBlur = 12; ctx.fillStyle = d.ranged.color; ell(ctx, 24 * k, 0, 4 * k, 4 * k); ctx.fill(); ctx.shadowBlur = 0;
      }
      ctx.restore();
    },
    spider(ctx, m, s, c0, c1, t, mv) {
      const ph = t * (mv ? 14 : 2);
      ctx.strokeStyle = U.shade(c0, -0.3); ctx.lineWidth = Math.max(1.5, s * 0.1); ctx.lineCap = 'round';
      for (let i = 0; i < 4; i++) for (const sd of [-1, 1]) {
        const ax = (i - 1.5) * s * 0.3, sw = Math.sin(ph + i * 1.3 + (sd > 0 ? 0 : Math.PI)) * s * 0.15;
        ctx.beginPath(); ctx.moveTo(ax, -s * 0.6); ctx.lineTo(ax + (i - 1.5) * s * 0.5 + sw, -s * 1.0 + sd * 0.0); ctx.lineTo(ax + (i - 1.5) * s * 0.75 + sw, -1); ctx.stroke();
      }
      if (m.d.tail) {
        ctx.strokeStyle = c0; ctx.lineWidth = s * 0.22;
        const sw = Math.sin(t * 4) * 0.15;
        ctx.beginPath(); ctx.moveTo(-s * 0.7, -s * 0.7); ctx.bezierCurveTo(-s * 1.6, -s * 0.9, -s * 1.5, -s * (2.1 + sw), -s * 0.6, -s * 2.0); ctx.stroke();
        ctx.fillStyle = c1; ctx.beginPath(); ctx.moveTo(-s * 0.6, -s * 2.2); ctx.lineTo(-s * 0.1, -s * 1.9); ctx.lineTo(-s * 0.6, -s * 1.75); ctx.fill();
        // càng
        ctx.fillStyle = U.shade(c0, 0.1);
        ell(ctx, s * 1.05, -s * 0.85, s * 0.3, s * 0.18, -0.4); ctx.fill(); ell(ctx, s * 1.0, -s * 0.45, s * 0.3, s * 0.16, 0.4); ctx.fill();
      }
      ctx.fillStyle = rg(ctx, -s * 0.3, -s * 1.1, s * 0.1, s * 1.1, [U.shade(c0, 0.35), c0, U.shade(c0, -0.5)]);
      ell(ctx, -s * 0.35, -s * 0.75, s * 0.7, s * 0.55); ctx.fill();
      if (!m.d.tail) { ctx.fillStyle = U.rgba(c1, 0.85); ctx.beginPath(); ctx.moveTo(-s * 0.35, -s * 1.1); ctx.lineTo(-s * 0.2, -s * 0.75); ctx.lineTo(-s * 0.35, -s * 0.45); ctx.lineTo(-s * 0.5, -s * 0.75); ctx.fill(); }
      ctx.fillStyle = lg(ctx, 0, -s, 0, -s * 0.3, [U.shade(c0, 0.25), U.shade(c0, -0.2)]);
      ell(ctx, s * 0.45, -s * 0.65, s * 0.38, s * 0.33); ctx.fill();
      Sprites.glowEyes(ctx, s * 0.52, -s * 0.75, s * 0.07, m.d.tail ? '#ffe14a' : c1, 2.2);
      Sprites.glowEyes(ctx, s * 0.6, -s * 0.6, s * 0.05, m.d.tail ? '#ffe14a' : c1, 2.2);
    },
    treant(ctx, m, s, c0, c1, t, mv) {
      const sw = mv ? Math.sin(t * 6) * 0.08 : Math.sin(t * 1.5) * 0.03;
      ctx.save(); ctx.rotate(sw);
      ctx.fillStyle = lg(ctx, -s * 0.5, 0, s * 0.5, 0, [U.shade(c0, -0.3), c0, U.shade(c0, 0.15), U.shade(c0, -0.3)]);
      ctx.beginPath(); ctx.moveTo(-s * 0.6, 0); ctx.lineTo(-s * 0.4, -s * 1.5); ctx.lineTo(s * 0.4, -s * 1.5); ctx.lineTo(s * 0.6, 0);
      ctx.quadraticCurveTo(s * 0.2, -s * 0.2, 0, 0); ctx.quadraticCurveTo(-s * 0.2, -s * 0.2, -s * 0.6, 0); ctx.fill();
      ctx.strokeStyle = U.shade(c0, -0.45); ctx.lineWidth = 1.5;
      for (let i = 0; i < 3; i++) { ctx.beginPath(); ctx.moveTo(-s * 0.25 + i * s * 0.25, -s * 0.2); ctx.quadraticCurveTo(-s * 0.3 + i * s * 0.25, -s * 0.8, -s * 0.2 + i * s * 0.25, -s * 1.4); ctx.stroke(); }
      // cành tay
      ctx.strokeStyle = c0; ctx.lineWidth = s * 0.16; ctx.lineCap = 'round';
      const arm = m.atkAnim > 0 ? -0.8 : Math.sin(t * 3) * 0.2;
      ctx.beginPath(); ctx.moveTo(s * 0.35, -s * 1.1); ctx.quadraticCurveTo(s * 0.9, -s * (1.0 + arm), s * 1.2, -s * (0.6 + arm)); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(-s * 0.35, -s * 1.1); ctx.quadraticCurveTo(-s * 0.9, -s * 1.2, -s * 1.1, -s * 0.8); ctx.stroke();
      // tán lá
      const leaves = [[0, -1.9, 0.75], [-0.55, -1.6, 0.55], [0.55, -1.65, 0.55], [-0.25, -2.35, 0.5], [0.35, -2.3, 0.5]];
      for (const [x, y, r] of leaves) {
        ctx.fillStyle = rg(ctx, x * s - r * s * 0.3, y * s - r * s * 0.4, 1, r * s * 1.2, [U.shade(c1, 0.35), c1, U.shade(c1, -0.4)]);
        ell(ctx, x * s, y * s, r * s, r * s * 0.85); ctx.fill();
      }
      ctx.fillStyle = '#1a0f05'; ell(ctx, s * 0.1, -s * 1.15, s * 0.3, s * 0.12); ctx.fill();
      Sprites.glowEyes(ctx, -s * 0.05, -s * 1.17, s * 0.07, m.d.boss ? '#ff4a2a' : '#c8ff5a', 3.2);
      ctx.fillStyle = '#1a0f05'; ell(ctx, s * 0.08, -s * 0.75, s * 0.18, s * 0.1); ctx.fill();
      ctx.restore();
    },
    golem(ctx, m, s, c0, c1, t, mv) {
      const d = m.d, ph = t * (mv ? 7 : 1.5);
      const bob = mv ? Math.abs(Math.sin(ph)) * s * 0.08 : 0;
      const stone = (x, y, w, h, r) => {
        ctx.fillStyle = d.furry ? rg(ctx, x - w * 0.2, y - h * 0.3, 1, Math.max(w, h), ['#ffffff', c0, U.shade(c1, 0.2)]) : lg(ctx, x, y - h, x, y + h, [U.shade(c0, 0.3), c0, U.shade(c0, -0.4)]);
        if (d.furry) { ell(ctx, x, y, w, h); ctx.fill(); }
        else { ctx.beginPath(); ctx.moveTo(x - w, y - h * 0.6); ctx.lineTo(x - w * 0.5, y - h); ctx.lineTo(x + w * 0.7, y - h * 0.9); ctx.lineTo(x + w, y - h * 0.2); ctx.lineTo(x + w * 0.8, y + h); ctx.lineTo(x - w * 0.8, y + h * 0.9); ctx.closePath(); ctx.fill(); }
      };
      const ls = mv ? Math.sin(ph) * s * 0.2 : 0;
      stone(-s * 0.4 + ls, -s * 0.3, s * 0.32, s * 0.32); stone(s * 0.4 - ls, -s * 0.3, s * 0.32, s * 0.32);
      stone(0, -s * 1.1 - bob, s * 0.85, s * 0.65);
      const arm = m.atkAnim > 0 ? -s * 0.5 : 0;
      stone(s * 0.95, -s * 0.85 - bob + arm, s * 0.35, s * 0.45); stone(-s * 0.95, -s * 0.9 - bob, s * 0.33, s * 0.42);
      stone(s * 0.15, -s * 1.85 - bob, s * 0.42, s * 0.36);
      if (!d.furry) {
        ctx.save(); ctx.globalCompositeOperation = 'lighter'; ctx.strokeStyle = U.rgba(c1, 0.75 + Math.sin(t * 5) * 0.2); ctx.lineWidth = 2; ctx.shadowColor = c1; ctx.shadowBlur = 8;
        ctx.beginPath(); ctx.moveTo(-s * 0.5, -s * 1.4 - bob); ctx.lineTo(-s * 0.1, -s * 1.05 - bob); ctx.lineTo(-s * 0.3, -s * 0.7 - bob);
        ctx.moveTo(s * 0.3, -s * 1.5 - bob); ctx.lineTo(s * 0.15, -s * 1.1 - bob); ctx.lineTo(s * 0.5, -s * 0.8 - bob); ctx.stroke();
        ctx.restore();
        Sprites.glowEyes(ctx, s * 0.12, -s * 1.88 - bob, s * 0.08, c1, 2.6);
      } else {
        ctx.fillStyle = '#7aa8d8'; ell(ctx, s * 0.3, -s * 1.8 - bob, s * 0.26, s * 0.22); ctx.fill();
        Sprites.glowEyes(ctx, s * 0.2, -s * 1.86 - bob, s * 0.06, '#1a3a6a', 2.4);
        ctx.fillStyle = '#fff'; ctx.fillRect(s * 0.22, -s * 1.7 - bob, s * 0.05, s * 0.07); ctx.fillRect(s * 0.38, -s * 1.7 - bob, s * 0.05, s * 0.07);
      }
    },
    eye(ctx, m, s, c0, c1, t) {
      const fy = -s * 1.4 + Math.sin(t * 2.5) * s * 0.12;
      ctx.strokeStyle = U.shade(c0, 0.2); ctx.lineCap = 'round';
      for (let i = 0; i < 6; i++) {
        ctx.lineWidth = s * 0.12;
        const bx = (i - 2.5) * s * 0.25;
        ctx.beginPath(); ctx.moveTo(bx, fy + s * 0.5);
        ctx.quadraticCurveTo(bx + Math.sin(t * 3 + i) * s * 0.4, fy + s * 0.9, bx + Math.sin(t * 3 + i + 1) * s * 0.3, fy + s * 1.25); ctx.stroke();
      }
      ctx.save(); ctx.shadowColor = c1; ctx.shadowBlur = 18;
      ctx.fillStyle = rg(ctx, -s * 0.25, fy - s * 0.3, s * 0.1, s * 1.1, [U.shade(c0, 0.45), c0, U.shade(c0, -0.5)]);
      ell(ctx, 0, fy, s * 0.8, s * 0.75); ctx.fill(); ctx.restore();
      ctx.fillStyle = rg(ctx, s * 0.15, fy, 1, s * 0.5, ['#fff', '#f0d6ff', '#c7a0d8']); ell(ctx, s * 0.15, fy, s * 0.5, s * 0.42); ctx.fill();
      ctx.fillStyle = rg(ctx, s * 0.3, fy, 1, s * 0.28, [U.shade(c1, 0.5), c1, U.shade(c1, -0.5)]); ell(ctx, s * 0.3, fy, s * 0.27, s * 0.27); ctx.fill();
      ctx.fillStyle = '#0a0010'; ell(ctx, s * 0.33, fy, s * 0.07, s * 0.2); ctx.fill();
      ctx.fillStyle = 'rgba(255,255,255,0.8)'; ell(ctx, s * 0.22, fy - s * 0.1, s * 0.06, s * 0.06); ctx.fill();
      if (m.d.boss) { ctx.fillStyle = '#ffe1f0';
        for (let i = 0; i < 5; i++) { const a = -Math.PI * 0.85 + i * 0.4; ctx.beginPath(); ctx.moveTo(Math.cos(a) * s * 0.7, fy + Math.sin(a) * s * 0.68); ctx.lineTo(Math.cos(a) * s * 1.1, fy + Math.sin(a) * s * 1.05); ctx.lineTo(Math.cos(a + 0.15) * s * 0.75, fy + Math.sin(a + 0.15) * s * 0.7); ctx.fill(); } }
    },
    ghost(ctx, m, s, c0, c1, t) {
      const fy = -s * 1.3 + Math.sin(t * 2.5) * s * 0.12;
      ctx.save(); ctx.globalAlpha = 0.92; ctx.shadowColor = c1; ctx.shadowBlur = 16;
      ctx.fillStyle = lg(ctx, 0, fy - s, 0, fy + s * 1.2, [U.shade(c0, 0.3), c0, U.rgba(c0.length === 7 ? c0 : '#888888', 0)]);
      ctx.beginPath(); ctx.moveTo(-s * 0.75, fy);
      ctx.bezierCurveTo(-s * 0.8, fy - s * 1.3, s * 0.8, fy - s * 1.3, s * 0.75, fy);
      for (let i = 0; i <= 4; i++) { const x = s * 0.75 - i * s * 0.375; ctx.lineTo(x, fy + s * (0.9 + Math.sin(t * 6 + i) * 0.2) * (i % 2 ? 0.75 : 1)); }
      ctx.closePath(); ctx.fill(); ctx.restore();
      if (m.d.scythe) {
        ctx.strokeStyle = '#3a2a1a'; ctx.lineWidth = 2.5; ctx.beginPath(); ctx.moveTo(s * 0.6, fy + s * 0.8); ctx.lineTo(s * 0.9, fy - s * 1.2); ctx.stroke();
        ctx.save(); ctx.shadowColor = c1; ctx.shadowBlur = 10; ctx.fillStyle = '#d8d0ff';
        ctx.beginPath(); ctx.moveTo(s * 0.9, fy - s * 1.2); ctx.quadraticCurveTo(s * 0.2, fy - s * 1.6, -s * 0.4, fy - s * 0.9); ctx.quadraticCurveTo(s * 0.2, fy - s * 1.25, s * 0.85, fy - s * 0.95); ctx.fill(); ctx.restore();
        ctx.fillStyle = '#05030a'; ell(ctx, s * 0.1, fy - s * 0.35, s * 0.45, s * 0.42); ctx.fill();
      }
      Sprites.glowEyes(ctx, -s * 0.05, fy - s * 0.35, s * 0.11, m.d.scythe ? '#c08aff' : (m.d.boss ? '#ffffff' : '#1a4a7a'), 3);
      if (m.d.crown) Sprites.crown(ctx, 0, fy - s * 0.85, s * 0.75);
      if (m.d.boss) { // tinh thể băng quanh
        for (let i = 0; i < 4; i++) { const a = t * 1.5 + i * Math.PI / 2; const x = Math.cos(a) * s * 1.1, y = fy + Math.sin(a) * s * 0.4;
          ctx.fillStyle = '#d8faff'; ctx.save(); ctx.translate(x, y); ctx.rotate(a); ctx.beginPath(); ctx.moveTo(0, -8); ctx.lineTo(4, 0); ctx.lineTo(0, 8); ctx.lineTo(-4, 0); ctx.fill(); ctx.restore(); }
      }
    },
    worm(ctx, m, s, c0, c1, t, mv) {
      const n = 6;
      for (let i = n - 1; i >= 0; i--) {
        const x = -i * s * 0.42, y = -s * 0.5 - Math.abs(Math.sin(t * 5 - i * 0.7)) * s * 0.5 * (i < n - 1 ? 1 : 0.4);
        const r = s * (0.55 - i * 0.04);
        ctx.fillStyle = rg(ctx, x - r * 0.3, y - r * 0.4, 1, r * 1.2, [U.shade(c0, 0.35), c0, c1]);
        ell(ctx, x, y, r, r * 0.9); ctx.fill();
        ctx.strokeStyle = U.rgba('#3a2010', 0.4); ctx.lineWidth = 1.2; ell(ctx, x, y, r * 0.75, r * 0.7); ctx.stroke();
      }
      const hy = -s * 0.6 - Math.abs(Math.sin(t * 5)) * s * 0.5;
      ctx.fillStyle = '#4a1a10'; ell(ctx, s * 0.35, hy, s * 0.25, s * 0.32); ctx.fill();
      ctx.fillStyle = '#fff3d0';
      for (let i = 0; i < 5; i++) { const a = i / 5 * Math.PI * 2 + t; ctx.beginPath(); ctx.moveTo(s * 0.35 + Math.cos(a) * s * 0.25, hy + Math.sin(a) * s * 0.3); ctx.lineTo(s * 0.35 + Math.cos(a) * s * 0.1, hy + Math.sin(a) * s * 0.12); ctx.lineTo(s * 0.35 + Math.cos(a + 0.4) * s * 0.25, hy + Math.sin(a + 0.4) * s * 0.3); ctx.fill(); }
    },
    dragon(ctx, m, s, c0, c1, t) {
      const flap = Math.sin(t * 4);
      const fy = -s * 0.9 + flap * s * 0.06;
      // cánh sau
      const wing = (sd) => {
        ctx.save(); ctx.translate(-s * 0.1, fy - s * 0.3); ctx.rotate(sd * (0.2 + flap * 0.35) - 0.3);
        ctx.fillStyle = lg(ctx, 0, 0, s * 1.2, -s, [U.shade(c0, -0.3), U.rgba(c1, 0.85)]);
        ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(-s * 0.4, -s * 1.3); ctx.lineTo(-s * 1.4, -s * 1.1); ctx.quadraticCurveTo(-s * 1.0, -s * 0.7, -s * 1.3, -s * 0.4);
        ctx.quadraticCurveTo(-s * 0.8, -s * 0.3, -s * 1.0, 0); ctx.quadraticCurveTo(-s * 0.5, -s * 0.05, 0, s * 0.2); ctx.closePath(); ctx.fill();
        ctx.strokeStyle = U.shade(c0, -0.5); ctx.lineWidth = 2; ctx.stroke();
        ctx.restore();
      };
      wing(1);
      // đuôi
      ctx.strokeStyle = c0; ctx.lineCap = 'round'; ctx.lineWidth = s * 0.25;
      ctx.beginPath(); ctx.moveTo(-s * 0.5, fy + s * 0.2); ctx.quadraticCurveTo(-s * 1.3, fy + s * 0.6 + Math.sin(t * 3) * s * 0.2, -s * 1.7, fy + s * 0.1); ctx.stroke();
      ctx.fillStyle = c1; ctx.beginPath(); ctx.moveTo(-s * 1.7, fy - s * 0.15); ctx.lineTo(-s * 2.0, fy + s * 0.15); ctx.lineTo(-s * 1.6, fy + s * 0.3); ctx.fill();
      // thân
      ctx.fillStyle = rg(ctx, 0, fy - s * 0.3, s * 0.1, s, [U.shade(c0, 0.35), c0, U.shade(c0, -0.45)]);
      ell(ctx, 0, fy, s * 0.75, s * 0.5); ctx.fill();
      ctx.fillStyle = lg(ctx, 0, fy, 0, fy + s * 0.5, [c1, U.shade(c1, -0.3)]); ell(ctx, s * 0.15, fy + s * 0.18, s * 0.45, s * 0.28); ctx.fill();
      // chân
      ctx.fillStyle = U.shade(c0, -0.2); ell(ctx, -s * 0.35, fy + s * 0.5, s * 0.18, s * 0.3); ctx.fill(); ell(ctx, s * 0.35, fy + s * 0.5, s * 0.18, s * 0.3); ctx.fill();
      // cổ + đầu
      ctx.strokeStyle = c0; ctx.lineWidth = s * 0.3;
      const hx = s * 0.95, hy = fy - s * 0.75 + Math.sin(t * 2) * s * 0.05;
      ctx.beginPath(); ctx.moveTo(s * 0.4, fy - s * 0.2); ctx.quadraticCurveTo(s * 0.9, fy - s * 0.3, hx, hy); ctx.stroke();
      ctx.fillStyle = lg(ctx, hx, hy - s * 0.3, hx, hy + s * 0.3, [U.shade(c0, 0.3), c0]);
      ctx.beginPath(); ctx.moveTo(hx - s * 0.25, hy - s * 0.22); ctx.lineTo(hx + s * 0.55, hy - s * 0.05); ctx.lineTo(hx + s * 0.5, hy + s * 0.15); ctx.lineTo(hx - s * 0.2, hy + s * 0.25); ctx.closePath(); ctx.fill();
      ctx.fillStyle = '#f5e6c8';
      ctx.beginPath(); ctx.moveTo(hx - s * 0.15, hy - s * 0.2); ctx.lineTo(hx - s * 0.5, hy - s * 0.55); ctx.lineTo(hx - s * 0.02, hy - s * 0.18); ctx.fill();
      ctx.beginPath(); ctx.moveTo(hx + s * 0.05, hy - s * 0.17); ctx.lineTo(hx - s * 0.2, hy - s * 0.6); ctx.lineTo(hx + s * 0.15, hy - s * 0.14); ctx.fill();
      Sprites.glowEyes(ctx, hx + s * 0.12, hy - s * 0.06, s * 0.06, '#ffee55', 2);
      // lửa miệng
      ctx.save(); ctx.globalCompositeOperation = 'lighter';
      ctx.fillStyle = rg(ctx, hx + s * 0.6, hy + s * 0.05, 1, s * 0.3, ['rgba(255,240,150,0.9)', 'rgba(255,100,20,0.4)', 'rgba(255,50,0,0)']);
      ell(ctx, hx + s * 0.62, hy + s * 0.05, s * 0.25 + Math.sin(t * 12) * s * 0.05, s * 0.15); ctx.fill(); ctx.restore();
      wing(-1);
    },
  },

  // ---------------- CẢNH VẬT (cache) ----------------
  _deco: {},
  deco(type, v) {
    const key = type + v;
    if (Sprites._deco[key]) return Sprites._deco[key];
    const R = U.seeded(v * 9973 + type.length * 131);
    const r = (a, b) => a + R() * (b - a);
    let W = 160, H = 200;
    const c = U.makeCanvas(W, H), x = c.getContext('2d');
    const bx = W / 2, by = H - 14;
    const shadow = (rx, ry) => { x.fillStyle = 'rgba(0,0,0,0.3)'; ell(x, bx, by, rx, ry); x.fill(); };
    const blob = (cx, cy, rad, col) => { x.fillStyle = rg(x, cx - rad * 0.35, cy - rad * 0.45, rad * 0.1, rad * 1.15, [U.shade(col, 0.35), col, U.shade(col, -0.45)]); ell(x, cx, cy, rad, rad * 0.9); x.fill(); };
    let flat = false;
    switch (type) {
      case 'tree': {
        shadow(40, 12);
        x.fillStyle = lg(x, bx - 8, 0, bx + 8, 0, ['#4a2e16', '#7a4f2a', '#3a220f']); x.beginPath(); x.moveTo(bx - 9, by); x.lineTo(bx - 6, by - 60); x.lineTo(bx + 6, by - 60); x.lineTo(bx + 10, by); x.fill();
        const greens = ['#3f8a34', '#4f9e3e', '#5cb047'];
        const pts = [[0, -95, 38], [-28, -78, 28], [28, -80, 28], [-14, -118, 26], [16, -116, 26], [0, -70, 26]];
        pts.forEach(([dx, dy, rad], i) => blob(bx + dx + r(-4, 4), by + dy + r(-4, 4), rad * r(0.9, 1.1), greens[i % 3]));
        for (let i = 0; i < 6; i++) { x.fillStyle = R() < 0.5 ? '#ff6a6a' : '#fff1a0'; ell(x, bx + r(-35, 35), by + r(-125, -70), 2.5, 2.5); x.fill(); }
        break; }
      case 'pine': case 'snowpine': {
        shadow(30, 10);
        x.fillStyle = '#4a2e16'; x.fillRect(bx - 5, by - 30, 10, 30);
        const col = type === 'pine' ? ['#1f4a2a', '#2a6a38'] : ['#2a5a48', '#3d7a5e'];
        for (let i = 0; i < 4; i++) {
          const y = by - 22 - i * 30, w = 40 - i * 8;
          x.fillStyle = lg(x, bx - w, 0, bx + w, 0, [U.shade(col[0], -0.2), col[1], col[0]]);
          x.beginPath(); x.moveTo(bx - w, y); x.lineTo(bx, y - 48); x.lineTo(bx + w, y); x.quadraticCurveTo(bx, y + 8, bx - w, y); x.fill();
          if (type === 'snowpine') { x.fillStyle = 'rgba(245,250,255,0.95)'; x.beginPath(); x.moveTo(bx - w * 0.55, y - 20); x.lineTo(bx, y - 48); x.lineTo(bx + w * 0.5, y - 22); x.quadraticCurveTo(bx, y - 14, bx - w * 0.55, y - 20); x.fill(); }
        }
        break; }
      case 'deadtree': {
        shadow(26, 8);
        x.strokeStyle = lg(x, bx - 10, 0, bx + 10, 0, ['#2a1c14', '#4a3628', '#2a1c14']); x.lineCap = 'round';
        const br = (x0, y0, a, len, w, d) => { if (d > 4 || len < 6) return; const x1 = x0 + Math.cos(a) * len, y1 = y0 + Math.sin(a) * len; x.lineWidth = w; x.beginPath(); x.moveTo(x0, y0); x.lineTo(x1, y1); x.stroke(); br(x1, y1, a - r(0.3, 0.7), len * 0.7, w * 0.65, d + 1); br(x1, y1, a + r(0.3, 0.7), len * 0.68, w * 0.65, d + 1); };
        br(bx, by, -Math.PI / 2 + r(-0.1, 0.1), 50, 11, 0);
        break; }
      case 'bush': {
        H = 80; shadow(30, 9);
        [[-16, -18, 18], [14, -18, 18], [0, -28, 20]].forEach(([dx, dy, rad], i) => blob(bx + dx, by + dy, rad, ['#3e8a33', '#4b9a3c', '#57ab45'][i]));
        for (let i = 0; i < 5; i++) { x.fillStyle = '#ff5a7a'; ell(x, bx + r(-26, 26), by + r(-40, -10), 2.2, 2.2); x.fill(); }
        break; }
      case 'rock': {
        shadow(30, 9);
        const col = ['#8d8f96', '#7a7c84', '#9a8f80'][v % 3];
        x.fillStyle = lg(x, bx, by - 50, bx, by, [U.shade(col, 0.35), col, U.shade(col, -0.45)]);
        x.beginPath(); x.moveTo(bx - 30, by - 2); x.lineTo(bx - 26, by - 24); x.lineTo(bx - 8, by - 42); x.lineTo(bx + 16, by - 36); x.lineTo(bx + 30, by - 14); x.lineTo(bx + 26, by); x.closePath(); x.fill();
        x.fillStyle = 'rgba(255,255,255,0.15)'; x.beginPath(); x.moveTo(bx - 24, by - 24); x.lineTo(bx - 8, by - 40); x.lineTo(bx + 4, by - 30); x.lineTo(bx - 12, by - 20); x.fill();
        if (R() < 0.6) { x.fillStyle = 'rgba(80,140,60,0.7)'; ell(x, bx - 6, by - 38, 12, 4); x.fill(); }
        break; }
      case 'shroom': {
        H = 90; shadow(22, 7);
        for (let i = 0; i < 4; i++) {
          const dx = r(-20, 20), h = r(14, 34), cr = r(7, 13), col = ['#5ae0ff', '#c46aff', '#7aff9a'][i % 3];
          x.fillStyle = '#e8e0cf'; x.fillRect(bx + dx - 2, by - h, 4, h);
          x.save(); x.shadowColor = col; x.shadowBlur = 15; x.fillStyle = rg(x, bx + dx, by - h - 3, 1, cr, ['#ffffff', col, U.shade(col, -0.4)]);
          x.beginPath(); x.ellipse(bx + dx, by - h, cr, cr * 0.7, 0, Math.PI, 0); x.fill(); x.restore();
        }
        break; }
      case 'cactus': {
        shadow(24, 8);
        const g = lg(x, bx - 12, 0, bx + 12, 0, ['#2f7a3a', '#4fae52', '#2a6a32']);
        x.fillStyle = g; rr(x, bx - 11, by - 90, 22, 90, 11); x.fill();
        rr(x, bx - 34, by - 62, 12, 34, 6); x.fill(); x.fillRect(bx - 28, by - 36, 20, 10);
        rr(x, bx + 20, by - 75, 12, 38, 6); x.fill(); x.fillRect(bx + 8, by - 44, 18, 10);
        x.strokeStyle = 'rgba(20,60,20,0.5)'; x.lineWidth = 1.5; for (let i = -1; i <= 1; i++) { x.beginPath(); x.moveTo(bx + i * 5, by - 86); x.lineTo(bx + i * 5, by - 4); x.stroke(); }
        if (R() < 0.6) { x.fillStyle = '#ff6ab0'; ell(x, bx, by - 92, 6, 4); x.fill(); }
        break; }
      case 'pillar': case 'ruin': {
        shadow(30, 9);
        const col = type === 'pillar' ? '#d8b98a' : '#4a4060';
        const h = r(70, 120);
        x.fillStyle = lg(x, bx - 18, 0, bx + 18, 0, [U.shade(col, -0.35), U.shade(col, 0.2), U.shade(col, -0.2)]);
        x.fillRect(bx - 16, by - h, 32, h);
        x.fillStyle = U.shade(col, 0.1); x.fillRect(bx - 22, by - 10, 44, 10);
        x.beginPath(); x.moveTo(bx - 20, by - h); x.lineTo(bx - 10, by - h - 12); x.lineTo(bx + 4, by - h - 4); x.lineTo(bx + 20, by - h - 14); x.lineTo(bx + 20, by - h); x.fill();
        x.strokeStyle = 'rgba(0,0,0,0.2)'; x.lineWidth = 2; for (let i = -1; i <= 1; i++) { x.beginPath(); x.moveTo(bx + i * 8, by - h); x.lineTo(bx + i * 8, by - 10); x.stroke(); }
        if (type === 'ruin') { x.save(); x.shadowColor = '#b26aff'; x.shadowBlur = 10; x.fillStyle = '#d6a0ff'; x.font = 'bold 18px serif'; x.textAlign = 'center'; x.fillText('ᛟ', bx, by - h * 0.55); x.restore(); }
        break; }
      case 'obsidian': case 'crystal': case 'voidcrystal': {
        shadow(28, 9);
        const col = type === 'obsidian' ? ['#1a1218', '#ff6a2a'] : type === 'crystal' ? ['#bfefff', '#ffffff'] : ['#5a2a9a', '#ff6aff'];
        const n = 3 + Math.floor(R() * 3);
        for (let i = 0; i < n; i++) {
          const dx = r(-22, 22), h = r(30, 80), w = r(8, 14), a = r(-0.35, 0.35);
          x.save(); x.translate(bx + dx, by - 4); x.rotate(a);
          x.fillStyle = lg(x, -w, 0, w, 0, [U.shade(col[0], 0.4), col[0], U.shade(col[0], -0.4)]);
          if (type !== 'obsidian') { x.shadowColor = col[1]; x.shadowBlur = 14; x.globalAlpha = 0.92; }
          x.beginPath(); x.moveTo(-w, 0); x.lineTo(-w * 0.8, -h * 0.75); x.lineTo(0, -h); x.lineTo(w * 0.8, -h * 0.75); x.lineTo(w, 0); x.closePath(); x.fill();
          x.strokeStyle = U.rgba(col[1] === '#ffffff' ? '#ffffff' : col[1], 0.8); x.lineWidth = 1.2; x.shadowBlur = 0;
          x.beginPath(); x.moveTo(0, -h); x.lineTo(0, 0); x.stroke();
          x.restore();
        }
        break; }
      case 'flower': {
        flat = true; W = 90; H = 60;
        const cols = ['#ff6a8a', '#fff16a', '#ffffff', '#b28aff', '#ff9a4a'];
        for (let i = 0; i < 9; i++) {
          const fx = r(10, 80), fy = r(10, 50), col = cols[Math.floor(R() * cols.length)];
          x.strokeStyle = '#2e6a24'; x.lineWidth = 1.2; x.beginPath(); x.moveTo(fx, fy); x.lineTo(fx, fy + 6); x.stroke();
          x.fillStyle = col; for (let p = 0; p < 5; p++) { const a = p / 5 * Math.PI * 2; ell(x, fx + Math.cos(a) * 2.6, fy + Math.sin(a) * 2.6, 2.2, 2.2); x.fill(); }
          x.fillStyle = '#ffd23a'; ell(x, fx, fy, 1.6, 1.6); x.fill();
        }
        break; }
      case 'bones': {
        flat = true; W = 90; H = 60;
        x.fillStyle = '#ece3cc'; x.strokeStyle = '#a89c80'; x.lineWidth = 1;
        ell(x, 40, 28, 11, 9); x.fill(); x.stroke();
        x.fillStyle = '#2a2018'; ell(x, 36, 27, 2.6, 3); x.fill(); ell(x, 44, 27, 2.6, 3); x.fill();
        x.fillStyle = '#ece3cc';
        for (let i = 0; i < 3; i++) { x.save(); x.translate(r(15, 75), r(15, 50)); x.rotate(r(0, 3)); rr(x, -12, -2, 24, 4, 2); x.fill(); ell(x, -12, -2, 3, 3); x.fill(); ell(x, 12, 2, 3, 3); x.fill(); x.restore(); }
        break; }
      case 'lava': {
        flat = true; W = 150; H = 90;
        x.fillStyle = '#1a0c08'; ell(x, 75, 45, 68, 38); x.fill();
        x.fillStyle = rg(x, 75, 45, 5, 60, ['#fff3a0', '#ffb02a', '#ff4a10', '#8a1a05']); ell(x, 75, 45, 60, 32); x.fill();
        x.strokeStyle = 'rgba(80,20,5,0.6)'; x.lineWidth = 2;
        for (let i = 0; i < 6; i++) { x.beginPath(); x.moveTo(r(30, 120), r(25, 65)); x.lineTo(r(30, 120), r(25, 65)); x.stroke(); }
        break; }
    }
    const out = { img: c, ox: W / 2, oy: flat ? H / 2 : H - 14, flat, w: W, h: H };
    if (H !== c.height || W !== c.width) { // cắt lại
      const c2 = U.makeCanvas(W, H); c2.getContext('2d').drawImage(c, 0, flat ? 0 : c.height - H, W, H, 0, 0, W, H); out.img = c2;
      if (!flat) out.oy = H - 14;
    }
    Sprites._deco[key] = out;
    return out;
  },

  // ---------------- MẶT ĐẤT ----------------
  ground(zone) {
    const S = 512, c = U.makeCanvas(S, S), x = c.getContext('2d');
    const R = U.seeded(zone.lv * 777 + 3); const r = (a, b) => a + R() * (b - a);
    const G = zone.ground;
    x.fillStyle = G[0]; x.fillRect(0, 0, S, S);
    const wrap = (fn) => { for (const ox of [-S, 0, S]) for (const oy of [-S, 0, S]) { x.save(); x.translate(ox, oy); fn(); x.restore(); } };
    // mảng màu lớn
    for (let i = 0; i < 40; i++) {
      const px = r(0, S), py = r(0, S), rad = r(30, 90), col = G[1 + Math.floor(R() * 3)];
      wrap(() => { x.fillStyle = rg(x, px, py, 1, rad, [U.rgba(col, 0.55), U.rgba(col, 0)]); ell(x, px, py, rad, rad * 0.7); x.fill(); });
    }
    const th = zone.theme;
    if (th === 'grass' || th === 'forest') {
      for (let i = 0; i < 1600; i++) {
        const px = r(0, S), py = r(0, S), h = r(3, 8), col = R() < 0.5 ? U.shade(G[2], r(-0.1, 0.25)) : U.shade(G[3], r(-0.1, 0.1));
        x.strokeStyle = col; x.lineWidth = 1.2; x.beginPath(); x.moveTo(px, py); x.lineTo(px + r(-2, 2), py - h); x.stroke();
      }
    } else if (th === 'desert') {
      x.strokeStyle = 'rgba(160,100,50,0.25)'; x.lineWidth = 2;
      for (let i = 0; i < 30; i++) { const py = r(0, S), px = r(0, S); wrap(() => { x.beginPath(); x.moveTo(px - 60, py); x.quadraticCurveTo(px, py - 10, px + 60, py); x.stroke(); }); }
      for (let i = 0; i < 900; i++) { x.fillStyle = R() < 0.5 ? 'rgba(255,240,200,0.35)' : 'rgba(140,80,40,0.25)'; x.fillRect(r(0, S), r(0, S), 1.5, 1.5); }
    } else if (th === 'volcano') {
      for (let i = 0; i < 18; i++) {
        let px = r(0, S), py = r(0, S); const pts = [[px, py]];
        for (let k = 0; k < 6; k++) { px += r(-30, 30); py += r(-30, 30); pts.push([px, py]); }
        wrap(() => {
          x.strokeStyle = 'rgba(255,90,20,0.55)'; x.lineWidth = 3; x.shadowColor = '#ff5a10'; x.shadowBlur = 8;
          x.beginPath(); pts.forEach(([a, b], k) => k ? x.lineTo(a, b) : x.moveTo(a, b)); x.stroke();
          x.strokeStyle = 'rgba(255,220,120,0.6)'; x.lineWidth = 1; x.stroke(); x.shadowBlur = 0;
        });
      }
      for (let i = 0; i < 600; i++) { x.fillStyle = 'rgba(0,0,0,0.25)'; x.fillRect(r(0, S), r(0, S), 2, 2); }
    } else if (th === 'ice') {
      for (let i = 0; i < 25; i++) {
        const px = r(0, S), py = r(0, S);
        wrap(() => { x.strokeStyle = 'rgba(140,180,220,0.35)'; x.lineWidth = 1; x.beginPath(); x.moveTo(px, py); for (let k = 0; k < 4; k++) x.lineTo(px + r(-40, 40), py + r(-40, 40)); x.stroke(); });
      }
      for (let i = 0; i < 400; i++) { x.fillStyle = 'rgba(255,255,255,0.8)'; x.fillRect(r(0, S), r(0, S), 1.5, 1.5); }
    } else if (th === 'void') {
      for (let i = 0; i < 14; i++) {
        const px = r(0, S), py = r(0, S), rad = r(10, 30);
        wrap(() => { x.strokeStyle = 'rgba(180,90,255,0.25)'; x.lineWidth = 1.5; ell(x, px, py, rad, rad * 0.6); x.stroke(); });
      }
      for (let i = 0; i < 300; i++) { x.fillStyle = R() < 0.3 ? 'rgba(220,140,255,0.5)' : 'rgba(0,0,0,0.3)'; x.fillRect(r(0, S), r(0, S), 1.5, 1.5); }
    }
    return c;
  },

  // ---------------- ICON VẬT PHẨM ----------------
  _icons: {},
  itemIcon(item) {
    const key = `${item.slot}_${item.cls}_${item.tier}_${item.rarity}`;
    if (Sprites._icons[key]) return Sprites._icons[key];
    const S = 64, c = U.makeCanvas(S, S), x = c.getContext('2d');
    const rc = DB.RARITY[item.rarity].color, tc = DB.TIER_COLORS[item.tier];
    x.fillStyle = rg(x, 32, 32, 2, 44, [U.rgba(rc, 0.45), U.rgba(rc, 0.08), 'rgba(0,0,0,0)']); x.fillRect(0, 0, S, S);
    x.translate(32, 32);
    if (item.rarity >= 3) { x.shadowColor = rc; x.shadowBlur = 10; }
    const metal = (a, b) => lg(x, a, -20, b, 20, [U.shade(tc, 0.6), tc, U.shade(tc, -0.45)]);
    switch (item.slot) {
      case 'weapon':
        x.rotate(-Math.PI / 4);
        if (item.cls === 'warrior') { x.translate(-14, 0); x.scale(1.3, 1.6); Sprites.weapon(x, 'sword', item.tier, item.rarity, 0, -1); }
        else if (item.cls === 'mage') { x.translate(-14, 0); x.scale(1.2, 1.5); Sprites.weapon(x, 'staff', item.tier, item.rarity, 0, -1); }
        else { x.rotate(Math.PI / 4); x.translate(4, 0); x.scale(1.4, 1.4); Sprites.weapon(x, 'bow', item.tier, item.rarity, 0, -1);
          x.strokeStyle = '#e8d8b0'; x.lineWidth = 1.2; x.beginPath(); x.moveTo(-12, 0); x.lineTo(10, 0); x.stroke(); }
        break;
      case 'helmet':
        x.fillStyle = metal(-18, 18); x.beginPath(); x.arc(0, 4, 18, Math.PI, 0); x.lineTo(18, 12); x.lineTo(-18, 12); x.closePath(); x.fill();
        x.shadowBlur = 0; x.fillStyle = '#111'; x.fillRect(-12, 0, 24, 4); x.fillRect(-2, 0, 4, 12);
        x.fillStyle = rc; x.beginPath(); x.moveTo(-3, -14); x.quadraticCurveTo(0, -26, 10, -24); x.quadraticCurveTo(4, -18, 3, -14); x.fill();
        break;
      case 'armor':
        x.fillStyle = metal(-20, 20);
        x.beginPath(); x.moveTo(-10, -18); x.lineTo(-22, -12); x.lineTo(-18, 2); x.lineTo(-13, 0); x.lineTo(-13, 20); x.lineTo(13, 20); x.lineTo(13, 0); x.lineTo(18, 2); x.lineTo(22, -12); x.lineTo(10, -18); x.quadraticCurveTo(0, -10, -10, -18); x.fill();
        x.shadowBlur = 0; x.strokeStyle = 'rgba(0,0,0,0.35)'; x.lineWidth = 1.5; x.beginPath(); x.moveTo(0, -12); x.lineTo(0, 20); x.stroke();
        x.fillStyle = rc; ell(x, 0, -3, 4, 4); x.fill();
        break;
      case 'boots':
        x.fillStyle = metal(-16, 16);
        x.beginPath(); x.moveTo(-10, -20); x.lineTo(4, -20); x.lineTo(4, 6); x.lineTo(18, 10); x.quadraticCurveTo(20, 18, 14, 18); x.lineTo(-10, 18); x.closePath(); x.fill();
        x.shadowBlur = 0; x.fillStyle = 'rgba(0,0,0,0.4)'; x.fillRect(-10, 14, 26, 4); x.fillStyle = rc; x.fillRect(-10, -14, 14, 3);
        break;
      case 'ring':
        x.strokeStyle = lg(x, -16, -16, 16, 16, ['#fff3b0', '#e6b43c', '#8a5a10']); x.lineWidth = 6; ell(x, 0, 6, 14, 12); x.stroke();
        x.shadowColor = rc; x.shadowBlur = 14; x.fillStyle = rg(x, -2, -12, 1, 9, ['#fff', rc, U.shade(rc, -0.5)]);
        x.beginPath(); x.moveTo(0, -20); x.lineTo(8, -10); x.lineTo(0, -2); x.lineTo(-8, -10); x.closePath(); x.fill();
        break;
      case 'amulet':
        x.strokeStyle = '#d8b04a'; x.lineWidth = 2; x.beginPath(); x.moveTo(-16, -22); x.quadraticCurveTo(0, 6, 16, -22); x.stroke();
        x.fillStyle = lg(x, 0, -6, 0, 20, ['#fff3b0', '#c08a20']); x.beginPath(); x.moveTo(0, -6); x.lineTo(12, 6); x.lineTo(0, 22); x.lineTo(-12, 6); x.closePath(); x.fill();
        x.shadowColor = rc; x.shadowBlur = 14; x.fillStyle = rg(x, -2, 4, 1, 8, ['#fff', rc, U.shade(rc, -0.5)]); ell(x, 0, 7, 6, 7); x.fill();
        break;
    }
    const url = c.toDataURL();
    Sprites._icons[key] = url;
    return url;
  },

  potionIcon(type) {
    const k = 'pot_' + type; if (Sprites._icons[k]) return Sprites._icons[k];
    const c = U.makeCanvas(64, 64), x = c.getContext('2d');
    const col = type === 'hp' ? '#ff3a4a' : type === 'mp' ? '#3a8aff' : '#ffcc33';
    x.translate(32, 34);
    x.fillStyle = 'rgba(220,240,255,0.25)'; x.strokeStyle = 'rgba(255,255,255,0.7)'; x.lineWidth = 2;
    x.beginPath(); x.moveTo(-6, -22); x.lineTo(-6, -10); x.arc(0, 6, 17, -Math.PI / 2 - 0.36, Math.PI * 1.5 + 0.36); x.lineTo(6, -22); x.closePath(); x.fill(); x.stroke();
    x.save(); x.beginPath(); x.arc(0, 6, 15, 0, Math.PI * 2); x.clip();
    x.fillStyle = rg(x, -4, 6, 1, 16, [U.shade(col, 0.5), col, U.shade(col, -0.5)]); x.fillRect(-16, -2, 32, 26); x.restore();
    x.fillStyle = 'rgba(255,255,255,0.6)'; ell(x, -6, 0, 3, 5, -0.4); x.fill();
    x.fillStyle = '#8a5a2a'; x.fillRect(-7, -28, 14, 7);
    const url = c.toDataURL(); Sprites._icons[k] = url; return url;
  },
};
