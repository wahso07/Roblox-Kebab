/**
 * Original synthesized audio (Web Audio API) — no external sound files.
 * Subtle UI feedback, machine ticks and a low industrial ambience.
 */
export type Sfx = 'click' | 'error' | 'event' | 'complete' | 'levelup' | 'hit' | 'heal' | 'miss' | 'win' | 'throw' | 'shake' | 'caught' | 'break' | 'evolve' | 'coin';

class AudioEngine {
  private ctx: AudioContext | null = null;
  private master: GainNode | null = null;
  private ambientGain: GainNode | null = null;
  private noise: AudioBuffer | null = null;
  sfxOn = true;
  ambientOn = true;

  /** Must be called from a user gesture (browser autoplay rules). */
  unlock(): void {
    if (this.ctx) { if (this.ctx.state === 'suspended') void this.ctx.resume(); return; }
    try {
      const AC = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
      this.ctx = new AC();
      this.master = this.ctx.createGain();
      this.master.gain.value = 0.5;
      this.master.connect(this.ctx.destination);
      const len = this.ctx.sampleRate * 2;
      this.noise = this.ctx.createBuffer(1, len, this.ctx.sampleRate);
      const data = this.noise.getChannelData(0);
      let last = 0;
      for (let i = 0; i < len; i++) { last = (last + 0.02 * (Math.random() * 2 - 1)) / 1.02; data[i] = last * 3.5; }
      this.startAmbient();
    } catch {
      this.ctx = null;
    }
  }

  private startAmbient() {
    if (!this.ctx || !this.master || !this.noise) return;
    const src = this.ctx.createBufferSource();
    src.buffer = this.noise;
    src.loop = true;
    const lp = this.ctx.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.value = 180;
    const hum = this.ctx.createOscillator();
    hum.type = 'sine';
    hum.frequency.value = 55;
    const humGain = this.ctx.createGain();
    humGain.gain.value = 0.15;
    this.ambientGain = this.ctx.createGain();
    this.ambientGain.gain.value = this.ambientOn ? 0.12 : 0;
    src.connect(lp).connect(this.ambientGain);
    hum.connect(humGain).connect(this.ambientGain);
    this.ambientGain.connect(this.master);
    src.start();
    hum.start();
  }

  setAmbient(on: boolean) {
    this.ambientOn = on;
    if (this.ambientGain && this.ctx) this.ambientGain.gain.setTargetAtTime(on ? 0.12 : 0, this.ctx.currentTime, 0.3);
  }

  private tone(freq: number, dur: number, type: OscillatorType, vol: number, slide = 0, delay = 0) {
    if (!this.ctx || !this.master) return;
    const t = this.ctx.currentTime + delay;
    const o = this.ctx.createOscillator();
    const g = this.ctx.createGain();
    o.type = type;
    o.frequency.setValueAtTime(freq, t);
    if (slide) o.frequency.exponentialRampToValueAtTime(Math.max(30, freq + slide), t + dur);
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(vol, t + 0.01);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(g).connect(this.master);
    o.start(t);
    o.stop(t + dur + 0.05);
  }

  private thud(vol: number, freq = 400, dur = 0.12, delay = 0) {
    if (!this.ctx || !this.master || !this.noise) return;
    const t = this.ctx.currentTime + delay;
    const src = this.ctx.createBufferSource();
    src.buffer = this.noise;
    const f = this.ctx.createBiquadFilter();
    f.type = 'bandpass';
    f.frequency.value = freq;
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    src.connect(f).connect(g).connect(this.master);
    src.start(t, Math.random());
    src.stop(t + dur + 0.05);
  }

  play(s: Sfx): void {
    if (!this.sfxOn || !this.ctx) return;
    switch (s) {
      case 'click': this.tone(660, 0.05, 'square', 0.03); break;
      case 'error': this.tone(180, 0.15, 'sawtooth', 0.05, -60); break;
      case 'event': this.tone(523, 0.1, 'triangle', 0.08); this.tone(659, 0.1, 'triangle', 0.08, 0, 0.1); this.tone(784, 0.18, 'triangle', 0.08, 0, 0.2); break;
      case 'complete': [523, 659, 784, 1047].forEach((f, i) => this.tone(f, 0.18, 'triangle', 0.07, 0, i * 0.08)); break;
      case 'levelup': this.tone(587, 0.1, 'square', 0.04); this.tone(880, 0.16, 'square', 0.04, 0, 0.08); break;
      case 'hit': this.thud(0.5, 300, 0.12); this.tone(220, 0.08, 'square', 0.04, -80); break;
      case 'heal': this.tone(660, 0.2, 'sine', 0.06, 300); break;
      case 'miss': this.tone(400, 0.12, 'sine', 0.03, -200); break;
      case 'win': [392, 523, 659, 784].forEach((f, i) => this.tone(f, 0.16, 'square', 0.04, 0, i * 0.09)); break;
      case 'throw': this.tone(300, 0.3, 'sine', 0.05, 600); break;
      case 'shake': this.thud(0.4, 700, 0.07); break;
      case 'caught': [784, 988, 1175, 1568].forEach((f, i) => this.tone(f, 0.14, 'triangle', 0.07, 0, i * 0.07)); break;
      case 'break': this.thud(0.6, 1200, 0.15); this.tone(500, 0.15, 'sawtooth', 0.04, -300); break;
      case 'evolve': for (let i = 0; i < 12; i++) this.tone(300 + i * 70, 0.12, 'triangle', 0.05, 0, i * 0.11); break;
      case 'coin': this.tone(988, 0.06, 'square', 0.035); this.tone(1319, 0.12, 'square', 0.035, 0, 0.06); break;
    }
  }
}

export const audio = new AudioEngine();
