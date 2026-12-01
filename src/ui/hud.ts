import type { GameMode, HighScoreData, HudSnapshot, SettingsState } from '../game/types';

function formatTimeMs(ms: number): string {
  const totalSec = ms / 1000;
  const mins = Math.floor(totalSec / 60);
  const secs = Math.floor(totalSec % 60);
  const tenths = Math.floor((ms % 1000) / 100);
  return `${mins}:${String(secs).padStart(2, '0')}.${tenths}`;
}

function ordinal(n: number): string {
  if (n === 1) return '1ST';
  if (n === 2) return '2ND';
  if (n === 3) return '3RD';
  return `${n}TH`;
}

export class HudManager {
  // Telemetry strip elements
  private speedValue: HTMLElement;
  private gearValue: HTMLElement;
  private rpmSegments: HTMLElement[];
  private nitroFill: HTMLElement;
  private nitroLabel: HTMLElement;
  private timeValue: HTMLElement;
  private placeLabel: HTMLElement;
  private placeValue: HTMLElement;
  private subMetric: HTMLElement;
  private btnBoost: HTMLElement;

  // Overlays inside upper viewport
  private overlayTitle: HTMLElement;
  private overlayPause: HTMLElement;
  private overlayResult: HTMLElement;

  // Title records
  private recRaceEl: HTMLElement;
  private recEndlessEl: HTMLElement;

  // Result fields
  private resBadge: HTMLElement;
  private resTitle: HTMLElement;
  private resSub: HTMLElement;
  private resStat1Label: HTMLElement;
  private resStat1Val: HTMLElement;
  private resStat2Label: HTMLElement;
  private resStat2Val: HTMLElement;
  private resStat3Val: HTMLElement;
  private resStat4Val: HTMLElement;

  // Utility toggle buttons
  private toggleAuto: HTMLElement;
  private toggleSfx: HTMLElement;
  private toggleBgm: HTMLElement;
  private toggleCrt: HTMLElement;
  private screenBezel: HTMLElement;

  private lastPhase = '';

  constructor() {
    this.speedValue = document.getElementById('hud-speed')!;
    this.gearValue = document.getElementById('hud-gear')!;
    this.rpmSegments = Array.from(document.querySelectorAll('#hud-rpm .rpm-seg'));
    this.nitroFill = document.getElementById('hud-nitro-fill')!;
    this.nitroLabel = document.getElementById('hud-nitro-label')!;
    this.timeValue = document.getElementById('hud-time')!;
    this.placeLabel = document.getElementById('hud-place-label')!;
    this.placeValue = document.getElementById('hud-place')!;
    this.subMetric = document.getElementById('hud-sub-metric')!;
    this.btnBoost = document.getElementById('btn-boost')!;

    this.overlayTitle = document.getElementById('overlay-title')!;
    this.overlayPause = document.getElementById('overlay-pause')!;
    this.overlayResult = document.getElementById('overlay-result')!;

    this.recRaceEl = document.getElementById('rec-race')!;
    this.recEndlessEl = document.getElementById('rec-endless')!;

    this.resBadge = document.getElementById('res-badge')!;
    this.resTitle = document.getElementById('res-title')!;
    this.resSub = document.getElementById('res-sub')!;
    this.resStat1Label = document.getElementById('res-stat1-label')!;
    this.resStat1Val = document.getElementById('res-stat1-val')!;
    this.resStat2Label = document.getElementById('res-stat2-label')!;
    this.resStat2Val = document.getElementById('res-stat2-val')!;
    this.resStat3Val = document.getElementById('res-stat3-val')!;
    this.resStat4Val = document.getElementById('res-stat4-val')!;

    this.toggleAuto = document.getElementById('toggle-auto')!;
    this.toggleSfx = document.getElementById('toggle-sfx')!;
    this.toggleBgm = document.getElementById('toggle-bgm')!;
    this.toggleCrt = document.getElementById('toggle-crt')!;
    this.screenBezel = document.getElementById('viewport-shell')!;
  }

  public syncSettings(settings: SettingsState) {
    this.toggleAuto.classList.toggle('is-on', settings.autoGas);
    this.toggleSfx.classList.toggle('is-on', settings.sfxEnabled);
    this.toggleBgm.classList.toggle('is-on', settings.bgmEnabled);
    this.toggleCrt.classList.toggle('is-on', settings.crtEnabled);
    this.screenBezel.classList.toggle('crt-on', settings.crtEnabled);
  }

  public updateHighScores(scores: HighScoreData) {
    if (scores.bestRacePlace !== null) {
      const timePart = scores.bestRaceTimeMs !== null ? ` • ${formatTimeMs(scores.bestRaceTimeMs)}` : '';
      this.recRaceEl.textContent = `${ordinal(scores.bestRacePlace)}${timePart}`;
    } else {
      this.recRaceEl.textContent = 'NO RUN YET';
    }

    if (scores.bestEndlessDistanceKm > 0) {
      this.recEndlessEl.textContent = `${scores.bestEndlessDistanceKm.toFixed(1)} KM • #${scores.bestEndlessRank}`;
    } else {
      this.recEndlessEl.textContent = 'NO RUN YET';
    }
  }

