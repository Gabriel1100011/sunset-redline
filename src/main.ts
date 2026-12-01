import { RetroAudio } from './game/audio';
import { TrackMinimap } from './game/minimap';
import { GameRenderer } from './game/renderer';
import { GameSimulation } from './game/simulation';
import type { GameMode, SettingsState } from './game/types';
import { GamepadController } from './ui/controls';
import { HudManager } from './ui/hud';

const SETTINGS_KEY = 'sunset_redline_settings_v1';

function loadSettings(): SettingsState {
  try {
    const raw = localStorage.getItem(SETTINGS_KEY);
    if (raw) {
      const p = JSON.parse(raw) as Partial<SettingsState>;
      return {
        autoGas: Boolean(p.autoGas),
        sfxEnabled: p.sfxEnabled !== undefined ? Boolean(p.sfxEnabled) : true,
        bgmEnabled: p.bgmEnabled !== undefined ? Boolean(p.bgmEnabled) : true,
        crtEnabled: p.crtEnabled !== undefined ? Boolean(p.crtEnabled) : true,
      };
    }
  } catch {
    // Ignore storage errors
  }
  return {
    autoGas: false,
    sfxEnabled: true,
    bgmEnabled: true,
    crtEnabled: true,
  };
}

function saveSettings(s: SettingsState) {
  try {
    localStorage.setItem(SETTINGS_KEY, JSON.stringify(s));
  } catch {
    // Ignore
  }
}

function bootstrap() {
  const gameCanvas = document.getElementById('game-canvas') as HTMLCanvasElement;
  const minimapCanvas = document.getElementById('minimap-canvas') as HTMLCanvasElement;
  const viewportShell = document.getElementById('viewport-shell') as HTMLElement;

  const settings = loadSettings();
  const audio = new RetroAudio();
  audio.setSfxEnabled(settings.sfxEnabled);
  audio.setBgmEnabled(settings.bgmEnabled);

  const sim = new GameSimulation(audio);
  const renderer = new GameRenderer(gameCanvas);
  const minimap = new TrackMinimap(minimapCanvas);
  const hud = new HudManager();

  hud.syncSettings(settings);
  hud.updateHighScores(sim.highScores);

  const startMode = (mode: GameMode) => {
    audio.playUiClick();
    sim.startGame(mode);
  };

  const gamepad = new GamepadController({
    onInteract: () => audio.unlock(),
    onPauseToggle: () => sim.togglePause(),
    onConfirmAction: () => {
      if (sim.phase === 'title') {
        startMode('race');
      } else if (sim.phase === 'finished' || sim.phase === 'gameover') {
        startMode(sim.mode);
      } else if (sim.phase === 'paused') {
        sim.togglePause();
      }
    },
  });

  // Wire overlay buttons
  document.getElementById('btn-start-race')?.addEventListener('click', () => startMode('race'));
  document.getElementById('btn-start-endless')?.addEventListener('click', () => startMode('endless'));
  document.getElementById('btn-resume')?.addEventListener('click', () => sim.togglePause());
  document.getElementById('btn-restart-pause')?.addEventListener('click', () => startMode(sim.mode));
  document.getElementById('btn-menu-pause')?.addEventListener('click', () => {
    audio.playUiClick();
    audio.stopBgm();
    sim.setupAttractDemo();
  });

  document.getElementById('btn-play-again')?.addEventListener('click', () => startMode(sim.mode));
  document.getElementById('btn-switch-mode')?.addEventListener('click', () => {
    startMode(sim.mode === 'race' ? 'endless' : 'race');
  });
  document.getElementById('btn-menu-result')?.addEventListener('click', () => {
    audio.playUiClick();
    audio.stopBgm();
    sim.setupAttractDemo();
  });

  // Wire handheld utility switches
  document.getElementById('toggle-auto')?.addEventListener('click', () => {
    settings.autoGas = !settings.autoGas;
    saveSettings(settings);
    hud.syncSettings(settings);
    audio.playUiClick();
  });

  document.getElementById('toggle-sfx')?.addEventListener('click', () => {
    settings.sfxEnabled = !settings.sfxEnabled;
    audio.setSfxEnabled(settings.sfxEnabled);
    saveSettings(settings);
    hud.syncSettings(settings);
    if (settings.sfxEnabled) audio.playUiClick();
  });

  document.getElementById('toggle-bgm')?.addEventListener('click', () => {
    settings.bgmEnabled = !settings.bgmEnabled;
    audio.setBgmEnabled(settings.bgmEnabled);
    if (settings.bgmEnabled && (sim.phase === 'playing' || sim.phase === 'countdown')) {
      audio.startBgm();
    }
    saveSettings(settings);
    hud.syncSettings(settings);
    audio.playUiClick();
  });

  document.getElementById('toggle-crt')?.addEventListener('click', () => {
    settings.crtEnabled = !settings.crtEnabled;
    saveSettings(settings);
    hud.syncSettings(settings);
    audio.playUiClick();
  });

  document.getElementById('btn-pause')?.addEventListener('click', () => {
    if (sim.phase === 'playing' || sim.phase === 'paused') {
      sim.togglePause();
    }
  });

  // Auto-pause if user switches phone apps / browser tabs
  document.addEventListener('visibilitychange', () => {
    if (document.hidden && sim.phase === 'playing') {
      sim.togglePause();
    }
  });

  // Keep pixel canvas resolution cleanly matched to upper screen container aspect ratio
  const syncCanvasSize = () => {
    const rect = viewportShell.getBoundingClientRect();
    renderer.resizeToContainer(rect.width, rect.height);
  };
  syncCanvasSize();
  if (typeof ResizeObserver !== 'undefined') {
    const ro = new ResizeObserver(syncCanvasSize);
    ro.observe(viewportShell);
  }
  window.addEventListener('resize', syncCanvasSize);

  // Main 60fps requestAnimationFrame game loop
  let lastTime = performance.now();
  const tick = (now: number) => {
    const dt = Math.min(0.05, Math.max(0.001, (now - lastTime) / 1000));
    lastTime = now;

    const input = gamepad.getInputState();
    sim.update(dt, input, settings);
    gamepad.syncVisuals(settings.autoGas && sim.phase === 'playing');

    renderer.render(sim, dt);
    minimap.render(sim, dt);
    hud.update(sim.getHudSnapshot(), sim.highScores);

    requestAnimationFrame(tick);
  };

  requestAnimationFrame(tick);
}

bootstrap();
