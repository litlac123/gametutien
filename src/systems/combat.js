// ===== Module Chiến Đấu, Chỉ Số Nhân Vật, Đạn & Auto-AI (Combat System) =====
import { U } from '../core/utils.js';
import { G, DB, Bus } from '../core/state.js';
import { AudioSys } from '../core/audio.js';
import { FX } from '../graphics/fx.js';
import { InventorySys } from './inventory.js';
import { SkillSys } from './skills.js';
import { MonsterSys } from './monsters.js';
import { SaveSys } from './save.js';

export const CombatSys = {
  newPlayer(name, cls) {
    const start = DB.classesCfg.startingResources;
    return {
      name, cls, lv: 1, xp: 0,
      gold: start.gold ?? 120,
      statPts: 0, skillPts: 1,
      stats: { str: 0, vit: 0, int: 0, agi: 0 },
      skillLv: Object.fromEntries(DB.CLASSES[cls].skills.map((s, i) => [s, i === 0 ? 1 : 0])),
      equip: { weapon: InventorySys.createItem(1, cls, 0, 'weapon') },
      inv: [],
      potions: { hp: start.potions.hp ?? 6, mp: start.potions.mp ?? 4 },
      zone: 0, maxZone: 1, floors: {}, maxFloors: {},
      autoSell: -1, kills: 0, bossKills: 0, playTime: 0, created: Date.now(),
    };
  },

  initRuntime(p) {
    const W = DB.WORLD_SIZE;
    Object.assign(p, {
      x: W / 2, y: W / 2, r: 16, cd: {}, atkTimer: 0, facing: 0, moving: false, walk: 0, atkAnim: -1,
      buffs: [], dash: null, invul: 0, focus: 0, focusBonus: 0, potCd: 0, hurt: 0, dead: false, deadTimer: 0,
    });
    this.computeStats(p);
    p.hp = p.st.maxHp; p.mp = p.st.maxMp;
  },

  computeStats(p) {
    const C = DB.CLASSES[p.cls], caps = DB.classesCfg.caps, alloc = DB.STAT_INFO;
    const L = p.lv - 1, b = C.base, g = C.grow, S = p.stats;
    const s = {
      maxHp: b.hp + g.hp * L,
      maxMp: b.mp + g.mp * L,
      atk: b.atk + g.atk * L,
      def: b.def + g.def * L,
      crit: b.crit, critDmg: b.critDmg,
      aspd: 0, speed: 0, lifesteal: 0, cdr: 0, skillDmg: 0, goldFind: 0, magicFind: 0,
      hpRegen: b.hpRegen + L * (g.hpRegen ?? 0.35),
      mpRegen: b.mpRegen + L * (g.mpRegen ?? 0.15),
    };

    // Điểm tiềm năng từ data/classes.json
    for (const [statKey, pts] of Object.entries(S)) {
      const rule = alloc[statKey];
      if (!rule || !pts) continue;
      for (const [k, bonus] of Object.entries(rule)) {
        if (typeof bonus === 'number') s[k] = (s[k] || 0) + pts * bonus;
      }
    }

    // Cộng trang bị
    for (const slot in p.equip) {
      const it = p.equip[slot]; if (!it) continue;
      const is = InventorySys.stats(it);
      for (const a in is) {
        const key = a === 'hp' ? 'maxHp' : a === 'mp' ? 'maxMp' : a;
        s[key] = (s[key] || 0) + is[a];
      }
    }

    s.crit = Math.min(caps.crit, s.crit);
    s.cdr = Math.min(caps.cdr, s.cdr);
    s.lifesteal = Math.min(caps.lifesteal, s.lifesteal);
    s.attackRate = b.aspd * (1 + s.aspd / 100);
    s.moveSpeed = Math.min(b.speed * caps.moveSpeedMult, b.speed * (1 + s.speed / 100));
    s.range = b.range;
    s.power = Math.round(
      s.atk * 3 * (1 + s.crit / 100 * (s.critDmg / 100 - 1)) * (s.attackRate / b.aspd) +
      s.maxHp * 0.35 + s.def * 2.2 + s.skillDmg * 3
    );
    p.st = s;
    if (p.hp != null) { p.hp = Math.min(p.hp, s.maxHp); p.mp = Math.min(p.mp, s.maxMp); }
    return s;
  },

  buffMult(p, k) {
    let m = 1;
    for (const b of p.buffs) m += b[k] || 0;
    return m;
  },

  addStat(k, n) {
    const p = G.player;
    const add = Math.min(n, p.statPts);
    if (add <= 0) return false;
    p.stats[k] += add;
    p.statPts -= add;
    const oldMaxHp = p.st.maxHp, oldMaxMp = p.st.maxMp;
    this.computeStats(p);
    p.hp += Math.max(0, p.st.maxHp - oldMaxHp);
    p.mp += Math.max(0, p.st.maxMp - oldMaxMp);
    AudioSys.play('click');
    return true;
  },

  resetStats() {
    const p = G.player;
    const cost = Math.max(100, p.lv * 40);
    if (p.gold < cost) { Bus.ui?.toast('Không đủ vàng để tẩy điểm!'); return false; }
    const total = p.stats.str + p.stats.vit + p.stats.int + p.stats.agi;
    if (!total) return false;
    p.gold -= cost;
    p.statPts += total;
    p.stats = { str: 0, vit: 0, int: 0, agi: 0 };
    this.computeStats(p);
    AudioSys.play('potion');
    Bus.ui?.toast('Đã hoàn trả toàn bộ điểm tiềm năng!');
    return true;
  },

  gainXp(amount) {
    const p = G.player, lc = DB.classesCfg.levelCurve;
    p.xp += amount;
    let up = false;
    while (p.xp >= DB.xpNeed(p.lv)) {
      p.xp -= DB.xpNeed(p.lv);
      p.lv++;
      p.statPts += lc.statPointsPerLv;
      p.skillPts += lc.skillPointsPerLv;
      up = true;
      for (const id of DB.CLASSES[p.cls].skills) {
        if (DB.SKILLS[id].unlock === p.lv) {
          Bus.ui?.log(`🔓 Mở khoá kỹ năng mới: <b style="color:#ffd76a">${DB.SKILLS[id].name}</b> (nhấn K)`);
        }
      }
    }
    if (up) {
      this.computeStats(p);
      p.hp = p.st.maxHp; p.mp = p.st.maxMp;
      FX.levelUp(p);
      Bus.ui?.banner('LÊN CẤP ' + p.lv, `Nhận ${lc.statPointsPerLv} điểm tiềm năng & ${lc.skillPointsPerLv} điểm kỹ năng`, '#ffd76a');
      AudioSys.play('level');
      Bus.ui?.log(`⭐ Chúc mừng! Bạn đã đạt <b>cấp ${p.lv}</b>`);
      SaveSys.save();
    }
  },

  hurtPlayer(dmg, srcLv) {
    const p = G.player;
    if (p.dead || p.invul > 0) return;
    const def = p.st.def * this.buffMult(p, 'def');
    const maxDr = DB.classesCfg.caps.maxDamageReduction || 0.75;
    const dr = Math.min(maxDr, def / (def + 40 + 8 * srcLv));
    const fin = Math.max(1, dmg * (1 - dr) * U.rand(0.9, 1.1));
    p.hp -= fin; p.hurt = 0.15;
    FX.text(p.x + U.rand(-10, 10), p.y - 50, '-' + U.fmt(fin), '#ff5a5a', 15);
    if (fin > p.st.maxHp * 0.08) G.shake = Math.max(G.shake, 4);
    if (p.hp <= 0) this.die();
  },

  die() {
    const p = G.player;
    p.hp = 0; p.dead = true; p.deadTimer = 4; p.dash = null;
    const lost = Math.floor(p.gold * 0.1);
    p.gold -= lost;
    FX.burst(p.x, p.y - 20, DB.CLASSES[p.cls].color, 40, 260);
    Bus.ui?.death(lost);
    AudioSys.play('die');
  },

  respawn() {
    const p = G.player, W = DB.WORLD_SIZE;
    p.dead = false; p.hp = p.st.maxHp; p.mp = p.st.maxMp;
    p.x = W / 2; p.y = W / 2; p.invul = 2;
    for (const m of G.monsters) {
      if (U.dist(m, p) < 450 && !m.d.boss) {
        m.x += (m.x - p.x) * 1.2; m.y += (m.y - p.y) * 1.2; m.aggro = false;
      }
    }
    Bus.ui?.hideDeath();
  },

  usePotion(type) {
    const p = G.player, ptCfg = DB.itemsCfg.economy.potions;
    if (p.dead || p.potCd > 0) return;
    if (p.potions[type] <= 0) {
      Bus.ui?.toast(type === 'hp' ? 'Hết bình máu! Mua thêm ở Cửa hàng (B)' : 'Hết bình mana!');
      return;
    }
    if (type === 'hp' && p.hp >= p.st.maxHp) return;
    if (type === 'mp' && p.mp >= p.st.maxMp) return;
    p.potions[type]--;
    p.potCd = ptCfg.cooldown || 0.8;
    if (type === 'hp') {
      const h = p.st.maxHp * (ptCfg.hpHealPct || 0.4);
      p.hp = Math.min(p.st.maxHp, p.hp + h);
      FX.text(p.x, p.y - 55, '+' + U.fmt(h), '#5aff7a', 16);
      FX.burst(p.x, p.y - 20, '#ff5a6a', 16, 90, -60);
    } else {
      const h = p.st.maxMp * (ptCfg.mpHealPct || 0.5);
      p.mp = Math.min(p.st.maxMp, p.mp + h);
      FX.text(p.x, p.y - 55, '+' + U.fmt(h), '#6ab4ff', 16);
      FX.burst(p.x, p.y - 20, '#5a9aff', 16, 90, -60);
    }
    AudioSys.play('potion');
  },

  hitMonster(m, mult, o = {}) {
    if (m.dead) return 0;
    const p = G.player, st = p.st;
    let dmg = st.atk * mult * U.rand(0.92, 1.08) * this.buffMult(p, 'atk');
    if (o.skill) dmg *= 1 + st.skillDmg / 100;
    const crit = o.crit || U.chance(st.crit / 100);
    if (crit) dmg *= st.critDmg / 100;
    if (o.bonus) dmg *= 1 + o.bonus;
    dmg *= 1 - m.def / (m.def + 150 + p.lv * 10);
    m.hp -= dmg; m.hitFlash = 0.1; m.aggro = true;
    if (o.knock && !m.d.boss) {
      const a = Math.atan2(m.y - o.knock.y, m.x - o.knock.x);
      m.kx = Math.cos(a) * o.knock.f; m.ky = Math.sin(a) * o.knock.f;
    }
    if (o.stun) m.stun = Math.max(m.stun, o.stun * (m.d.boss ? 0.3 : 1));
    if (o.freeze) m.freeze = Math.max(m.freeze, o.freeze * (m.d.boss ? 0.35 : 1));
    FX.dmgText(m.x + U.rand(-12, 12), m.y - m.r * 2 - 10, dmg, crit, o.color);
    FX.hit(m.x, m.y - m.r, o.color || (crit ? '#ffe14a' : '#ffffff'), crit ? 10 : 5);
    if (st.lifesteal > 0) p.hp = Math.min(st.maxHp, p.hp + dmg * st.lifesteal / 100 * (o.skill ? 0.5 : 1));
    if (crit && dmg > m.maxHp * 0.2) G.shake = Math.max(G.shake, 3);
    if (m.hp <= 0) MonsterSys.kill(m);
    return dmg;
  },

  aoe(x, y, R, mult, o = {}) {
    let n = 0;
    for (const m of G.monsters) {
      if (!m.dead && U.d2(x, y, m.x, m.y) < (R + m.r) * (R + m.r)) {
        this.hitMonster(m, mult, o);
        n++;
      }
    }
    return n;
  },

  muzzlePos(p, ang) {
    const C = DB.CLASSES[p.cls];
    if (C.spriteSheet && C.spriteSheet.muzzle) {
      const cfg = C.spriteSheet;
      const dh = cfg.drawHeight || 86;
      const dw = dh * (cfg.frameW / cfg.frameH);
      const fl = Math.cos(ang) < 0 ? -1 : 1;
      return {
        x: p.x + fl * dw * cfg.muzzle.x,
        y: p.y + 4 - dh * cfg.muzzle.y,
      };
    }
    return {
      x: p.x + Math.cos(ang) * 18,
      y: p.y - 22,
    };
  },

  basicAttack(p, dt) {
    p.atkTimer -= dt;
    if (p.atkAnim >= 0) { p.atkAnim += dt / 0.25; if (p.atkAnim >= 1) p.atkAnim = -1; }
    if (p.atkTimer > 0 || p.dash || p.dead) return;
    const range = p.st.range;
    let best = null, bd = Infinity;
    for (const m of G.monsters) {
      if (m.dead || m.spawnT > 0) continue;
      const d = U.dist(p, m) - m.r;
      if (d < range && d < bd) { bd = d; best = m; }
    }
    if (!best) return;
    p.atkTimer = 1 / p.st.attackRate; p.atkAnim = 0;
    const a = U.ang(p, best); p.facing = a;
    const crit = p.focus > 0;
    const bonus = p.focus > 0 ? p.focusBonus : 0;
    if (p.focus > 0) p.focus--;

    const C = DB.CLASSES[p.cls];
    if (C.attack === 'melee') {
      FX.slash(p.x, p.y - 18, a, range + 10, C.accent);
      for (const m of G.monsters) {
        if (m.dead) continue;
        if (U.dist(p, m) - m.r < range + 10 && Math.abs(U.angDiff(a, U.ang(p, m))) < 1.1) {
          this.hitMonster(m, 1, { crit, bonus, knock: { x: p.x, y: p.y, f: 60 } });
        }
      }
      AudioSys.play('slash');
    } else if (C.attack === 'bolt') {
      Proj.player(p.x + Math.cos(a) * 20, p.y - 24 + Math.sin(a) * 10, a, 620, { kind: 'bolt', mult: 1, r: 8, color: '#8fd8ff', crit, bonus, target: best });
      AudioSys.play('zap');
    } else {
      const mz = this.muzzlePos(p, a);
      const shotAng = Math.atan2((best.y - best.r) - mz.y, best.x - mz.x);
      Proj.player(mz.x, mz.y, shotAng, 860, { kind: 'arrow', mult: 1, r: 6, color: '#fff3c0', crit, bonus });
      AudioSys.play('bow');
    }
  },

  updatePlayer(p, dt) {
    if (p.dead) {
      p.deadTimer -= dt;
      Bus.ui?.deathTick(p.deadTimer);
      if (p.deadTimer <= 0) this.respawn();
      return;
    }
    const st = p.st, W = DB.WORLD_SIZE;
    for (const k in p.cd) if (p.cd[k] > 0) p.cd[k] -= dt;
    p.potCd -= dt; p.invul -= dt; p.hurt -= dt;
    p.hp = Math.min(st.maxHp, p.hp + st.hpRegen * dt);
    p.mp = Math.min(st.maxMp, p.mp + st.mpRegen * dt);
    p.buffs = p.buffs.filter(b => (b.t -= dt) > 0);

    let mx = 0, my = 0;
    const K = G.keys;
    if (K['w'] || K['arrowup']) my -= 1;
    if (K['s'] || K['arrowdown']) my += 1;
    if (K['a'] || K['arrowleft']) mx -= 1;
    if (K['d'] || K['arrowright']) mx += 1;
    if (G.mouse.down && !mx && !my) {
      const dx = G.mouse.wx - p.x, dy = G.mouse.wy - p.y;
      if (dx * dx + dy * dy > 400) { mx = dx; my = dy; }
    }
    if (!mx && !my && G.auto) {
      const v = AutoAI.update(p, dt);
      mx = v.x; my = v.y;
    }

    if (p.dash) {
      const d = p.dash; d.t -= dt;
      p.x += d.vx * dt; p.y += d.vy * dt;
      if (Math.random() < 0.6) FX.afterimage(p);
      if (d.mult) {
        for (const m of G.monsters) {
          if (!m.dead && !d.hit.has(m) && U.dist(p, m) < m.r + 40) {
            d.hit.add(m);
            this.hitMonster(m, d.mult, { skill: true, stun: d.stun, knock: { x: p.x, y: p.y, f: 260 } });
          }
        }
      }
      if (d.t <= 0) p.dash = null;
      p.moving = true; p.walk += dt * 14;
    } else if (mx || my) {
      const l = Math.hypot(mx, my); mx /= l; my /= l;
      p.x += mx * st.moveSpeed * dt; p.y += my * st.moveSpeed * dt;
      p.moving = true; p.walk += dt * 11;
      if (p.atkAnim < 0) p.facing = Math.atan2(my, mx);
      if (Math.random() < dt * 8) FX.dust(p.x, p.y);
    } else {
      p.moving = false;
    }
    p.x = U.clamp(p.x, 40, W - 40);
    p.y = U.clamp(p.y, 60, W - 30);
    this.basicAttack(p, dt);
  },
};

