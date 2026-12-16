// ===== Module Vật Phẩm, Túi Đồ, Cường Hoá & Nhặt Đồ (Inventory System) =====
import { U } from '../core/utils.js';
import { G, DB, Bus } from '../core/state.js';
import { FX } from '../graphics/fx.js';
import { AudioSys } from '../core/audio.js';
import { SaveSys } from './save.js';

const PCT_MAIN_STATS = new Set(['crit', 'speed', 'skillDmg']);

export const InventorySys = {
  maxSize() {
    return DB.itemsCfg.inventoryMax || 40;
  },

  rollRarity(mf = 0, minR = 0, bonus = 1) {
    const list = DB.RARITY
      .map((r, i) => ({ w: i === 0 ? r.w : r.w * (1 + mf / 100) * Math.pow(bonus, i), v: i }))
      .filter(o => o.v >= minR);
    return U.weighted(list);
  },

  rollSlot() {
    const list = Object.entries(DB.SLOTS).map(([k, v]) => ({ w: v.dropWeight || 1, v: k }));
    return U.weighted(list);
  },

  createItem(ilvl, cls, rarity = null, slot = null, mf = 0) {
    const cfg = DB.itemsCfg;
    ilvl = Math.max(1, Math.floor(ilvl));
    slot = slot || this.rollSlot();
    rarity = rarity == null ? this.rollRarity(mf) : rarity;
    const R = DB.RARITY[rarity];
    const tier = Math.min(cfg.tierNames.length - 1, Math.floor((ilvl - 1) / (cfg.tierLevelStep || 7)));
    const k = R.mult * U.rand(0.9, 1.12);

    // Chỉ số chính đọc từ data/items.json
    const main = {};
    const slotDef = cfg.slots[slot];
    for (const [stKey, rule] of Object.entries(slotDef.mainStats)) {
      if (rule.scaleRarity) {
        main[stKey] = ((rule.base || 0) + ilvl * (rule.perLv || 0)) * k;
      } else {
        main[stKey] = (rule.base || 0) + ilvl * (rule.perLv || 0) + rarity * (rule.perRarity || 0);
      }
    }

    // Dòng phụ đọc từ data/items.json
    const pool = Object.keys(cfg.affixes).filter(a => !(a in main) || ['atk', 'hp', 'def'].includes(a));
    const affixes = [];
    const used = new Set();
    for (let i = 0; i < R.affix && pool.length; i++) {
      let a, guard = 0;
      do { a = U.pick(pool); guard++; } while (used.has(a) && guard < 30);
      used.add(a);
      const af = cfg.affixes[a];
      const baseVal = U.rand(af.baseMin, af.baseMax) + ilvl * U.rand(af.lvMin || 0, af.lvMax || 0);
      affixes.push({ k: a, v: baseVal * (1 + rarity * 0.08) });
    }

    const base = slot === 'weapon' ? cfg.baseNames.weapon[cls] : cfg.baseNames[slot];
    let name = `${base} ${cfg.tierNames[tier]}`;
    if (rarity === 3) name = `${base} ${U.pick(cfg.epicPrefixes)}`;
    if (rarity >= 4) name = `${base} ${cfg.tierNames[tier]} · ${U.pick(cfg.legendSuffixes)}`;

    return { id: U.uid(), slot, cls, ilvl, rarity, tier, name, main, affixes, enh: 0 };
  },

  stats(item) {
    const s = {};
    const enhStep = DB.itemsCfg.enhancement.bonusPerLevel;
    const em = 1 + item.enh * enhStep;
    for (const k in item.main) {
      s[k] = (s[k] || 0) + item.main[k] * (PCT_MAIN_STATS.has(k) ? 1 : em);
    }
    for (const a of item.affixes) s[a.k] = (s[a.k] || 0) + a.v;
    return s;
  },

  power(item) {
    const s = this.stats(item);
    let p = 0;
    for (const k in s) {
      const w = DB.AFFIXES[k] ? DB.AFFIXES[k].powerWeight : 1;
      p += w * s[k];
    }
    return Math.round(p);
  },

  sellPrice(item) {
    const ec = DB.itemsCfg.economy;
    return Math.floor((ec.sellBase + item.ilvl * ec.sellPerIlvl) * Math.pow(1 + item.rarity, ec.sellRarityExp) * (1 + item.enh * ec.sellEnhMult));
  },

  buyPrice(item) {
    return this.sellPrice(item) * (DB.itemsCfg.economy.buyPriceMult || 5);
  },

  enhCost(item) {
    const e = DB.itemsCfg.enhancement;
    return Math.floor((e.costBase + item.ilvl * e.costPerIlvl) * Math.pow(item.enh + 1, e.costExp) * (1 + item.rarity * e.rarityCostMult));
  },

  enhChance(item) {
    const e = DB.itemsCfg.enhancement;
    return Math.max(e.minChance, e.baseChance - item.enh * e.chanceDropPerLv);
  },

  statLabel(k) {
    return (DB.AFFIXES[k] && DB.AFFIXES[k].name) || k;
  },

  formatAffix(k, v) {
    const af = DB.AFFIXES[k];
    if (!af) return `+${Math.round(v)}`;
    const num = af.decimals > 0 ? v.toFixed(af.decimals) : Math.round(v);
    return `+${num}${af.unit || ''}`;
  },

  formatMain(k, v) {
    if (PCT_MAIN_STATS.has(k)) return this.formatAffix(k, v);
    return `+${Math.round(v)}`;
  },

  tooltipHTML(item, compare) {
    const R = DB.RARITY[item.rarity];
    const enhStep = DB.itemsCfg.enhancement.bonusPerLevel;
    const em = 1 + item.enh * enhStep;
    let h = `<div class="tt-name" style="color:${R.color}">${item.name}${item.enh ? ` <span class="enh">+${item.enh}</span>` : ''}</div>`;
    h += `<div class="tt-sub"><span style="color:${R.color}">${R.name}</span> · ${DB.SLOTS[item.slot].name} · Cấp ${item.ilvl}</div>`;
    h += `<div class="tt-sep"></div>`;
    for (const k in item.main) {
      const v = item.main[k] * (PCT_MAIN_STATS.has(k) ? 1 : em);
      h += `<div class="tt-main">${this.formatMain(k, v)} ${this.statLabel(k)}</div>`;
    }
    if (item.affixes.length) h += `<div class="tt-sep"></div>`;
    for (const a of item.affixes) {
      h += `<div class="tt-aff">◆ ${this.formatAffix(a.k, a.v)} ${this.statLabel(a.k)}</div>`;
    }
    h += `<div class="tt-sep"></div><div class="tt-power">⚜ Lực chiến: <b>${this.power(item)}</b>`;
    if (compare && compare !== item) {
      const d = this.power(item) - this.power(compare);
      h += ` <span class="${d >= 0 ? 'up' : 'down'}">(${d >= 0 ? '▲ +' : '▼ '}${d})</span>`;
    }
    h += `</div><div class="tt-price">💰 Bán: ${U.fmt(this.sellPrice(item))}</div>`;
    return h;
  },

  // ---------- THAO TÁC TÚI ĐỒ & CƯỜNG HOÁ ----------
  equipFromInv(idx, recomputeFn) {
    const p = G.player, it = p.inv[idx];
    if (!it) return null;
    const old = p.equip[it.slot];
    p.equip[it.slot] = it;
    if (old) p.inv[idx] = old; else p.inv.splice(idx, 1);
    if (recomputeFn) recomputeFn(p);
    AudioSys.play('equip');
    SaveSys.save();
    return it;
  },

  unequip(slot, recomputeFn) {
    const p = G.player, it = p.equip[slot];
    if (!it) return false;
    if (p.inv.length >= this.maxSize()) {
      Bus.ui?.toast('Túi đồ đã đầy!');
      return false;
    }
    delete p.equip[slot];
    p.inv.push(it);
    if (recomputeFn) recomputeFn(p);
    AudioSys.play('equip');
    return true;
  },

  sellFromInv(itemId) {
    const p = G.player;
    const idx = p.inv.findIndex(x => x.id === itemId);
    if (idx < 0) return 0;
    const price = this.sellPrice(p.inv[idx]);
    p.gold += price;
    p.inv.splice(idx, 1);
    AudioSys.play('coin');
    return price;
  },

  sellAllBelow(maxRarity) {
    const p = G.player;
    let count = 0, total = 0;
    p.inv = p.inv.filter(it => {
      if (it.rarity <= maxRarity) { count++; total += this.sellPrice(it); return false; }
      return true;
    });
    if (count > 0) {
      p.gold += total;
      AudioSys.play('buy');
      SaveSys.save();
    }
    return { count, total };
  },

  sortInv() {
    G.player.inv.sort((a, b) => (b.rarity - a.rarity) || (this.power(b) - this.power(a)));
    AudioSys.play('click');
  },

  enhance(item, recomputeFn) {
    const p = G.player;
    if (!item) return { ok: false, reason: 'no_item' };
    const cost = this.enhCost(item);
    if (p.gold < cost) {
      Bus.ui?.toast('Không đủ vàng!');
      return { ok: false, reason: 'no_gold' };
    }
    p.gold -= cost;
    const success = U.chance(this.enhChance(item));
    if (success) {
      item.enh++;
      if (recomputeFn) recomputeFn(p);
      AudioSys.play('enhOk');
      Bus.ui?.toast(`✨ Cường hoá thành công: ${item.name} +${item.enh}!`);
      if (item.enh >= 10) {
        Bus.ui?.log(`🔨 Tuyệt đỉnh! <span style="color:${DB.RARITY[item.rarity].color}">[${item.name} +${item.enh}]</span> rực sáng!`);
      }
    } else {
      AudioSys.play('enhFail');
      Bus.ui?.toast('💨 Cường hoá thất bại! Trang bị vẫn an toàn.');
    }
    SaveSys.save();
    return { ok: true, success };
  },

  // ---------- VẬT PHẨM RƠI TRÊN MẶT ĐẤT ----------
  dropLoot(x, y, o) {
    const a = Math.random() * Math.PI * 2, sp = U.rand(40, 140);
    G.loot.push(Object.assign({ x, y, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp * 0.6, z: 0, vz: U.rand(180, 300), t: 0 }, o));
  },

  updateLoot(dt) {
    const p = G.player;
    for (const l of G.loot) {
      l.t += dt;
      if (l.z > 0 || l.vz > 0) {
        l.vz -= 900 * dt; l.z += l.vz * dt; l.x += l.vx * dt; l.y += l.vy * dt;
        if (l.z <= 0) { l.z = 0; l.vz = l.vz < -120 ? -l.vz * 0.35 : 0; l.vx *= 0.5; l.vy *= 0.5; }
      }
      if (p.dead || l.t < 0.45) continue;
      const d = U.dist(l, p);
      const magnet = l.kind === 'gold' ? 230 : 70;
      if (d < magnet) {
        const a = U.ang(l, p), sp = 300 + (magnet - d) * 6;
        l.x += Math.cos(a) * sp * dt; l.y += Math.sin(a) * sp * dt;
      }
      if (d < 22) this.pickLoot(l);
    }
    G.loot = G.loot.filter(l => !l.taken && l.t < 180);
  },

  pickLoot(l) {
    const p = G.player;
    if (l.kind === 'gold') {
      p.gold += l.amount;
      FX.text(p.x + U.rand(-15, 15), p.y - 60, '+' + U.fmt(l.amount) + ' 💰', '#ffd84a', 12);
      AudioSys.play('coin');
      l.taken = true;
    } else if (l.kind === 'potion') {
      p.potions[l.type] += l.amount;
      Bus.ui?.log(`Nhặt được ${l.amount} ${l.type === 'hp' ? '<span style="color:#ff6a7a">Bình Máu</span>' : '<span style="color:#6aa8ff">Bình Mana</span>'}`);
      l.taken = true;
      AudioSys.play('pick');
    } else {
      const it = l.item, R = DB.RARITY[it.rarity];
      if (it.rarity <= p.autoSell) {
        const g = this.sellPrice(it);
        p.gold += g; l.taken = true;
        FX.text(p.x, p.y - 60, `Tự bán +${U.fmt(g)}💰`, '#ffd84a', 11);
        return;
      }
      if (p.inv.length >= this.maxSize()) {
        if (!l.warned) { Bus.ui?.toast('Túi đồ đã đầy!'); l.warned = true; }
        return;
      }
      p.inv.push(it);
      l.taken = true;
      Bus.ui?.log(`Nhặt được <span style="color:${R.color}">[${it.name}]</span>`);
      if (it.rarity >= 4) {
        Bus.ui?.banner(R.name.toUpperCase() + '!', it.name, R.color);
        AudioSys.play('legend');
      } else {
        AudioSys.play('pick');
      }
      Bus.ui?.markInvNew();
    }
  },
};
