// ===== Hệ thống Âm thanh Tổng hợp (WebAudio Synthesizer) =====
export const AudioSys = {
  ctx: null, on: true, last: {}, master: null,

  init() {
    if (this.ctx) return;
    try {
      const AC = window.AudioContext || window.webkitAudioContext;
      this.ctx = new AC();
      this.master = this.ctx.createGain();
      this.master.gain.value = 0.22;
      this.master.connect(this.ctx.destination);
    } catch (_) {
      this.ctx = null;
    }
  },

  tone(f0, f1, dur, type = 'sine', vol = 0.5, delay = 0) {
    const c = this.ctx, t = c.currentTime + delay;
    const o = c.createOscillator(), g = c.createGain();
    o.type = type;
    o.frequency.setValueAtTime(f0, t);
    o.frequency.exponentialRampToValueAtTime(Math.max(20, f1), t + dur);
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    o.connect(g); g.connect(this.master); o.start(t); o.stop(t + dur + 0.02);
  },

  noise(dur, vol = 0.4, freq = 1200, q = 1, delay = 0, type = 'lowpass') {
    const c = this.ctx, t = c.currentTime + delay;
    const len = Math.floor(c.sampleRate * dur);
    const buf = c.createBuffer(1, len, c.sampleRate), d = buf.getChannelData(0);
    for (let i = 0; i < len; i++) d[i] = (Math.random() * 2 - 1) * (1 - i / len);
    const s = c.createBufferSource(); s.buffer = buf;
    const f = c.createBiquadFilter(); f.type = type; f.frequency.value = freq; f.Q.value = q;
    const g = c.createGain();
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.001, t + dur);
    s.connect(f); f.connect(g); g.connect(this.master); s.start(t);
  },

  play(name) {
    if (!this.on || !this.ctx) return;
    const now = performance.now();
    const gap = { coin: 40, slash: 60, zap: 60, bow: 50, boom: 70, rain: 120, pick: 60 }[name] || 30;
    if (this.last[name] && now - this.last[name] < gap) return;
    this.last[name] = now;
    switch (name) {
      case 'slash': this.noise(0.12, 0.25, 3000, 0.8, 0, 'bandpass'); break;
      case 'zap': this.tone(900, 300, 0.12, 'sawtooth', 0.12); break;
      case 'bow': this.tone(500, 180, 0.09, 'triangle', 0.25); this.noise(0.06, 0.12, 4000, 1, 0, 'highpass'); break;
      case 'boom': this.noise(0.45, 0.5, 600, 0.7); this.tone(120, 40, 0.4, 'sine', 0.5); break;
      case 'fire': this.noise(0.3, 0.3, 1200, 1); this.tone(300, 120, 0.25, 'sawtooth', 0.08); break;
      case 'thunder': this.noise(0.4, 0.45, 2500, 0.5, 0, 'highpass'); this.tone(1400, 200, 0.2, 'square', 0.08); break;
      case 'ice': this.tone(1800, 600, 0.35, 'sine', 0.2); this.noise(0.3, 0.2, 5000, 1, 0, 'highpass'); break;
      case 'whoosh': this.noise(0.25, 0.3, 900, 2, 0, 'bandpass'); break;
      case 'roar': this.tone(160, 70, 0.6, 'sawtooth', 0.25); this.noise(0.5, 0.25, 500, 1); break;
      case 'pierce': this.tone(1200, 200, 0.25, 'sawtooth', 0.15); this.noise(0.2, 0.2, 3000, 1, 0, 'highpass'); break;
      case 'rain': this.noise(0.12, 0.12, 5000, 1, 0, 'highpass'); break;
      case 'ult': this.tone(200, 800, 0.5, 'sawtooth', 0.12); this.tone(400, 1600, 0.6, 'sine', 0.15, 0.05); break;
      case 'coin': this.tone(1300 + Math.random() * 200, 1800, 0.08, 'square', 0.06); break;
      case 'pick': this.tone(600, 900, 0.1, 'triangle', 0.2); break;
      case 'potion': this.tone(400, 900, 0.2, 'sine', 0.25); break;
      case 'level': [523, 659, 784, 1047].forEach((f, i) => this.tone(f, f, 0.25, 'triangle', 0.25, i * 0.09)); break;
      case 'legend': [784, 988, 1175, 1568].forEach((f, i) => this.tone(f, f * 1.01, 0.35, 'sine', 0.22, i * 0.08)); break;
      case 'boss': this.tone(110, 55, 1.2, 'sawtooth', 0.3); this.tone(165, 80, 1.2, 'sawtooth', 0.2); break;
      case 'victory': [523, 659, 784, 1047, 1319].forEach((f, i) => this.tone(f, f, 0.4, 'triangle', 0.25, i * 0.12)); break;
      case 'die': this.tone(400, 60, 1.0, 'sawtooth', 0.25); break;
      case 'buy': this.tone(880, 1320, 0.12, 'square', 0.1); this.tone(1320, 1760, 0.12, 'square', 0.1, 0.08); break;
      case 'click': this.tone(700, 600, 0.05, 'triangle', 0.15); break;
      case 'enhOk': [660, 880, 1320].forEach((f, i) => this.tone(f, f, 0.2, 'triangle', 0.25, i * 0.07)); break;
      case 'enhFail': this.tone(300, 80, 0.5, 'sawtooth', 0.2); break;
      case 'equip': this.noise(0.1, 0.25, 2000, 1, 0, 'bandpass'); this.tone(300, 500, 0.1, 'triangle', 0.15); break;
    }
  },
};