// ---------- ĐẠN BAY ----------
export const Proj = {
  player(x, y, a, speed, o) {
    G.projs.push(Object.assign({ x, y, vx: Math.cos(a) * speed, vy: Math.sin(a) * speed, a, life: 0.9, from: 'p', hit: new Set(), pierce: 0 }, o));
  },

  enemy(m, a, speed, dmg) {
    const col = m.d.ranged ? m.d.ranged.color : '#ff5a5a';
    G.projs.push({
      x: m.x + Math.cos(a) * m.r, y: m.y - m.r * 1.1,
      vx: Math.cos(a) * speed, vy: Math.sin(a) * speed,
      a, life: 2.6, from: 'e', r: m.d.boss ? 11 : 7, color: col, dmg, lv: m.lv, kind: 'orb',
    });
  },

  update(dt) {
    const p = G.player, W = DB.WORLD_SIZE;
    for (const b of G.projs) {
      b.life -= dt;
      if (b.kind === 'bolt' && b.target && !b.target.dead) {
        const ta = Math.atan2(b.target.y - b.target.r - b.y, b.target.x - b.x), sp = Math.hypot(b.vx, b.vy);
        b.a += U.clamp(U.angDiff(b.a, ta), -6 * dt, 6 * dt);
        b.vx = Math.cos(b.a) * sp; b.vy = Math.sin(b.a) * sp;
      }
      b.x += b.vx * dt; b.y += b.vy * dt;

      if (b.kind === 'fireball') FX.part(b.x, b.y, U.rand(-30, 30), U.rand(-30, 30), U.pick(['#ffdd55', '#ff7a1a', '#ff3a0a']), U.rand(4, 9), 0.45, { add: true, grav: -40 });
      else if (b.kind === 'bolt' || b.kind === 'orb') { if (Math.random() < 0.7) FX.part(b.x, b.y, 0, 0, b.color, b.r * 0.7, 0.25, { add: true }); }
      else if (b.kind === 'parrow') FX.part(b.x, b.y, U.rand(-20, 20), U.rand(-20, 20), '#fff3a0', U.rand(3, 7), 0.4, { add: true });

      if (b.from === 'p') {
        for (const m of G.monsters) {
          if (m.dead || b.hit.has(m)) continue;
          if (U.d2(b.x, b.y, m.x, m.y - m.r) < (m.r + b.r) * (m.r + b.r)) {
            b.hit.add(m);
            if (b.kind === 'fireball') { this.explode(b); b.life = 0; break; }
            CombatSys.hitMonster(m, b.mult, {
              crit: b.crit, bonus: b.bonus, skill: b.skill,
              knock: b.knock ? { x: b.x - b.vx, y: b.y - b.vy, f: b.knock } : null,
              color: b.dcolor,
            });
            if (b.pierce-- <= 0) { b.life = 0; break; }
          }
        }
        if (b.life <= 0 && b.kind === 'fireball' && !b.exploded) this.explode(b);
      } else if (!p.dead && U.d2(b.x, b.y, p.x, p.y - 20) < (b.r + p.r) * (b.r + p.r)) {
        CombatSys.hurtPlayer(b.dmg, b.lv);
        FX.hit(b.x, b.y, b.color, 8);
        b.life = 0;
      }
      if (b.x < 0 || b.y < 0 || b.x > W || b.y > W) b.life = 0;
    }
    G.projs = G.projs.filter(b => b.life > 0);
  },

  explode(b) {
    b.exploded = true;
    const R = b.explodeR || 100;
    FX.explosion(b.x, b.y, R, ['#fff3a0', '#ffb02a', '#ff4a10']);
    CombatSys.aoe(b.x, b.y + 15, R, b.mult, { skill: true, knock: { x: b.x, y: b.y, f: 160 }, color: '#ffb02a' });
    G.shake = Math.max(G.shake, 4); AudioSys.play('boom');
  },
};