  public update(snap: HudSnapshot, scores: HighScoreData) {
    // Speedometer & Gear
    this.speedValue.textContent = String(snap.speedKmh).padStart(3, '0');
    this.speedValue.classList.toggle('is-boost', snap.isBoosting);
    this.gearValue.textContent = `G${snap.gear}`;

    // 10-segment LED tachometer
    const litCount = Math.round(snap.rpmRatio * this.rpmSegments.length);
    for (let i = 0; i < this.rpmSegments.length; i++) {
      this.rpmSegments[i].classList.toggle('is-lit', i < litCount);
    }

    // Nitro bar + Boost button ready pulse
    const nPct = Math.round(Math.max(0, Math.min(100, snap.nitro)));
    this.nitroFill.style.width = `${nPct}%`;
    this.nitroFill.classList.toggle('is-boosting', snap.isBoosting);
    this.nitroLabel.textContent = snap.isBoosting ? 'BOOST!' : snap.nitroReady ? 'N2O RDY' : 'NITRO';
    this.btnBoost.classList.toggle('is-ready', snap.nitroReady && snap.phase === 'playing');
    this.btnBoost.classList.toggle('is-boosting', snap.isBoosting);

    // Countdown Timer
    const clampedTime = Math.max(0, snap.timeLeft);
    this.timeValue.textContent = clampedTime.toFixed(1).padStart(4, '0');
    this.timeValue.classList.toggle('is-critical', clampedTime <= 8.0 && snap.phase === 'playing');

    // Leaderboard Place / Rank
    if (snap.mode === 'race') {
      this.placeLabel.textContent = 'PLACE';
      this.placeValue.textContent = `${snap.place}/${snap.totalRacers}`;
      this.placeValue.classList.toggle('is-podium', snap.place <= 3);
      this.subMetric.textContent = `${Math.round(snap.progress * 100)}% STAGE`;
    } else {
      this.placeLabel.textContent = 'RANK';
      this.placeValue.textContent = `#${snap.place}`;
      this.placeValue.classList.toggle('is-podium', snap.place <= 10);
      this.subMetric.textContent = `${snap.distanceKm.toFixed(1)} KM`;
    }

    // Overlay visibility transitions
    if (snap.phase !== this.lastPhase) {
      this.lastPhase = snap.phase;
      this.overlayTitle.classList.toggle('is-hidden', snap.phase !== 'title');
      this.overlayPause.classList.toggle('is-hidden', snap.phase !== 'paused');
      const showResult = snap.phase === 'finished' || snap.phase === 'gameover';
      this.overlayResult.classList.toggle('is-hidden', !showResult);

      if (snap.phase === 'title') {
        this.updateHighScores(scores);
      } else if (showResult) {
        this.populateResults(snap);
        this.updateHighScores(scores);
      }
    }
  }

  private populateResults(snap: HudSnapshot) {
    this.resBadge.classList.toggle('is-hidden', !snap.newRecord);
    this.resBadge.textContent = '★ NEW PERSONAL BEST ★';

    if (snap.phase === 'finished') {
      const won = snap.place === 1;
      const podium = snap.place <= 3;
      this.resTitle.textContent = won
        ? '1ST PLACE VICTORY!'
        : podium
          ? `${ordinal(snap.place)} PLACE PODIUM!`
          : `FINISHED ${ordinal(snap.place)}`;
      this.resTitle.className = `result-title ${won ? 'is-gold' : podium ? 'is-cyan' : 'is-warn'}`;
      this.resSub.textContent = won
        ? 'KING OF THE MIDNIGHT EXPRESSWAY'
        : podium
          ? 'GREAT WEAVING — GO FOR 1ST!'
          : 'CHARGE NITRO WITH NEAR-MISSES!';

      this.resStat1Label.textContent = 'FINISH TIME';
      this.resStat1Val.textContent = formatTimeMs(snap.finishTimeMs);
      this.resStat2Label.textContent = 'FINAL PLACE';
      this.resStat2Val.textContent = `${snap.place} / ${snap.totalRacers}`;
    } else {
      this.resTitle.textContent = 'TIME OVER';
      this.resTitle.className = 'result-title is-danger';
      this.resSub.textContent =
        snap.mode === 'endless'
          ? `ENDLESS RUN • ${snap.overtakes} RIVALS PASSED`
          : 'REACH CHECKPOINTS FASTER TO EXTEND TIME';

      this.resStat1Label.textContent = 'DISTANCE';
      this.resStat1Val.textContent = `${snap.distanceKm.toFixed(2)} KM`;
      this.resStat2Label.textContent = snap.mode === 'endless' ? 'BEST RANK' : 'REACHED';
      this.resStat2Val.textContent =
        snap.mode === 'endless' ? `#${snap.place}` : `${Math.round(snap.progress * 100)}%`;
    }

    this.resStat3Val.textContent = snap.score.toLocaleString();
    this.resStat4Val.textContent = `${snap.nearMisses}`;

    const switchBtn = document.getElementById('btn-switch-mode');
    if (switchBtn) {
      const otherMode: GameMode = snap.mode === 'race' ? 'endless' : 'race';
      switchBtn.textContent = otherMode === 'endless' ? 'TRY ENDLESS' : 'TRY RACE MODE';
    }
  }
}
