// ===== Module Cửa Hàng & Bảo Rương (Shop System) =====
import { U } from '../core/utils.js';
import { G, DB, Bus } from '../core/state.js';
import { AudioSys } from '../core/audio.js';
import { InventorySys } from './inventory.js';
import { SaveSys } from './save.js';

export const ShopSys = {
  cfg() {
    return DB.itemsCfg.economy;
  },

  refreshIntervalMs() {
    return (this.cfg().shop.refreshMinutes || 5) * 60 * 1000;
  },

  ensure() {
    const p = G.player;
    if (!p.shop || !p.shop.items || Date.now() > p.shop.next) this.restock();
  },

  restock() {
    const p = G.player;
    const count = this.cfg().shop.slotCount || 8;
    const items = [];
    for (let i = 0; i < count; i++) {
      items.push(InventorySys.createItem(p.lv + U.randi(0, 2), p.cls, InventorySys.rollRarity(0, 1, 1.7)));
    }
    p.shop = { items, next: Date.now() + this.refreshIntervalMs() };
  },

  potionPrice(type) {
    const lv = G.player.lv, pt = this.cfg().potions;
    return type === 'hp' ? pt.hpBasePrice + lv * pt.hpLvPrice : pt.mpBasePrice + lv * pt.mpLvPrice;
  },

  chestPrice() {
    const sh = this.cfg().shop;
    return sh.chestBasePrice + G.player.lv * sh.chestLvPrice;
  },

  refreshPrice() {
    const sh = this.cfg().shop;
    return sh.refreshBasePrice + G.player.lv * sh.refreshLvPrice;
  },

  buyPotion(type, count) {
    const p = G.player, cost = this.potionPrice(type) * count;
    if (p.gold < cost) return false;
    p.gold -= cost;
    p.potions[type] += count;
    AudioSys.play('buy');
    return true;
  },

  buyItem(idx) {
    const p = G.player, it = p.shop && p.shop.items[idx];
    if (!it) return false;
    const price = InventorySys.buyPrice(it);
    if (p.gold < price) { Bus.ui?.toast('Không đủ vàng!'); return false; }
    if (p.inv.length >= InventorySys.maxSize()) { Bus.ui?.toast('Túi đồ đã đầy!'); return false; }
    p.gold -= price;
    p.inv.push(it);
    p.shop.items[idx] = null;
    AudioSys.play('buy');
    Bus.ui?.markInvNew();
    Bus.ui?.toast(`Đã mua ${it.name}!`);
    SaveSys.save();
    return true;
  },

  refresh() {
    const p = G.player, cost = this.refreshPrice();
    if (p.gold < cost) return false;
    p.gold -= cost;
    this.restock();
    AudioSys.play('buy');
    return true;
  },

  openChest(count) {
    const p = G.player, cost = this.chestPrice() * count;
    if (p.gold < cost) { Bus.ui?.toast('Không đủ vàng!'); return null; }
    if (p.inv.length + count > InventorySys.maxSize()) {
      Bus.ui?.toast(`Cần trống ít nhất ${count} ô trong túi đồ!`);
      return null;
    }
    p.gold -= cost;
    const sh = this.cfg().shop;
    const drops = [];
    let hasLegend = false;
    for (let i = 0; i < count; i++) {
      const r = InventorySys.rollRarity(p.st.magicFind + sh.chestMagicFindBonus, 1, sh.chestRarityBonus);
      const it = InventorySys.createItem(p.lv + 1, p.cls, r);
      p.inv.push(it);
      drops.push(it);
      if (r >= 4) {
        hasLegend = true;
        Bus.ui?.log(`🎁 Bảo Rương nổ lớn: <span style="color:${DB.RARITY[r].color}">[${it.name}]</span>!`);
      }
    }
    AudioSys.play(hasLegend ? 'legend' : 'enhOk');
    Bus.ui?.markInvNew();
    SaveSys.save();
    return drops;
  },
};