// ---------- AI TỰ ĐỘNG CÀY CUỐC ----------
export const AutoAI = {
  wanderT: 0, wp: null,
  update(p, dt) {
    const v = { x: 0, y: 0 }, W = DB.WORLD_SIZE, z = DB.ZONES[p.zone];
    const inTownSafe = z?.safe && z.safeRadius && U.d2(p.x, p.y, W / 2, W / 2) < z.safeRadius * z.safeRadius;
    if (p.dead || inTownSafe) return v;
    if (p.hp < p.st.maxHp * 0.45) CombatSys.usePotion('hp');
    if (p.mp < p.st.maxMp * 0.2) CombatSys.usePotion('mp');
    if (G.zoneKills >= DB.BOSS_KILLS && !G.boss) MonsterSys.summonBoss();

    let target = null, td = Infinity, near = 0;
    for (const m of G.monsters) {
      if (m.dead) continue;
      const d = U.dist(p, m) - (m.d.boss ? 400 : 0);
      if (d < td) { td = d; target = m; }
      if (U.dist(p, m) < 260) near++;
    }

    const maxInv = InventorySys.maxSize();
    let lootT = null, ld = 380;
    for (const l of G.loot) {
      if (l.kind !== 'gold' && !(l.kind === 'item' && p.inv.length >= maxInv && l.item.rarity > p.autoSell)) {
        const d = U.dist(p, l);
        if (d < ld) { ld = d; lootT = l; }
      }
    }

    const tdReal = target ? U.dist(p, target) : Infinity;
    if (lootT && tdReal > 200) { v.x = lootT.x - p.x; v.y = lootT.y - p.y; return v; }

    if (target) {
      const isMelee = DB.CLASSES[p.cls].attack === 'melee';
      const want = isMelee ? target.r + 40 : Math.min(p.st.range * 0.75, 300);
      if (tdReal > want) { v.x = target.x - p.x; v.y = target.y - p.y; }
      else if (!isMelee && tdReal < 110 && p.hp < p.st.maxHp * 0.7) { v.x = p.x - target.x; v.y = p.y - target.y; }

      const aim = { x: target.x, y: target.y - target.r, ang: U.ang(p, target), target };
      const ids = DB.CLASSES[p.cls].skills;
      for (let i = 0; i < 4; i++) {
        if (!SkillSys.canCast(i)) continue;
        const id = ids[i];
        let ok = false;
        switch (id) {
          case 'whirlwind': ok = tdReal < 140; break;
          case 'charge': ok = tdReal > 120 && tdReal < 320; break;
          case 'warcry': ok = near >= 3 || target.d.boss || p.hp < p.st.maxHp * 0.5; break;
          case 'frostnova': ok = tdReal < 180 && (near >= 2 || target.d.boss); break;
          case 'roll': ok = tdReal < 100; break;
          case 'swordrain': case 'meteor': case 'arrowrain': ok = tdReal < 420 && (near >= 3 || target.d.boss || target.elite); break;
          default: ok = tdReal < 440;
        }
        if (ok) { SkillSys.cast(i, aim); break; }
      }
      return v;
    }

    this.wanderT -= dt;
    if (!this.wp || this.wanderT <= 0 || U.dist(p, this.wp) < 30) {
      this.wanderT = 5;
      this.wp = { x: U.rand(300, W - 300), y: U.rand(300, W - 300) };
    }
    v.x = this.wp.x - p.x; v.y = this.wp.y - p.y;
    return v;
  },
};
