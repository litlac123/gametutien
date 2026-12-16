// ===== Module Kỹ Năng (Skills System — đọc thông số từ data/skills.json) =====
import { U, ell, lg, rg } from '../core/utils.js';
import { G, DB, Bus } from '../core/state.js';
import { AudioSys } from '../core/audio.js';
import { FX } from '../graphics/fx.js';
import { CombatSys, Proj } from './combat.js';
import { SaveSys } from './save.js';

function clampAim(p, aim, maxR) {
  const d = Math.hypot(aim.x - p.x, aim.y - p.y);
  if (d <= maxR) return { x: aim.x, y: aim.y };
  return { x: p.x + (aim.x - p.x) / d * maxR, y: p.y + (aim.y - p.y) / d * maxR };
}

export const SkillSys = {
  canCast(slotIdx) {
    const p = G.player, id = DB.CLASSES[p.cls].skills[slotIdx], lv = p.skillLv[id];
    if (!lv || p.dead) return false;
    return (p.cd[id] || 0) <= 0 && p.mp >= DB.SKILLS[id].mp;
  },

  cast(slotIdx, aim) {
    const p = G.player, id = DB.CLASSES[p.cls].skills[slotIdx], sk = DB.SKILLS[id], lv = p.skillLv[id];
    if (!lv) {
      Bus.ui?.toast(p.lv < sk.unlock ? `Cần đạt cấp ${sk.unlock}` : 'Chưa học kỹ năng này (nhấn K)');
      return false;
    }
    if ((p.cd[id] || 0) > 0 || p.dead) return false;
    if (p.mp < sk.mp) { Bus.ui?.toast('Không đủ mana!'); return false; }
    aim = aim || Bus.game.aim();
    p.mp -= sk.mp;
    p.cd[id] = DB.skillCooldown(id, lv, p.st.cdr);
    p.facing = aim.ang;
    this.effects[id](p, aim, lv, DB.skillMult(id, lv), sk.params || {});
    Bus.ui?.skillFlash(slotIdx);
    return true;
  },

  upgrade(id) {
    const p = G.player, sk = DB.SKILLS[id], lv = p.skillLv[id] || 0;
    if (!sk || p.skillPts <= 0 || p.lv < sk.unlock || lv >= DB.SKILL_MAX) return false;
    p.skillPts--;
    p.skillLv[id] = lv + 1;
    AudioSys.play('enhOk');
    SaveSys.save();
    return true;
  },

  effects: {
    // ---------------- CHIẾN BINH ----------------
    whirlwind(p, aim, lv, mult, prm) {
      const R = prm.radius || 150;
      FX.add({ dur: 0.5, follow: p, draw: (ctx, k) => {
        ctx.globalCompositeOperation = 'lighter'; ctx.translate(p.x, p.y - 14); ctx.scale(1, 0.6);
        for (let i = 0; i < 3; i++) {
          const a0 = k * Math.PI * 5 + i * 2.09;
          const g = ctx.createRadialGradient(0, 0, R * 0.2, 0, 0, R);
          g.addColorStop(0, 'rgba(255,120,80,0)');
          g.addColorStop(0.75, `rgba(255,140,90,${0.5 * (1 - k)})`);
          g.addColorStop(0.97, `rgba(255,255,255,${1 - k})`);
          g.addColorStop(1, 'rgba(255,255,255,0)');
          ctx.fillStyle = g;
          ctx.beginPath(); ctx.arc(0, 0, R, a0, a0 + 1.6); ctx.arc(0, 0, R * 0.3, a0 + 1.6, a0, true); ctx.fill();
        }
      } });
      for (let i = 0; i < 30; i++) {
        const a = Math.random() * Math.PI * 2;
        FX.part(p.x + Math.cos(a) * R * 0.8, p.y + Math.sin(a) * R * 0.45, -Math.sin(a) * 300, Math.cos(a) * 160, U.pick(['#ffb08a', '#fff', '#ff6a3a']), U.rand(2, 5), 0.4, { add: true, shape: 's' });
      }
      CombatSys.aoe(p.x, p.y, R, mult, { skill: true, knock: { x: p.x, y: p.y, f: prm.knockback || 280 } });
      G.timers.push({ t: 0.25, fn: () => CombatSys.aoe(p.x, p.y, R, mult * (prm.secondHitRatio || 0.5), { skill: true }) });
      G.shake = Math.max(G.shake, 5); AudioSys.play('whoosh');
    },

    charge(p, aim, lv, mult, prm) {
      const a = aim.ang, sp = prm.speed || 1250, dist = prm.distance || 300, stun = prm.stun || 1.2;
      p.dash = { vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, t: dist / sp, hit: new Set(), mult, stun };
      p.invul = dist / sp + 0.1;
      FX.ring(p.x, p.y, 10, 70, '#ffd257', 0.3, 5);
      G.timers.push({ t: dist / sp, fn: () => {
        const endR = prm.endAoeRadius || 90;
        FX.explosion(p.x, p.y, endR - 10, ['#fff7c0', '#ffd257', '#ff9a2a']);
        CombatSys.aoe(p.x, p.y, endR, mult * (prm.endAoeRatio || 0.6), { skill: true, stun: 1 });
        G.shake = 7;
      } });
      AudioSys.play('whoosh');
    },

    warcry(p, aim, lv, _mult, prm) {
      const healPct = ((prm.healBasePct || 15) + lv * (prm.healPerLvPct || 2)) / 100;
      const atkPct = ((prm.atkBasePct || 35) + lv * (prm.atkPerLvPct || 5)) / 100;
      const defPct = (prm.defPct || 30) / 100;
      const dur = prm.duration || 8;
      const R = prm.radius || 260;
      const heal = p.st.maxHp * healPct;
      p.hp = Math.min(p.st.maxHp, p.hp + heal);
      FX.text(p.x, p.y - 60, '+' + U.fmt(heal), '#5aff7a', 18);
      p.buffs = p.buffs.filter(b => b.id !== 'warcry');
      p.buffs.push({ id: 'warcry', name: 'Chiến Hống', icon: '🦁', t: dur, dur, atk: atkPct, def: defPct, aura: '#ffcc33' });
      for (let i = 0; i < 3; i++) G.timers.push({ t: i * 0.12, fn: () => FX.ring(p.x, p.y, 20, R, '#ffd257', 0.6, 8) });
      FX.flash(p.x, p.y - 20, 200, '#ffcc33', 0.5);
      for (const m of G.monsters) if (!m.dead && U.dist(p, m) < R && !m.d.boss) m.stun = Math.max(m.stun, prm.stun || 0.8);
      G.shake = 8; AudioSys.play('roar');
    },

    swordrain(p, aim, lv, mult, prm) {
      const c = clampAim(p, aim, prm.range || 380), R = prm.areaRadius || 210;
      const count = prm.count || 14, hitR = prm.hitRadius || 95, iv = prm.interval || 0.17;
      FX.magicCircle(c.x, c.y, R, '#8fe0ff', count * iv + 0.8);
      for (let i = 0; i < count; i++) {
        G.timers.push({ t: 0.35 + i * iv, fn: () => {
          const a = Math.random() * Math.PI * 2, d = Math.sqrt(Math.random()) * R * 0.85;
          const x = c.x + Math.cos(a) * d, y = c.y + Math.sin(a) * d * 0.6;
          SkillSys._fallingSword(x, y, () => {
            FX.explosion(x, y, hitR - 5, ['#ffffff', '#8fe0ff', '#3a7aff']);
            CombatSys.aoe(x, y, hitR, mult, { skill: true, knock: { x, y, f: 120 }, color: '#bff0ff' });
            G.shake = Math.max(G.shake, 5); AudioSys.play('boom');
          });
        } });
      }
      Bus.ui?.ultFlash('#8fe0ff'); AudioSys.play('ult');
    },

    // ---------------- PHÁP SƯ ----------------
    fireball(p, aim, lv, mult, prm) {
      const a = Math.atan2(aim.y - (p.y - 24), aim.x - p.x);
      Proj.player(p.x + Math.cos(a) * 22, p.y - 24, a, prm.speed || 560, {
        kind: 'fireball', mult, r: 15, explodeR: prm.explodeRadius || 100, color: '#ff8a2a', skill: true, life: 1.0,
      });
      FX.flash(p.x + Math.cos(a) * 25, p.y - 24, 50, '#ff8a2a', 0.2);
      AudioSys.play('fire');
    },

    chain(p, aim, lv, mult, prm) {
      const n = (prm.baseTargets || 5) + Math.floor(lv / 3) * (prm.targetsPer3Lv || 1);
      const jumpR = prm.jumpRange || 280;
      let cur = null, bd = Infinity;
      for (const m of G.monsters) {
        if (m.dead) continue;
        const d = U.d2(m.x, m.y, aim.x, aim.y);
        if (d < bd && U.dist(p, m) < 500) { bd = d; cur = m; }
      }
      if (!cur) { FX.lightning([{ x: p.x, y: p.y - 30 }, { x: aim.x, y: aim.y }], '#8ab4ff'); return; }
      const pts = [{ x: p.x + Math.cos(p.facing) * 30, y: p.y - 30 }];
      const hit = new Set();
      for (let i = 0; i < n && cur; i++) {
        hit.add(cur); pts.push({ x: cur.x, y: cur.y - cur.r });
        const target = cur, delay = i * 0.06;
        G.timers.push({ t: delay, fn: () => {
          CombatSys.hitMonster(target, mult, { skill: true, stun: prm.stun || 0.3, color: '#bcd4ff' });
          FX.flash(target.x, target.y - target.r, 60, '#8ab4ff', 0.25);
        } });
        let next = null, nd = jumpR * jumpR;
        for (const m of G.monsters) {
          if (m.dead || hit.has(m)) continue;
          const d = U.d2(m.x, m.y, cur.x, cur.y);
          if (d < nd) { nd = d; next = m; }
        }
        cur = next;
      }
      FX.lightning(pts, '#8ab4ff', 0.35);
      G.timers.push({ t: 0.08, fn: () => FX.lightning(pts, '#c0a0ff', 0.25) });
      G.shake = Math.max(G.shake, 3); AudioSys.play('thunder');
    },

    frostnova(p, aim, lv, mult, prm) {
      const R = prm.radius || 230, fr = (prm.freezeBase || 2.2) + lv * (prm.freezePerLv || 0.1);
      FX.ring(p.x, p.y, 20, R, '#bff4ff', 0.5, 10);
      FX.ring(p.x, p.y, 10, R * 0.8, '#ffffff', 0.4, 4);
      FX.flash(p.x, p.y - 10, R * 1.2, '#7fd8ff', 0.4);
      for (let i = 0; i < 40; i++) {
        const a = Math.random() * Math.PI * 2, s = U.rand(200, 520);
        FX.part(p.x, p.y - 10, Math.cos(a) * s, Math.sin(a) * s * 0.55, U.pick(['#ffffff', '#bff4ff', '#7fd8ff']), U.rand(2, 5), 0.5, { add: true, shape: 's' });
      }
      CombatSys.aoe(p.x, p.y, R, mult, { skill: true, freeze: fr, color: '#bff4ff' });
      G.decals.push({ x: p.x, y: p.y, r: R * 0.9, t: 0, dur: fr + 0.5, kind: 'frost' });
      G.shake = Math.max(G.shake, 4); AudioSys.play('ice');
    },

    meteor(p, aim, lv, mult, prm) {
      const c = clampAim(p, aim, prm.range || 420), R = prm.areaRadius || 210;
      const count = prm.count || 14, hitR = prm.hitRadius || 100, iv = prm.interval || 0.19;
      FX.magicCircle(c.x, c.y, R, '#ff7a3a', count * iv + 0.8);
      for (let i = 0; i < count; i++) {
        G.timers.push({ t: 0.3 + i * iv, fn: () => {
          const a = Math.random() * Math.PI * 2, d = Math.sqrt(Math.random()) * R * 0.85;
          const x = c.x + Math.cos(a) * d, y = c.y + Math.sin(a) * d * 0.6;
          const dur = 0.55;
          FX.add({ dur, layer: 'ground', draw: (ctx, k) => {
            ctx.fillStyle = `rgba(255,90,20,${0.15 + k * 0.3})`;
            ell(ctx, x, y, 70 * k + 10, (70 * k + 10) * 0.5); ctx.fill();
          } });
          FX.add({ dur, layer: 'ent', y: y + 2, draw: (ctx, k) => {
            const sx = x - 260 * (1 - k), sy = y - 520 * (1 - k);
            ctx.globalCompositeOperation = 'lighter';
            const g = ctx.createLinearGradient(sx - 100, sy - 200, sx, sy);
            g.addColorStop(0, 'rgba(255,80,20,0)'); g.addColorStop(1, 'rgba(255,200,80,0.8)');
            ctx.strokeStyle = g; ctx.lineWidth = 22; ctx.lineCap = 'round';
            ctx.beginPath(); ctx.moveTo(sx - 110, sy - 220); ctx.lineTo(sx, sy); ctx.stroke();
            ctx.drawImage(FX.glow('#ff7a2a'), sx - 50, sy - 50, 100, 100);
            ctx.globalCompositeOperation = 'source-over';
            ctx.fillStyle = rg(ctx, sx - 4, sy - 4, 2, 18, ['#fff3a0', '#ff8a2a', '#5a1a0a']);
            ell(ctx, sx, sy, 16, 16); ctx.fill();
          } });
          G.timers.push({ t: dur, fn: () => {
            FX.explosion(x, y, hitR - 5, ['#fff3a0', '#ffb02a', '#ff3a0a']);
            CombatSys.aoe(x, y, hitR, mult, { skill: true, knock: { x, y, f: 150 }, color: '#ffb02a' });
            G.shake = Math.max(G.shake, 7); AudioSys.play('boom');
          } });
        } });
      }
      Bus.ui?.ultFlash('#ff7a3a'); AudioSys.play('ult');
    },

    // ---------------- XẠ THỦ ----------------
    multishot(p, aim, lv, mult, prm) {
      const n = (prm.baseArrows || 7) + Math.floor(lv / 3) * (prm.arrowsPer3Lv || 1);
      const spread = prm.spread || 0.95;
      p.atkAnim = 0;
      const mz = CombatSys.muzzlePos(p, aim.ang);
      const baseAng = Math.atan2(aim.y - mz.y, aim.x - mz.x);
      for (let i = 0; i < n; i++) {
        const a = baseAng - spread / 2 + spread * i / (n - 1);
        Proj.player(mz.x, mz.y, a, prm.speed || 900, {
          kind: 'arrow', mult, r: 7, color: '#c8ffa0', skill: true, pierce: prm.pierce ?? 1, glow: '#9dff8a',
        });
      }
      FX.flash(mz.x, mz.y, 70, '#9dff8a', 0.25);
      AudioSys.play('bow');
    },

    roll(p, aim, lv, _mult, prm) {
      const a = aim.ang + Math.PI, sp = prm.speed || 1100, dist = prm.distance || 250;
      p.dash = { vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, t: dist / sp, hit: new Set() };
      p.invul = prm.invul || 0.5;
      p.focus = prm.critShots || 3;
      p.focusBonus = ((prm.bonusBasePct || 50) + lv * (prm.bonusPerLvPct || 10)) / 100;
      for (let i = 0; i < 20; i++) {
        FX.part(p.x + U.rand(-10, 10), p.y - U.rand(0, 30), U.rand(-60, 60), U.rand(-60, 0), '#d6fff2', U.rand(3, 6), 0.5, { add: true });
      }
      FX.ring(p.x, p.y, 10, 80, '#7affd8', 0.35, 4);
      const dur = prm.duration || 6;
      p.buffs = p.buffs.filter(b => b.id !== 'focus');
      p.buffs.push({ id: 'focus', name: 'Tập Trung', icon: '🎯', t: dur, dur, aura: '#7affd8' });
      AudioSys.play('whoosh');
    },

    pierce(p, aim, lv, mult, prm) {
      p.atkAnim = 0;
      const mz = CombatSys.muzzlePos(p, aim.ang);
      const a = Math.atan2(aim.y - mz.y, aim.x - mz.x);
      Proj.player(mz.x, mz.y, a, prm.speed || 1000, {
        kind: 'parrow', mult, r: prm.radius || 22, color: '#fff07a', skill: true, pierce: 999, knock: prm.knockback || 220, life: 0.9, dcolor: '#fff07a',
      });
      FX.flash(mz.x, mz.y, 120, '#fff07a', 0.3);
      FX.ring(mz.x, mz.y, 5, 60, '#fff07a', 0.3, 5);
      G.shake = Math.max(G.shake, 4); AudioSys.play('pierce');
    },

    arrowrain(p, aim, lv, mult, prm) {
      const c = clampAim(p, aim, prm.range || 420), R = prm.areaRadius || 210;
      const dur = prm.duration || 3.5, ticks = prm.ticks || 14;
      FX.magicCircle(c.x, c.y, R, '#b8ff8a', dur + 0.3);
      for (let i = 0; i < ticks; i++) {
        G.timers.push({ t: 0.2 + i * (dur / ticks), fn: () => {
          CombatSys.aoe(c.x, c.y, R, mult, { skill: true, color: '#d8ffb0' });
          for (let j = 0; j < 12; j++) {
            const a = Math.random() * Math.PI * 2, d = Math.sqrt(Math.random()) * R;
            const x = c.x + Math.cos(a) * d, y = c.y + Math.sin(a) * d * 0.55;
            FX.add({ dur: 0.22, layer: 'ent', y, draw: (ctx, k) => {
              ctx.globalCompositeOperation = 'lighter'; ctx.strokeStyle = '#e8ffc8'; ctx.lineWidth = 2; ctx.shadowColor = '#b8ff8a'; ctx.shadowBlur = 8;
              const yy = y - 300 * (1 - k);
              ctx.beginPath(); ctx.moveTo(x + 30 * (1 - k) + 8, yy - 40); ctx.lineTo(x + 30 * (1 - k), yy); ctx.stroke();
            } });
            G.timers.push({ t: 0.22, fn: () => FX.part(x, y, U.rand(-40, 40), U.rand(-80, -20), '#b8ff8a', 3, 0.3, { add: true, grav: 300 }) });
          }
          AudioSys.play('rain');
        } });
      }
      Bus.ui?.ultFlash('#b8ff8a'); AudioSys.play('ult');
    },
  },

  _fallingSword(x, y, onHit) {
    const dur = 0.32;
    FX.add({ dur, layer: 'ent', y: y + 1, draw: (ctx, k) => {
      const yy = y - 420 * (1 - k * k);
      ctx.globalCompositeOperation = 'lighter';
      ctx.translate(x, yy); ctx.rotate(Math.PI / 2);
      ctx.shadowColor = '#8fe0ff'; ctx.shadowBlur = 25;
      ctx.fillStyle = lg(ctx, -60, 0, 10, 0, ['rgba(143,224,255,0)', 'rgba(200,240,255,0.9)']); ctx.fillRect(-140, -4, 140, 8);
      ctx.fillStyle = lg(ctx, 0, -7, 0, 7, ['#ffffff', '#9fe8ff', '#3a6aff']);
      ctx.beginPath(); ctx.moveTo(-50, -7); ctx.lineTo(10, -6); ctx.lineTo(22, 0); ctx.lineTo(10, 6); ctx.lineTo(-50, 7); ctx.fill();
      ctx.fillStyle = '#ffd76a'; ctx.fillRect(-56, -14, 7, 28); ctx.fillRect(-72, -3, 16, 6);
    } });
    G.timers.push({ t: dur, fn: () => {
      onHit();
      FX.add({ dur: 1.4, layer: 'ent', y, draw: (ctx, k) => {
        ctx.globalAlpha = k > 0.7 ? (1 - k) / 0.3 : 1; ctx.translate(x, y); ctx.rotate(Math.PI / 2);
        ctx.globalCompositeOperation = 'lighter'; ctx.shadowColor = '#8fe0ff'; ctx.shadowBlur = 14;
        ctx.fillStyle = lg(ctx, 0, -7, 0, 7, ['#ffffff', '#9fe8ff', '#3a6aff']);
        ctx.beginPath(); ctx.moveTo(-50, -7); ctx.lineTo(-6, -6); ctx.lineTo(-6, 6); ctx.lineTo(-50, 7); ctx.fill();
        ctx.fillStyle = '#ffd76a'; ctx.fillRect(-56, -14, 7, 28); ctx.fillRect(-72, -3, 16, 6);
      } });
    } });
  },
};
