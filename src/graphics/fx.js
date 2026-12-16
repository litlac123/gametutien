// ===== Hiệu ứng hình ảnh: Hạt (Particles), Chữ sát thương, Vụ nổ, Vòng cảnh báo =====
import { U, ell, lg } from '../core/utils.js';
import { G, DB } from '../core/state.js';
import { Sprites } from './sprites.js';

export const FX = {
  _glow: {},
  glow(color) {
    if (FX._glow[color]) return FX._glow[color];
    const c = U.makeCanvas(64, 64), x = c.getContext('2d');
    const g = x.createRadialGradient(32, 32, 0, 32, 32, 32);
    g.addColorStop(0, 'rgba(255,255,255,1)');
    g.addColorStop(0.18, U.rgba(color, 1));
    g.addColorStop(0.5, U.rgba(color, 0.35));
    g.addColorStop(1, U.rgba(color, 0));
    x.fillStyle = g; x.fillRect(0, 0, 64, 64);
    FX._glow[color] = c; return c;
  },

  part(x, y, vx, vy, c, s, life, o = {}) {
    if (G.parts.length > 1800) return;
    G.parts.push({ x, y, vx, vy, c, s, life, max: life, add: !!o.add, grav: o.grav || 0, drag: o.drag || 0.98, shape: o.shape || 'c', rot: o.rot || 0 });
  },

  burst(x, y, c, n, sp, grav = 0) {
    for (let i = 0; i < n; i++) {
      const a = Math.random() * Math.PI * 2, s = U.rand(0.3, 1) * sp;
      FX.part(x, y, Math.cos(a) * s, Math.sin(a) * s, c, U.rand(3, 7), U.rand(0.4, 0.9), { add: true, grav });
    }
  },

  hit(x, y, c, n) {
    for (let i = 0; i < n; i++) {
      const a = Math.random() * Math.PI * 2, s = U.rand(80, 260);
      FX.part(x, y, Math.cos(a) * s, Math.sin(a) * s, c, U.rand(2, 4), U.rand(0.15, 0.35), { add: true, shape: 's' });
    }
    FX.add({ dur: 0.12, draw: (ctx, k) => {
      ctx.globalCompositeOperation = 'lighter';
      const r = 10 + k * 18;
      ctx.globalAlpha = 1 - k;
      ctx.drawImage(FX.glow(c), x - r, y - r, r * 2, r * 2);
    } });
  },

  dust(x, y) {
    FX.part(x + U.rand(-6, 6), y, U.rand(-15, 15), U.rand(-25, -5), 'rgba(200,190,170,0.5)', U.rand(3, 6), 0.5, { shape: 'd' });
  },

  text(x, y, txt, color, size = 14) {
    G.texts.push({ x, y, txt, color, size, t: 0, dur: 1.0, vy: -55 });
  },

  dmgText(x, y, dmg, crit, color) {
    G.texts.push({
      x, y, txt: U.fmt(dmg) + (crit ? '!' : ''),
      color: crit ? '#ffd23a' : (color || '#ffffff'),
      size: crit ? 22 : 14, t: 0, dur: crit ? 1.1 : 0.8,
      vy: crit ? -70 : -50, crit, vx: U.rand(-30, 30),
    });
  },

  add(f) { f.t = 0; G.fx.push(f); return f; },

  ring(x, y, r0, r1, c, dur, w = 4) {
    FX.add({ dur, draw: (ctx, k) => {
      ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = (1 - k) * 0.9;
      ctx.strokeStyle = c; ctx.lineWidth = w * (1 - k) + 1; ctx.shadowColor = c; ctx.shadowBlur = 12;
      ell(ctx, x, y, r0 + (r1 - r0) * k, (r0 + (r1 - r0) * k) * 0.5); ctx.stroke();
    } });
  },

  flash(x, y, r, c, dur = 0.3) {
    FX.add({ dur, draw: (ctx, k) => {
      ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = 1 - k;
      const rr2 = r * (0.6 + k * 0.6);
      ctx.drawImage(FX.glow(c), x - rr2, y - rr2, rr2 * 2, rr2 * 2);
    } });
  },

  slash(x, y, a, R, c) {
    FX.add({ dur: 0.2, draw: (ctx, k) => {
      ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = 1 - k;
      ctx.translate(x, y); ctx.rotate(a); ctx.scale(1, 0.75);
      const s = -1.15 + k * 0.5, e = 1.15 * Math.min(1, k * 3);
      const g = ctx.createRadialGradient(0, 0, R * 0.3, 0, 0, R);
      g.addColorStop(0, 'rgba(255,255,255,0)');
      g.addColorStop(0.7, U.rgba(c, 0.5));
      g.addColorStop(0.95, 'rgba(255,255,255,0.95)');
      g.addColorStop(1, 'rgba(255,255,255,0)');
      ctx.fillStyle = g;
      ctx.beginPath(); ctx.arc(0, 0, R, s, e); ctx.arc(0, 0, R * 0.45, e, s, true); ctx.closePath(); ctx.fill();
    } });
  },

  explosion(x, y, R, cols) {
    FX.flash(x, y - 10, R * 1.8, cols[1], 0.35);
    FX.ring(x, y, R * 0.3, R * 1.1, cols[0], 0.35, 6);
    for (let i = 0; i < 26; i++) {
      const a = Math.random() * Math.PI * 2, s = U.rand(60, R * 3);
      FX.part(x, y - 10, Math.cos(a) * s, Math.sin(a) * s * 0.6 - 60, U.pick(cols), U.rand(4, 10), U.rand(0.35, 0.8), { add: true, grav: 120 });
    }
    for (let i = 0; i < 8; i++) {
      FX.part(x + U.rand(-R * 0.5, R * 0.5), y + U.rand(-R * 0.3, R * 0.3), U.rand(-20, 20), U.rand(-60, -20), 'rgba(60,50,50,0.5)', U.rand(10, 18), U.rand(0.6, 1.1), { shape: 'd' });
    }
    G.decals.push({ x, y, r: R * 0.6, t: 0, dur: 4, kind: 'scorch' });
  },

  telegraph(x, y, R, dur, c, onTrigger) {
    G.tele.push({ x, y, R, t: 0, dur, c, onTrigger });
  },

  portal(x, y, sc = 1) {
    FX.add({ dur: 1.2, draw: (ctx, k) => {
      ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = Math.sin(k * Math.PI);
      ctx.translate(x, y); ctx.scale(sc, sc * 0.5);
      for (let i = 0; i < 3; i++) {
        ctx.strokeStyle = ['#c86aff', '#ff4a8a', '#6a8aff'][i];
        ctx.lineWidth = 4; ctx.shadowColor = ctx.strokeStyle; ctx.shadowBlur = 16;
        ctx.beginPath(); ctx.arc(0, 0, 50 + i * 16, k * 8 + i, k * 8 + i + 4.4); ctx.stroke();
      }
    } });
    for (let i = 0; i < 30; i++) {
      FX.part(x + U.rand(-60, 60) * sc, y + U.rand(-20, 20) * sc, 0, U.rand(-200, -60), U.pick(['#c86aff', '#ff4a8a']), U.rand(3, 6), U.rand(0.5, 1.1), { add: true });
    }
  },

  death(m) {
    const c = m.d.c;
    for (let i = 0; i < (m.d.boss ? 90 : 22); i++) {
      const a = Math.random() * Math.PI * 2, s = U.rand(40, m.d.boss ? 400 : 200);
      FX.part(m.x, m.y - m.r, Math.cos(a) * s, Math.sin(a) * s - 50, U.pick(c), U.rand(3, m.d.boss ? 12 : 7), U.rand(0.4, 1), { add: U.chance(0.5), grav: 300 });
    }
    FX.flash(m.x, m.y - m.r, m.r * 3, c[1], 0.3);
    const snap = { ...m, freeze: 0, stun: 0, hitFlash: 0, moving: false, elite: false };
    FX.add({ dur: 0.45, layer: 'ent', y: m.y, draw: (ctx, k) => {
      ctx.globalAlpha = 1 - k; ctx.translate(snap.x, snap.y); ctx.scale(1 + k * 0.3, 1 - k * 0.6);
      ctx.filter = 'brightness(2.5)'; Sprites.monster(ctx, snap, G.t); ctx.filter = 'none';
    } });
    if (m.d.boss) { G.shake = 20; FX.explosion(m.x, m.y, 200, ['#ffffff', '#ffd23a', '#ff5a2a']); }
  },

  afterimage(p) {
    const snap = { cls: p.cls, facing: p.facing, moving: true, walk: p.walk, t: G.t, atk: -1, wTier: p.equip.weapon ? p.equip.weapon.tier : 0, wRarity: 0 };
    const x = p.x, y = p.y, c = DB.CLASSES[p.cls].color;
    FX.add({ dur: 0.3, layer: 'ent', y: y - 1, draw: (ctx, k) => {
      ctx.globalAlpha = (1 - k) * 0.45; ctx.translate(x, y);
      ctx.filter = `drop-shadow(0 0 6px ${c}) brightness(1.6)`; Sprites.hero(ctx, snap); ctx.filter = 'none';
    } });
  },

  levelUp(p) {
    FX.add({ dur: 1.4, follow: p, draw: (ctx, k) => {
      ctx.globalCompositeOperation = 'lighter'; const a = Math.sin(k * Math.PI);
      ctx.globalAlpha = a; ctx.translate(p.x, p.y);
      const g = ctx.createLinearGradient(0, -260, 0, 0);
      g.addColorStop(0, 'rgba(255,220,100,0)'); g.addColorStop(1, 'rgba(255,220,100,0.7)');
      ctx.fillStyle = g; ctx.fillRect(-26, -260, 52, 260);
      ctx.strokeStyle = '#ffe680'; ctx.lineWidth = 3; ell(ctx, 0, 0, 40 + k * 30, 14 + k * 10); ctx.stroke();
    } });
    for (let i = 0; i < 50; i++) {
      FX.part(p.x + U.rand(-30, 30), p.y + U.rand(-10, 10), U.rand(-20, 20), U.rand(-320, -80), U.pick(['#ffe680', '#fff', '#ffb02a']), U.rand(2, 5), U.rand(0.8, 1.5), { add: true, drag: 0.97 });
    }
  },

  lightning(pts, c, dur = 0.3) {
    const segs = [];
    for (let i = 0; i < pts.length - 1; i++) {
      const a = pts[i], b = pts[i + 1], n = 7, line = [[a.x, a.y]];
      for (let j = 1; j < n; j++) {
        const t = j / n;
        line.push([U.lerp(a.x, b.x, t) + U.rand(-14, 14), U.lerp(a.y, b.y, t) + U.rand(-14, 14)]);
      }
      line.push([b.x, b.y]); segs.push(line);
    }
    FX.add({ dur, draw: (ctx, k) => {
      ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = 1 - k; ctx.lineJoin = 'round';
      for (const [w, col] of [[7, c], [2.5, '#ffffff']]) {
        ctx.strokeStyle = col; ctx.lineWidth = w; ctx.shadowColor = c; ctx.shadowBlur = 18;
        for (const l of segs) { ctx.beginPath(); l.forEach(([x, y], i) => i ? ctx.lineTo(x, y) : ctx.moveTo(x, y)); ctx.stroke(); }
      }
    } });
  },

  magicCircle(x, y, R, c, dur) {
    FX.add({ dur, layer: 'ground', draw: (ctx, k) => {
      const a = Math.min(1, k * 6, (1 - k) * 6);
      ctx.globalCompositeOperation = 'lighter'; ctx.globalAlpha = a * 0.85; ctx.translate(x, y); ctx.scale(1, 0.5);
      ctx.strokeStyle = c; ctx.shadowColor = c; ctx.shadowBlur = 14; ctx.lineWidth = 3;
      ctx.beginPath(); ctx.arc(0, 0, R, 0, Math.PI * 2); ctx.stroke();
      ctx.lineWidth = 1.5; ctx.beginPath(); ctx.arc(0, 0, R * 0.82, 0, Math.PI * 2); ctx.stroke();
      ctx.rotate(G.t * 0.8);
      ctx.beginPath();
      for (let i = 0; i <= 6; i++) {
        const t = i / 6 * Math.PI * 2 * 2, px = Math.cos(t) * R * 0.82, py = Math.sin(t) * R * 0.82;
        i ? ctx.lineTo(px, py) : ctx.moveTo(px, py);
      }
      ctx.stroke();
      ctx.beginPath();
      for (let i = 0; i <= 3; i++) {
        const t = i / 3 * Math.PI * 2 + Math.PI, px = Math.cos(t) * R * 0.82, py = Math.sin(t) * R * 0.82;
        i ? ctx.lineTo(px, py) : ctx.moveTo(px, py);
      }
      ctx.stroke();
      ctx.fillStyle = U.rgba(c, 0.12); ctx.beginPath(); ctx.arc(0, 0, R, 0, Math.PI * 2); ctx.fill();
      ctx.font = 'bold 16px serif'; ctx.fillStyle = c; ctx.textAlign = 'center';
      for (let i = 0; i < 12; i++) {
        const t = i / 12 * Math.PI * 2;
        ctx.save(); ctx.translate(Math.cos(t) * R * 0.91, Math.sin(t) * R * 0.91); ctx.rotate(t + Math.PI / 2);
        ctx.fillText('ᚠᚢᚦᚨᚱᚲᚷᚹᚺᚾᛁᛃ'[i], 0, 5); ctx.restore();
      }
    } });
  },

  update(dt) {
    for (const p of G.parts) {
      p.life -= dt; p.vy += p.grav * dt; p.vx *= p.drag; p.vy *= p.drag; p.x += p.vx * dt; p.y += p.vy * dt;
    }
    G.parts = G.parts.filter(p => p.life > 0);
    for (const f of G.fx) { f.t += dt; if (f.update) f.update(dt, f); }
    G.fx = G.fx.filter(f => f.t < f.dur);
    for (const t of G.texts) { t.t += dt; t.y += t.vy * dt; t.vy *= 0.95; if (t.vx) { t.x += t.vx * dt; t.vx *= 0.95; } }
    G.texts = G.texts.filter(t => t.t < t.dur);
    for (const tl of G.tele) {
      tl.t += dt;
      if (tl.t >= tl.dur && !tl.done) {
        tl.done = true;
        FX.explosion(tl.x, tl.y, tl.R, ['#ffffff', tl.c, U.shade(tl.c, -0.3)]);
        G.shake = Math.max(G.shake, 6);
        if (tl.onTrigger) tl.onTrigger(tl);
      }
    }
    G.tele = G.tele.filter(t => !t.done);
    for (const d of G.decals) d.t += dt;
    G.decals = G.decals.filter(d => d.t < d.dur);
  },

  drawFx(ctx, layer) {
    for (const f of G.fx) {
      if ((f.layer || 'top') !== layer) continue;
      ctx.save(); f.draw(ctx, Math.min(1, f.t / f.dur), f); ctx.restore();
    }
  },

  drawParts(ctx) {
    ctx.save();
    for (const p of G.parts) {
      const k = p.life / p.max;
      if (p.add) continue;
      ctx.globalAlpha = Math.min(1, k * 1.5);
      ctx.fillStyle = p.c;
      if (p.shape === 'd') { ell(ctx, p.x, p.y, p.s * (1.6 - k * 0.6), p.s * (1.6 - k * 0.6) * 0.8); ctx.fill(); }
      else if (p.shape === 'leaf') { ctx.save(); ctx.translate(p.x, p.y); ctx.rotate(p.rot + G.t * 3); ell(ctx, 0, 0, p.s, p.s * 0.45); ctx.fill(); ctx.restore(); }
      else { ell(ctx, p.x, p.y, p.s * k, p.s * k); ctx.fill(); }
    }
    ctx.globalCompositeOperation = 'lighter';
    for (const p of G.parts) {
      if (!p.add) continue;
      const k = p.life / p.max;
      ctx.globalAlpha = Math.min(1, k * 1.4);
      if (p.shape === 's') {
        ctx.strokeStyle = p.c; ctx.lineWidth = p.s * 0.8;
        ctx.beginPath(); ctx.moveTo(p.x, p.y); ctx.lineTo(p.x - p.vx * 0.04, p.y - p.vy * 0.04); ctx.stroke();
      } else {
        const s = p.s * (0.5 + k) * 2.2;
        ctx.drawImage(FX.glow(p.c), p.x - s, p.y - s, s * 2, s * 2);
      }
    }
    ctx.restore();
  },

  drawTexts(ctx) {
    ctx.save(); ctx.textAlign = 'center'; ctx.lineJoin = 'round';
    for (const t of G.texts) {
      const k = t.t / t.dur;
      let sc = 1; if (t.crit) sc = k < 0.12 ? 0.6 + k / 0.12 * 0.9 : 1.5 - Math.min(0.5, (k - 0.12) * 2);
      ctx.globalAlpha = k > 0.7 ? (1 - k) / 0.3 : 1;
      ctx.font = `900 ${Math.round(t.size * sc)}px "Be Vietnam Pro", "Segoe UI", sans-serif`;
      ctx.lineWidth = t.crit ? 5 : 3.5; ctx.strokeStyle = 'rgba(10,5,15,0.85)';
      ctx.strokeText(t.txt, t.x, t.y);
      if (t.crit) ctx.fillStyle = lg(ctx, 0, t.y - t.size, 0, t.y, ['#fff7c0', '#ffb02a', '#ff5a2a']);
      else ctx.fillStyle = t.color;
      ctx.fillText(t.txt, t.x, t.y);
    }
    ctx.restore();
  },

  drawTele(ctx) {
    ctx.save();
    for (const t of G.tele) {
      const k = t.t / t.dur;
      ctx.fillStyle = U.rgba(t.c, 0.12 + k * 0.1); ell(ctx, t.x, t.y, t.R, t.R * 0.5); ctx.fill();
      ctx.fillStyle = U.rgba(t.c, 0.35); ell(ctx, t.x, t.y, t.R * k, t.R * k * 0.5); ctx.fill();
      ctx.strokeStyle = U.rgba(t.c, 0.9); ctx.lineWidth = 2.5; ell(ctx, t.x, t.y, t.R, t.R * 0.5); ctx.stroke();
    }
    ctx.restore();
  },
};
