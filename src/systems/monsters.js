// ===== Module Quái Vật, Tinh Anh & Trùm Khu Vực (Monsters System — đọc từ data/monsters.json) =====
import { U } from '../core/utils.js';
import { G, DB, Bus } from '../core/state.js';
import { AudioSys } from '../core/audio.js';
import { FX } from '../graphics/fx.js';
import { InventorySys } from './inventory.js';
import { CombatSys, Proj } from './combat.js';
import { SaveSys } from './save.js';

export const MonsterSys = {
  monsterLevel() {
    const z = DB.ZONES[G.player.zone], f = G.player.floors[G.player.zone] || 0;
    if (z.safe) return U.randi(1, 3);
    const step = DB.monstersCfg.world.floorLvStep || 4;
    return z.lv + f * step + U.randi(0, 4);
  },

  spawn(type, lv, x, y, elite = false) {
    const d = DB.MONSTERS[type];
    const sc = DB.monstersCfg.scaling;
    const hpB = sc.hpFormula.base + sc.hpFormula.linear * lv + sc.hpFormula.quad * lv * lv;
    const atkB = sc.atkFormula.base + sc.atkFormula.linear * lv + sc.atkFormula.quad * lv * lv;
    const elCfg = sc.elite;
    const m = {
      type, d, lv, x, y, sx: x, sy: y, elite,
      r: d.size * (elite ? elCfg.sizeMult : 1),
      maxHp: hpB * d.hp * (elite ? elCfg.hpMult : 1),
      atk: atkB * d.atk * (elite ? elCfg.atkMult : 1),
      def: lv * sc.defPerLv * (d.boss ? 2 : 1 + (elite ? 1 : 0)),
      speed: d.speed * (elite ? elCfg.speedMult : 1) * U.rand(0.9, 1.1),
      dir: 1, seed: Math.random() * 100,
      hitFlash: 0, stun: 0, freeze: 0, atkCd: U.rand(0.5, 1.5), atkAnim: 0,
      aggro: !!d.boss, wander: null, wt: 0, moving: false,
      skillCd: 3, spawnT: 0.5,
    };
    m.hp = m.maxHp;
    G.monsters.push(m);
    return m;
  },

  spawnPack() {
    const p = G.player, z = DB.ZONES[p.zone], W = DB.WORLD_SIZE;
    if (!z.monsters || !z.monsters.length) return;
    const elChance = z.safe ? 0.02 : DB.monstersCfg.scaling.elite.chance;
    const safeR = z.safeRadius || 0;
    const cx = W / 2, cy = W / 2;
    let x, y, guard = 0;
    do {
      x = U.rand(140, W - 140); y = U.rand(140, W - 140); guard++;
    } while ((U.d2(x, y, p.x, p.y) < 520 * 520 || (safeR && U.d2(x, y, cx, cy) < (safeR + 170) * (safeR + 170))) && guard < 40);
    if (safeR && U.d2(x, y, cx, cy) < (safeR + 140) * (safeR + 140)) return;
    const n = U.randi(2, 4), type = U.pick(z.monsters);
    for (let i = 0; i < n; i++) {
      const mx = U.clamp(x + U.rand(-70, 70), 120, W - 120);
      const my = U.clamp(y + U.rand(-70, 70), 120, W - 120);
      if (safeR && U.d2(mx, my, cx, cy) < (safeR + 120) * (safeR + 120)) continue;
      const elite = U.chance(elChance);
      this.spawn(U.chance(0.7) ? type : U.pick(z.monsters), this.monsterLevel(), mx, my, elite);
    }
  },

  summonBoss() {
    const p = G.player, z = DB.ZONES[p.zone], W = DB.WORLD_SIZE, wCfg = DB.monstersCfg.world;
    if (G.boss || z.safe || !z.boss) return;
    const a = Math.random() * Math.PI * 2;
    const x = U.clamp(p.x + Math.cos(a) * 320, 150, W - 150);
    const y = U.clamp(p.y + Math.sin(a) * 320, 150, W - 150);
    const f = p.floors[p.zone] || 0;
    const bossLv = z.lv + f * (wCfg.floorLvStep || 4) + (wCfg.bossLvOffset || 5);
    const b = this.spawn(z.boss, bossLv, x, y, false);
    G.boss = b; G.zoneKills = 0;
    FX.portal(x, y);
    Bus.ui?.banner('⚠ ' + b.d.name.toUpperCase(), 'Trùm khu vực đã xuất hiện!', '#ff4a4a');
    G.shake = 14; AudioSys.play('boss');
  },

  update(m, dt) {
    const p = G.player, d = m.d, W = DB.WORLD_SIZE;
    m.hitFlash -= dt; m.atkAnim -= dt; m.atkCd -= dt; m.spawnT -= dt;
    if (m.kx) {
      m.x += m.kx * dt; m.y += m.ky * dt;
      m.kx *= 0.86; m.ky *= 0.86;
      if (Math.abs(m.kx) < 5) m.kx = m.ky = 0;
    }
    if (m.freeze > 0) { m.freeze -= dt; m.moving = false; return; }
    if (m.stun > 0) { m.stun -= dt; m.moving = false; return; }

    const z = DB.ZONES[p.zone], safeR = z.safeRadius || 0, cx = W / 2, cy = W / 2;
    const playerInSafe = safeR > 0 && U.d2(p.x, p.y, cx, cy) < safeR * safeR;
    const dist = U.dist(m, p);
    if (!m.aggro && !playerInSafe && dist < (d.ranged ? 400 : 340) && !p.dead) m.aggro = true;
    if (m.aggro && (dist > 1000 || p.dead || playerInSafe) && !d.boss) m.aggro = false;

    let vx = 0, vy = 0;
    if (m.aggro && !p.dead) {
      const a = U.ang(m, p);
      m.dir = Math.cos(a) >= 0 ? 1 : -1;
      if (d.ranged && !d.boss) {
        if (dist > 300) { vx = Math.cos(a); vy = Math.sin(a); }
        else if (dist < 170) { vx = -Math.cos(a) * 0.6; vy = -Math.sin(a) * 0.6; }
        if (dist < 420 && m.atkCd <= 0) {
          m.atkCd = U.rand(1.7, 2.4); m.atkAnim = 0.35;
          Proj.enemy(m, a, d.ranged.speed, m.atk);
        }
      } else {
        const reach = m.r + p.r + 10;
        if (dist > reach) { vx = Math.cos(a); vy = Math.sin(a); }
        else if (m.atkCd <= 0) {
          m.atkCd = d.boss ? 1.1 : 1.25; m.atkAnim = 0.35;
          G.timers.push({ t: 0.2, fn: () => {
            if (!m.dead && m.freeze <= 0 && m.stun <= 0 && U.dist(m, p) < reach + 22) {
              CombatSys.hurtPlayer(m.atk, m.lv);
              FX.hit(p.x, p.y - 20, '#ff4a4a', 6);
            }
          } });
        }
        if (d.boss && d.ranged && dist > 200 && m.atkCd <= 0) {
          m.atkCd = 1.6; m.atkAnim = 0.35;
          Proj.enemy(m, a, d.ranged.speed, m.atk * 0.8);
        }
      }
      if (d.boss) {
        m.skillCd -= dt;
        if (m.skillCd <= 0) this.bossSkill(m);
      }
    } else {
      m.wt -= dt;
      if (m.wt <= 0) {
        m.wt = U.rand(2, 5);
        m.wander = U.chance(0.6) ? { x: m.sx + U.rand(-160, 160), y: m.sy + U.rand(-160, 160) } : null;
      }
      if (m.wander) {
        const dx = m.wander.x - m.x, dy = m.wander.y - m.y, l = Math.hypot(dx, dy);
        if (l > 8) { vx = dx / l * 0.4; vy = dy / l * 0.4; m.dir = dx >= 0 ? 1 : -1; }
      }
    }
    m.moving = !!(vx || vy);
    let nx = U.clamp(m.x + vx * m.speed * dt, 30, W - 30);
    let ny = U.clamp(m.y + vy * m.speed * dt, 40, W - 30);
    // Không cho quái vật đi vào trong khu nội thành an toàn của Làng Kiếm Hiệp
    if (safeR > 0) {
      const dc = Math.hypot(nx - cx, ny - cy);
      if (dc < safeR + 25) {
        const ang = Math.atan2(ny - cy, nx - cx);
        nx = cx + Math.cos(ang) * (safeR + 25);
        ny = cy + Math.sin(ang) * (safeR + 25);
        m.aggro = false;
      }
    }
    m.x = nx; m.y = ny;
  },

  separateAll() {
    const ms = G.monsters;
    for (let i = 0; i < ms.length; i++) {
      const a = ms[i]; if (a.dead) continue;
      for (let j = i + 1; j < ms.length; j++) {
        const b = ms[j]; if (b.dead) continue;
        const dx = b.x - a.x, dy = b.y - a.y, rr2 = (a.r + b.r) * 0.85, d2 = dx * dx + dy * dy;
        if (d2 < rr2 * rr2 && d2 > 0.01) {
          const d = Math.sqrt(d2), push = (rr2 - d) * 0.5, nx = dx / d, ny = dy / d;
          a.x -= nx * push; a.y -= ny * push; b.x += nx * push; b.y += ny * push;
        }
      }
    }
  },

  bossSkill(m) {
    const p = G.player;
    m.skillCd = U.rand(3.2, 4.8);
    const skill = U.pick(['slam', 'nova', 'summon', 'barrage', 'slam']);
    const col = m.d.ranged ? m.d.ranged.color : '#ff3a3a';
    if (skill === 'slam') {
      const n = U.randi(3, 5);
      for (let i = 0; i < n; i++) {
        const x = p.x + (i ? U.rand(-170, 170) : 0), y = p.y + (i ? U.rand(-170, 170) : 0);
        const dmg = m.atk * 2, lv = m.lv;
        FX.telegraph(x, y, 105, 1.15 + i * 0.12, col, (tl) => {
          const pl = G.player;
          if (!pl.dead && U.d2(pl.x, pl.y, tl.x, tl.y) < tl.R * tl.R) CombatSys.hurtPlayer(dmg, lv);
        });
      }
    } else if (skill === 'nova') {
      for (let w = 0; w < 2; w++) {
        G.timers.push({ t: w * 0.45, fn: () => {
          if (m.dead) return;
          for (let i = 0; i < 18; i++) Proj.enemy(m, i / 18 * Math.PI * 2 + w * 0.17, 240, m.atk * 0.9);
          FX.ring(m.x, m.y - m.r, 10, 140, col, 0.4, 6);
        } });
      }
    } else if (skill === 'summon') {
      const z = DB.ZONES[p.zone];
      for (let i = 0; i < 4; i++) {
        const mm = this.spawn(U.pick(z.monsters), Math.max(1, m.lv - 3), m.x + U.rand(-120, 120), m.y + U.rand(-120, 120));
        mm.aggro = true; FX.portal(mm.x, mm.y, 0.6);
      }
      Bus.ui?.toast(m.d.name + ' triệu hồi thuộc hạ!');
    } else {
      for (let w = 0; w < 3; w++) {
        G.timers.push({ t: w * 0.3, fn: () => {
          if (m.dead) return;
          const a = U.ang(m, p);
          for (let i = -2; i <= 2; i++) Proj.enemy(m, a + i * 0.16, 330, m.atk * 0.75);
        } });
      }
    }
  },

  kill(m) {
    m.dead = true;
    const p = G.player, d = m.d;
    const sc = DB.monstersCfg.scaling, wCfg = DB.monstersCfg.world;
    FX.death(m);

    // Kinh nghiệm theo data/monsters.json
    const xf = sc.xpFormula;
    const pen = Math.max(xf.minPenaltyMult, 1 - Math.max(0, p.lv - m.lv - xf.overlevelGrace) * xf.overlevelPenalty);
    const xp = (xf.base + m.lv * xf.perLv) * d.xp * (m.elite ? sc.elite.xpMult : 1) * pen * (1 + (p.floors[p.zone] || 0) * wCfg.floorXpBonus);
    CombatSys.gainXp(xp);
    FX.text(m.x, m.y - m.r * 2 - 28, '+' + U.fmt(xp) + ' XP', '#b48aff', 12);

    // Vàng rơi
    const gf = 1 + p.st.goldFind / 100, gForm = sc.goldFormula, dr = sc.drops;
    if (U.chance(d.boss || m.elite ? 1 : dr.goldChance)) {
      const g = (gForm.base + m.lv * gForm.perLv) * U.rand(0.7, 1.3) * gf * (d.boss ? gForm.bossMult : m.elite ? gForm.eliteMult : 1);
      const pieces = d.boss ? 14 : m.elite ? 4 : 1;
      for (let i = 0; i < pieces; i++) {
        InventorySys.dropLoot(m.x, m.y, { kind: 'gold', amount: Math.max(1, Math.floor(g / pieces)) });
      }
    }

    // Vật phẩm & Bình thuốc rơi
    const mf = p.st.magicFind;
    if (d.boss) {
      for (let i = 0; i < dr.bossItemCount; i++) {
        InventorySys.dropLoot(m.x, m.y, { kind: 'item', item: InventorySys.createItem(m.lv, p.cls, InventorySys.rollRarity(mf, dr.bossMinRarity, 2.2)) });
      }
      InventorySys.dropLoot(m.x, m.y, { kind: 'potion', type: 'hp', amount: 3 });
    } else if (U.chance(m.elite ? sc.elite.dropChance : dr.normalItemChance)) {
      InventorySys.dropLoot(m.x, m.y, { kind: 'item', item: InventorySys.createItem(m.lv, p.cls, InventorySys.rollRarity(mf, m.elite ? 1 : 0, m.elite ? 1.6 : 1)) });
    } else if (U.chance(dr.potionChance)) {
      InventorySys.dropLoot(m.x, m.y, { kind: 'potion', type: U.chance(0.6) ? 'hp' : 'mp', amount: 1 });
    }

    p.kills++;
    if (DB.ZONES[p.zone].safe) {
      // Đếm tiến độ nhiệm vụ tân thủ của Chủ Quán Trà
      if (p.newbieQuest && !p.newbieQuest.done) {
        p.newbieQuest.count = Math.min(p.newbieQuest.goal, p.newbieQuest.count + 1);
        if (p.newbieQuest.count >= p.newbieQuest.goal) {
          p.newbieQuest.done = true;
          Bus.ui?.toast('🍵 Hoàn thành nhiệm vụ Tân Thủ! Về gặp Chủ Quán Trà nhận thưởng!');
        }
      }
      return;
    }
    if (d.boss) {
      G.boss = null; p.bossKills++;
      const zi = p.zone;
      p.maxFloors[zi] = Math.max(p.maxFloors[zi] || 0, (p.floors[zi] || 0) + 1);
      let msg = `Tầng ${(p.maxFloors[zi] || 0) + 1} của khu vực đã mở khoá`;
      if (zi + 1 < DB.ZONES.length && p.maxZone < zi + 1) {
        p.maxZone = zi + 1;
        msg = `Đã mở khoá: ${DB.ZONES[zi + 1].name}!`;
      }
      Bus.ui?.banner('CHIẾN THẮNG!', msg, '#ffd76a');
      G.shake = 18; AudioSys.play('victory');
      Bus.ui?.log(`🏆 Đã tiêu diệt <b style="color:#ff6a6a">${d.name}</b>. ${msg}`);
      SaveSys.save();
    } else if (!G.boss) {
      G.zoneKills++;
      if (G.zoneKills >= DB.BOSS_KILLS && G.auto) this.summonBoss();
    }
  },
};
