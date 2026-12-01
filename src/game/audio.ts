export class RetroAudio {
  private ctx: AudioContext | null = null;
  private masterGain: GainNode | null = null;
  private sfxGain: GainNode | null = null;
  private bgmGain: GainNode | null = null;

  // Continuous engine + tire screech nodes
  private engineOsc1: OscillatorNode | null = null;
  private engineOsc2: OscillatorNode | null = null;
  private turboOsc: OscillatorNode | null = null;
  private engineFilter: BiquadFilterNode | null = null;
  private engineGain: GainNode | null = null;
  private turboGain: GainNode | null = null;

  private screechGain: GainNode | null = null;
  private noiseBuffer: AudioBuffer | null = null;

  // Sequencer state
  private bgmTimer: number | null = null;
  private bgmNextNoteTime = 0;
  private bgmStep = 0;
  private bgmPlaying = false;

  public sfxEnabled = true;
  public bgmEnabled = true;

  public unlock() {
    if (!this.ctx) {
      const AudioCtx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
      if (!AudioCtx) return;
      try {
        this.ctx = new AudioCtx();
        this.masterGain = this.ctx.createGain();
        this.masterGain.gain.value = 0.72;
        this.masterGain.connect(this.ctx.destination);

        this.sfxGain = this.ctx.createGain();
        this.sfxGain.gain.value = this.sfxEnabled ? 0.85 : 0;
        this.sfxGain.connect(this.masterGain);

        this.bgmGain = this.ctx.createGain();
        this.bgmGain.gain.value = this.bgmEnabled ? 0.34 : 0;
        this.bgmGain.connect(this.masterGain);

        this.noiseBuffer = this.createNoiseBuffer(this.ctx);
        this.setupContinuousNodes();
      } catch {
        this.ctx = null;
      }
    }
    if (this.ctx && this.ctx.state === 'suspended') {
      void this.ctx.resume().catch(() => {});
    }
  }

  private createNoiseBuffer(ctx: AudioContext): AudioBuffer {
    const length = ctx.sampleRate * 1.5;
    const buffer = ctx.createBuffer(1, length, ctx.sampleRate);
    const data = buffer.getChannelData(0);
    for (let i = 0; i < length; i++) {
      data[i] = Math.random() * 2 - 1;
    }
    return buffer;
  }

  private setupContinuousNodes() {
    if (!this.ctx || !this.sfxGain || !this.noiseBuffer) return;

    // Engine voice
    this.engineFilter = this.ctx.createBiquadFilter();
    this.engineFilter.type = 'lowpass';
    this.engineFilter.frequency.value = 340;
    this.engineFilter.Q.value = 2.6;

    this.engineGain = this.ctx.createGain();
    this.engineGain.gain.value = 0;

    this.engineOsc1 = this.ctx.createOscillator();
    this.engineOsc1.type = 'sawtooth';
    this.engineOsc1.frequency.value = 65;

    this.engineOsc2 = this.ctx.createOscillator();
    this.engineOsc2.type = 'triangle';
    this.engineOsc2.frequency.value = 130;

    this.engineOsc1.connect(this.engineFilter);
    this.engineOsc2.connect(this.engineFilter);
    this.engineFilter.connect(this.engineGain);
    this.engineGain.connect(this.sfxGain);

    this.engineOsc1.start();
    this.engineOsc2.start();

    // Turbo whine oscillator
    this.turboOsc = this.ctx.createOscillator();
    this.turboOsc.type = 'sine';
    this.turboOsc.frequency.value = 620;
    this.turboGain = this.ctx.createGain();
    this.turboGain.gain.value = 0;
    this.turboOsc.connect(this.turboGain);
    this.turboGain.connect(this.sfxGain);
    this.turboOsc.start();

    // Tire screech loop
    const screechSrc = this.ctx.createBufferSource();
    screechSrc.buffer = this.noiseBuffer;
    screechSrc.loop = true;

    const screechBand = this.ctx.createBiquadFilter();
    screechBand.type = 'bandpass';
    screechBand.frequency.value = 1650;
    screechBand.Q.value = 5.5;

    this.screechGain = this.ctx.createGain();
    this.screechGain.gain.value = 0;

    screechSrc.connect(screechBand);
    screechBand.connect(this.screechGain);
    this.screechGain.connect(this.sfxGain);
    screechSrc.start();
  }

  public setSfxEnabled(enabled: boolean) {
    this.sfxEnabled = enabled;
    if (this.sfxGain && this.ctx) {
      this.sfxGain.gain.setTargetAtTime(enabled ? 0.85 : 0, this.ctx.currentTime, 0.04);
    }
  }

  public setBgmEnabled(enabled: boolean) {
    this.bgmEnabled = enabled;
    if (this.bgmGain && this.ctx) {
      this.bgmGain.gain.setTargetAtTime(enabled ? 0.34 : 0, this.ctx.currentTime, 0.06);
    }
  }

  public startBgm() {
    this.unlock();
    if (!this.ctx || this.bgmPlaying) return;
    this.bgmPlaying = true;
    this.bgmNextNoteTime = this.ctx.currentTime + 0.05;
    this.bgmStep = 0;
    this.bgmTimer = window.setInterval(() => this.scheduleBgm(), 35);
  }

  public stopBgm() {
    this.bgmPlaying = false;
    if (this.bgmTimer !== null) {
      clearInterval(this.bgmTimer);
      this.bgmTimer = null;
    }
  }

  public updateEngine(
    active: boolean,
    rpmRatio: number,
    speedNorm: number,
    isBoosting: boolean,
    screechIntensity: number,
  ) {
    if (!this.ctx || !this.engineGain || !this.engineOsc1 || !this.engineOsc2 || !this.engineFilter || !this.turboGain || !this.turboOsc || !this.screechGain) {
      return;
    }
    const now = this.ctx.currentTime;
    if (!active || !this.sfxEnabled) {
      this.engineGain.gain.setTargetAtTime(0, now, 0.06);
      this.turboGain.gain.setTargetAtTime(0, now, 0.05);
      this.screechGain.gain.setTargetAtTime(0, now, 0.05);
      return;
    }

    const baseFreq = 52 + rpmRatio * 128 + speedNorm * 38 + (isBoosting ? 24 : 0);
    this.engineOsc1.frequency.setTargetAtTime(baseFreq, now, 0.03);
    this.engineOsc2.frequency.setTargetAtTime(baseFreq * 1.505, now, 0.03);
    this.engineFilter.frequency.setTargetAtTime(280 + rpmRatio * 920 + (isBoosting ? 600 : 0), now, 0.04);
    this.engineGain.gain.setTargetAtTime(0.08 + speedNorm * 0.085 + (isBoosting ? 0.035 : 0), now, 0.05);

    // Turbo spool whine
    this.turboOsc.frequency.setTargetAtTime(720 + speedNorm * 820 + (isBoosting ? 420 : 0), now, 0.06);
    this.turboGain.gain.setTargetAtTime(isBoosting ? 0.065 : speedNorm > 0.7 ? 0.014 : 0, now, 0.06);

    // Cornering tire screech
    const sGain = Math.min(0.11, Math.max(0, screechIntensity) * 0.11);
    this.screechGain.gain.setTargetAtTime(sGain, now, 0.04);
  }

  private scheduleBgm() {
    if (!this.ctx || !this.bgmPlaying || !this.bgmGain) return;
    const stepDur = 60 / 134 / 4; // 134 BPM 16th notes
    while (this.bgmNextNoteTime < this.ctx.currentTime + 0.14) {
      if (this.bgmEnabled) {
        this.playBgmStep(this.bgmStep, this.bgmNextNoteTime, stepDur);
      }
      this.bgmNextNoteTime += stepDur;
      this.bgmStep = (this.bgmStep + 1) % 128;
    }
  }

  private playBgmStep(step: number, time: number, dur: number) {
    if (!this.ctx || !this.bgmGain) return;

    // 4-bar chord roots in A minor / OutRun coastal synthwave progression:
    // Am -> F -> C -> G (each bar = 16 steps; 64 steps = 4 bars, 128 = 8 bars)
    const bar = Math.floor(step / 16) % 8;
    const bassRoots = [55.0, 55.0, 43.65, 43.65, 65.41, 65.41, 49.0, 61.74]; // A1, A1, F1, F1, C2, C2, G1, B1
    const root = bassRoots[bar];
    const inBar = step % 16;

    // Driving 16th octave synthwave bass
    const bassFreq = inBar % 2 === 1 ? root * 2 : root;
    this.triggerTone(bassFreq, 'sawtooth', time, dur * 0.85, 0.24, this.bgmGain, 540);

    // Four-on-the-floor kick
    if (inBar % 4 === 0) {
      this.triggerKick(time, this.bgmGain);
    }
    // Snare on 2 and 4
    if (inBar === 4 || inBar === 12) {
      this.triggerSnare(time, this.bgmGain);
    }
    // Crisp offbeat hi-hat
    if (inBar % 2 === 1) {
      this.triggerHat(time, this.bgmGain, inBar % 4 === 3 ? 0.08 : 0.045);
    }

    // Uplifting 16-bit OutRun lead arpeggio/melody (MIDI note numbers, 0 = rest)
    const melodyPattern: number[] = [
      // Bar 0 (Am)
      69, 0, 72, 0, 76, 0, 72, 74, 76, 0, 79, 0, 76, 0, 72, 0,
      // Bar 1 (Am)
      69, 0, 76, 0, 79, 0, 81, 0, 79, 0, 76, 74, 72, 0, 0, 0,
      // Bar 2 (F)
      65, 0, 69, 0, 72, 0, 69, 72, 77, 0, 76, 0, 72, 0, 69, 0,
      // Bar 3 (F)
      72, 0, 74, 0, 76, 0, 74, 0, 72, 0, 69, 0, 65, 0, 0, 0,
      // Bar 4 (C)
      72, 0, 76, 0, 79, 0, 76, 79, 84, 0, 83, 0, 79, 0, 76, 0,
      // Bar 5 (C)
      79, 0, 81, 0, 84, 0, 83, 0, 79, 0, 76, 0, 72, 0, 0, 0,
      // Bar 6 (G)
      74, 0, 79, 0, 83, 0, 79, 0, 81, 0, 79, 0, 74, 0, 71, 0,
      // Bar 7 (E/G turnaround)
      76, 0, 79, 0, 83, 0, 81, 0, 79, 76, 74, 0, 71, 0, 67, 0,
    ];
    const midi = melodyPattern[step];
    if (midi > 0) {
      const freq = 440 * Math.pow(2, (midi - 69) / 12);
      this.triggerTone(freq, 'square', time, dur * 1.65, 0.11, this.bgmGain, 2600);
    }
  }

  private triggerTone(
    freq: number,
    type: OscillatorType,
    time: number,
    dur: number,
    vol: number,
    dest: AudioNode,
    cutoff = 2400,
  ) {
    if (!this.ctx) return;
    const osc = this.ctx.createOscillator();
    const filter = this.ctx.createBiquadFilter();
    const gain = this.ctx.createGain();
    osc.type = type;
    osc.frequency.setValueAtTime(freq, time);
    filter.type = 'lowpass';
    filter.frequency.setValueAtTime(cutoff, time);

    gain.gain.setValueAtTime(0.001, time);
    gain.gain.linearRampToValueAtTime(vol, time + 0.008);
    gain.gain.exponentialRampToValueAtTime(0.001, time + dur);

    osc.connect(filter);
    filter.connect(gain);
    gain.connect(dest);
    osc.start(time);
    osc.stop(time + dur + 0.02);
  }

  private triggerKick(time: number, dest: AudioNode) {
    if (!this.ctx) return;
    const osc = this.ctx.createOscillator();
    const gain = this.ctx.createGain();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(145, time);
    osc.frequency.exponentialRampToValueAtTime(38, time + 0.11);
    gain.gain.setValueAtTime(0.42, time);
    gain.gain.exponentialRampToValueAtTime(0.001, time + 0.14);
    osc.connect(gain);
    gain.connect(dest);
    osc.start(time);
    osc.stop(time + 0.16);
  }

  private triggerSnare(time: number, dest: AudioNode) {
    if (!this.ctx || !this.noiseBuffer) return;
    const src = this.ctx.createBufferSource();
    src.buffer = this.noiseBuffer;
    const hp = this.ctx.createBiquadFilter();
    hp.type = 'highpass';
    hp.frequency.value = 1100;
    const gain = this.ctx.createGain();
    gain.gain.setValueAtTime(0.22, time);
    gain.gain.exponentialRampToValueAtTime(0.001, time + 0.11);
    src.connect(hp);
    hp.connect(gain);
    gain.connect(dest);
    src.start(time);
    src.stop(time + 0.12);
  }

  private triggerHat(time: number, dest: AudioNode, vol: number) {
    if (!this.ctx || !this.noiseBuffer) return;
    const src = this.ctx.createBufferSource();
    src.buffer = this.noiseBuffer;
    const hp = this.ctx.createBiquadFilter();
    hp.type = 'highpass';
    hp.frequency.value = 6400;
    const gain = this.ctx.createGain();
    gain.gain.setValueAtTime(vol, time);
    gain.gain.exponentialRampToValueAtTime(0.001, time + 0.035);
    src.connect(hp);
    hp.connect(gain);
    gain.connect(dest);
    src.start(time);
    src.stop(time + 0.045);
  }

  // --- Arcade Sound Effects ---

  public playUiClick() {
    this.unlock();
    if (!this.ctx || !this.sfxGain || !this.sfxEnabled) return;
    const now = this.ctx.currentTime;
    this.triggerTone(880, 'square', now, 0.045, 0.14, this.sfxGain, 3200);
  }

  public playCountdown(isGo: boolean) {
    this.unlock();
    if (!this.ctx || !this.sfxGain || !this.sfxEnabled) return;
    const now = this.ctx.currentTime;
    if (isGo) {
      this.triggerTone(880, 'square', now, 0.12, 0.24, this.sfxGain, 4000);
      this.triggerTone(1318.5, 'square', now + 0.05, 0.28, 0.24, this.sfxGain, 4200);
    } else {
      this.triggerTone(440, 'square', now, 0.14, 0.22, this.sfxGain, 2400);
    }
  }

  public playNearMiss(combo: number) {
    if (!this.ctx || !this.sfxGain || !this.sfxEnabled) return;
    const now = this.ctx.currentTime;
    const semis = Math.min(14, (combo - 1) * 2);
    const base = 587.33 * Math.pow(2, semis / 12);
    this.triggerTone(base, 'triangle', now, 0.08, 0.24, this.sfxGain, 4500);
    this.triggerTone(base * 1.5, 'square', now + 0.045, 0.12, 0.18, this.sfxGain, 4800);
  }

  public playOvertake() {
    if (!this.ctx || !this.sfxGain || !this.sfxEnabled) return;
    const now = this.ctx.currentTime;
    this.triggerTone(659.25, 'square', now, 0.07, 0.18, this.sfxGain, 3600);
    this.triggerTone(987.77, 'square', now + 0.06, 0.12, 0.18, this.sfxGain, 3800);
  }

  public playNitroIgnite() {
    if (!this.ctx || !this.sfxGain || !this.sfxEnabled || !this.noiseBuffer) return;
    const now = this.ctx.currentTime;
    // Plasma noise swoosh
    const src = this.ctx.createBufferSource();
    src.buffer = this.noiseBuffer;
    const bp = this.ctx.createBiquadFilter();
    bp.type = 'bandpass';
    bp.frequency.setValueAtTime(420, now);
    bp.frequency.exponentialRampToValueAtTime(2400, now + 0.22);
    bp.Q.value = 1.6;
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(0.32, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.28);
    src.connect(bp);
    bp.connect(g);
    g.connect(this.sfxGain);
    src.start(now);
    src.stop(now + 0.3);
    // Synth punch
    this.triggerTone(220, 'sawtooth', now, 0.18, 0.2, this.sfxGain, 1800);
  }

  public playCrash() {
    if (!this.ctx || !this.sfxGain || !this.sfxEnabled || !this.noiseBuffer) return;
    const now = this.ctx.currentTime;
    const src = this.ctx.createBufferSource();
    src.buffer = this.noiseBuffer;
    const lp = this.ctx.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.setValueAtTime(1400, now);
    lp.frequency.exponentialRampToValueAtTime(180, now + 0.26);
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(0.45, now);
    g.gain.exponentialRampToValueAtTime(0.001, now + 0.28);
    src.connect(lp);
    lp.connect(g);
    g.connect(this.sfxGain);
    src.start(now);
    src.stop(now + 0.3);

    const osc = this.ctx.createOscillator();
    const og = this.ctx.createGain();
    osc.type = 'sawtooth';
    osc.frequency.setValueAtTime(135, now);
    osc.frequency.exponentialRampToValueAtTime(34, now + 0.24);
    og.gain.setValueAtTime(0.35, now);
    og.gain.exponentialRampToValueAtTime(0.001, now + 0.26);
    osc.connect(og);
    og.connect(this.sfxGain);
    osc.start(now);
    osc.stop(now + 0.28);
  }

  public playCheckpoint() {
    if (!this.ctx || !this.sfxGain || !this.sfxEnabled) return;
    const now = this.ctx.currentTime;
    const notes = [523.25, 659.25, 783.99, 1046.5];
    notes.forEach((f, idx) => {
      this.triggerTone(f, 'square', now + idx * 0.065, 0.16, 0.22, this.sfxGain!, 4200);
    });
  }

  public playLowTimeBeep() {
    if (!this.ctx || !this.sfxGain || !this.sfxEnabled) return;
    const now = this.ctx.currentTime;
    this.triggerTone(980, 'square', now, 0.06, 0.16, this.sfxGain, 3200);
  }

  public playFinish(won: boolean) {
    if (!this.ctx || !this.sfxGain || !this.sfxEnabled) return;
    const now = this.ctx.currentTime;
    const notes = won
      ? [523.25, 659.25, 783.99, 1046.5, 987.77, 1046.5, 1318.5]
      : [440, 392, 349.23, 293.66];
    notes.forEach((f, idx) => {
      this.triggerTone(f, 'square', now + idx * 0.095, 0.22, 0.22, this.sfxGain!, 4000);
    });
  }
}
