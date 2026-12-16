// ===== Trạng thái Runtime (G) & Bộ nạp dữ liệu JSON (DB) =====
export const G = {
  t: 0, dt: 0, cam: { x: 0, y: 0 }, shake: 0, zoom: 1, dpr: 1,
  player: null, monsters: [], projs: [], fx: [], parts: [], texts: [],
  loot: [], tele: [], decals: [], timers: [],
  decos: [], flats: [], lights: [], groundPat: null,
  villageTiles: [], interactables: [],
  zoneKills: 0, boss: null,
  keys: {}, mouse: { x: 0, y: 0, wx: 0, wy: 0, down: false, lastMove: 0 },
  running: false, paused: false, auto: false, slot: 0, frame: 0,
};

// Cơ sở dữ liệu cân bằng game nạp từ thư mục /data/*.json
export const DB = {
  loaded: false,
  classesCfg: null,
  skillsCfg: null,
  monstersCfg: null,
  itemsCfg: null,

  // Các bảng truy cập nhanh sau khi nạp JSON
  CLASSES: {},
  STAT_INFO: {},
  SKILLS: {},
  SKILL_MAX: 10,
  MONSTERS: {},
  ZONES: [],
  WORLD_SIZE: 2600,
  BOSS_KILLS: 60,
  RARITY: [],
  SLOTS: {},
  SLOT_ORDER: [],
  TIER_NAMES: [],
  TIER_COLORS: [],
  AFFIXES: {},

  async loadAll(baseUrl = './data') {
    const opts = { cache: 'no-store' };
    const [classesCfg, skillsCfg, monstersCfg, itemsCfg] = await Promise.all([
      fetch(`${baseUrl}/classes.json`, opts).then(r => { if (!r.ok) throw new Error('classes.json: ' + r.status); return r.json(); }),
      fetch(`${baseUrl}/skills.json`, opts).then(r => { if (!r.ok) throw new Error('skills.json: ' + r.status); return r.json(); }),
      fetch(`${baseUrl}/monsters.json`, opts).then(r => { if (!r.ok) throw new Error('monsters.json: ' + r.status); return r.json(); }),
      fetch(`${baseUrl}/items.json`, opts).then(r => { if (!r.ok) throw new Error('items.json: ' + r.status); return r.json(); }),
    ]);
    this.apply({ classesCfg, skillsCfg, monstersCfg, itemsCfg });
    return this;
  },

  apply({ classesCfg, skillsCfg, monstersCfg, itemsCfg }) {
    this.classesCfg = classesCfg;
    this.skillsCfg = skillsCfg;
    this.monstersCfg = monstersCfg;
    this.itemsCfg = itemsCfg;

    this.CLASSES = classesCfg.classes;
    this.STAT_INFO = classesCfg.statAllocation;

    this.SKILLS = skillsCfg.skills;
    this.SKILL_MAX = skillsCfg.maxLevel;

    this.MONSTERS = monstersCfg.monsters;
    this.ZONES = monstersCfg.zones;
    this.WORLD_SIZE = monstersCfg.world.size;
    this.BOSS_KILLS = monstersCfg.world.bossKillsRequired;

    this.RARITY = itemsCfg.rarities;
    this.SLOTS = itemsCfg.slots;
    this.SLOT_ORDER = itemsCfg.slotOrder;
    this.TIER_NAMES = itemsCfg.tierNames;
    this.TIER_COLORS = itemsCfg.tierColors;
    this.AFFIXES = itemsCfg.affixes;
    this.loaded = true;
  },

  xpNeed(lv) {
    const c = this.classesCfg.levelCurve;
    return Math.floor(c.factor * Math.pow(lv, c.exponent) + c.base);
  },

  skillMult(id, lv) {
    const sk = this.SKILLS[id];
    const g = this.skillsCfg.multGrowthPerLevel;
    return sk.mult * (1 + g * (Math.max(1, lv) - 1));
  },

  skillCooldown(id, lv, cdrPct = 0) {
    const sk = this.SKILLS[id];
    const step = this.skillsCfg.cdrPerLevel;
    return sk.cd * (1 - cdrPct / 100) * (1 - (Math.max(1, lv) - 1) * step);
  },

  skillDesc(id, lv) {
    const sk = this.SKILLS[id];
    const effLv = Math.max(1, lv);
    const p = sk.params || {};
    const multPct = Math.round(this.skillMult(id, effLv) * 100);
    const vars = {
      ...p,
      lv: effLv,
      mult: multPct,
      heal: (p.healBasePct || 0) + effLv * (p.healPerLvPct || 0),
      atkBonus: (p.atkBasePct || 0) + effLv * (p.atkPerLvPct || 0),
      targets: (p.baseTargets || 0) + Math.floor(effLv / 3) * (p.targetsPer3Lv || 0),
      freeze: ((p.freezeBase || 0) + effLv * (p.freezePerLv || 0)).toFixed(1),
      arrows: (p.baseArrows || 0) + Math.floor(effLv / 3) * (p.arrowsPer3Lv || 0),
      focusBonus: (p.bonusBasePct || 0) + effLv * (p.bonusPerLvPct || 0),
    };
    return sk.descTemplate.replace(/\{(\w+)\}/g, (_, k) => (vars[k] !== undefined ? vars[k] : ''));
  },
};

// Bus gọi ngược sang UI/Game để tránh phụ thuộc vòng tròn giữa các module
export const Bus = {
  ui: null,
  game: null,
};
