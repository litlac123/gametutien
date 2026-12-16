// ===== Module Lưu Trữ (Save System) =====
import { G } from '../core/state.js';

const PERSIST_KEYS = [
  'name', 'cls', 'lv', 'xp', 'gold', 'statPts', 'skillPts',
  'stats', 'skillLv', 'equip', 'inv', 'potions',
  'zone', 'maxZone', 'floors', 'maxFloors', 'autoSell',
  'kills', 'bossKills', 'playTime', 'created', 'shop', 'newbieQuest',
];

export const SaveSys = {
  _timer: null,
  saveKey: (slot) => 'htsq_slot_' + slot,

  save(slot = G.slot) {
    const p = G.player;
    if (!p || !G.running) return false;
    const data = {};
    for (const k of PERSIST_KEYS) data[k] = p[k];
    data.savedAt = Date.now();
    try {
      localStorage.setItem(this.saveKey(slot), JSON.stringify(data));
      return true;
    } catch (e) {
      console.warn('Save failed:', e);
      return false;
    }
  },

  load(slot) {
    try {
      const raw = localStorage.getItem(this.saveKey(slot));
      if (!raw) return null;
      return this.normalize(JSON.parse(raw));
    } catch (e) {
      console.warn('Load failed:', e);
      return null;
    }
  },

  normalize(data) {
    if (!data || typeof data !== 'object') return null;
    data.floors = data.floors || {};
    data.maxFloors = data.maxFloors || {};
    data.inv = Array.isArray(data.inv) ? data.inv : [];
    data.equip = data.equip || {};
    data.potions = data.potions || { hp: 3, mp: 3 };
    data.stats = data.stats || { str: 0, vit: 0, int: 0, agi: 0 };
    if (data.autoSell == null) data.autoSell = -1;
    if (data.maxZone == null || data.maxZone < 1) data.maxZone = Math.max(1, data.zone || 1);
    return data;
  },

  del(slot) {
    localStorage.removeItem(this.saveKey(slot));
  },

  exportJSON(slot = G.slot) {
    this.save(slot);
    return localStorage.getItem(this.saveKey(slot));
  },

  importJSON(slot, jsonStr) {
    const parsed = this.normalize(JSON.parse(jsonStr));
    if (!parsed || !parsed.cls || !parsed.name) throw new Error('Dữ liệu save không hợp lệ');
    localStorage.setItem(this.saveKey(slot), JSON.stringify(parsed));
    return parsed;
  },

  startAutoSave(ms = 20000) {
    this.stopAutoSave();
    this._timer = setInterval(() => this.save(), ms);
  },

  stopAutoSave() {
    if (this._timer) {
      clearInterval(this._timer);
      this._timer = null;
    }
  },
};
