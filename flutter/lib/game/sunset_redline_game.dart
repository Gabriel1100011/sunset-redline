import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/particles.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;

import 'audio/retro_audio.dart';
import 'render/road_world_component.dart';
import 'simulation.dart';
import 'sprites/pixel_atlas.dart';
import 'storage/persistence.dart';
import 'types.dart';

class SunsetRedlineGame extends FlameGame {
  final RetroAudio audio;
  final PersistenceStore store;
  final math.Random _rng = math.Random();

  late final GameSimulation sim;
  PixelAtlas? atlas;

  final ValueNotifier<HudSnapshot> hudNotifier;
  final ValueNotifier<int> minimapTick = ValueNotifier<int>(0);
  final ValueNotifier<InputState> inputNotifier = ValueNotifier<InputState>(InputState.empty);
  final ValueNotifier<SettingsState> settingsNotifier;

  late final RoadWorldComponent _worldComponent;

  InputState _currentInput = InputState.empty;
  SettingsState _settings;
  GamePhase? _lastOverlayPhase;
  double _uiSyncAccum = 0;

  SunsetRedlineGame({
    required this.audio,
    required this.store,
  })  : _settings = store.loadSettings(),
        settingsNotifier = ValueNotifier<SettingsState>(store.loadSettings()),
        hudNotifier = ValueNotifier<HudSnapshot>(
          const HudSnapshot(
            phase: GamePhase.title,
            mode: GameMode.race,
            speedKmh: 0,
            rpmRatio: 0.2,
            gear: 1,
            nitro: 45,
            isBoosting: false,
            isDrifting: false,
            driftCharge: 0,
            nitroReady: true,
            timeLeft: 38,
            place: 12,
            totalRacers: 12,
            distanceKm: 0,
            progress: 0,
            score: 0,
            combo: 0,
            overtakes: 0,
            nearMisses: 0,
            zoneName: 'SUNSET COAST',
            countdownValue: 3,
            oncomingWarningLane: null,
            upcomingTurn: 0,
            finishTimeMs: 0,
            newRecord: false,
          ),
        ) {
    audio.setSfxEnabled(_settings.sfxEnabled);
    audio.setBgmEnabled(_settings.bgmEnabled);
    sim = GameSimulation(
      audio: audio,
      store: store,
      onSpawnParticles: _spawnParticleBurst,
    );
  }

  SettingsState get settings => _settings;

  @override
  ui.Color backgroundColor() => const ui.Color(0xFF070812);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    atlas = await PixelAtlas.build();
    _worldComponent = RoadWorldComponent();
    await add(_worldComponent);
    _syncOverlays(force: true);
    hudNotifier.value = sim.getHudSnapshot();
  }

  void setInput(InputState next) {
    if (next != _currentInput) {
      _currentInput = next;
      inputNotifier.value = next;
    }
  }

  void startMode(GameMode mode) {
    audio.playUiClick();
    sim.startGame(mode);
    _syncOverlays();
    hudNotifier.value = sim.getHudSnapshot();
    minimapTick.value++;
  }

  void togglePause() {
    if (sim.phase == GamePhase.playing || sim.phase == GamePhase.paused) {
      sim.togglePause();
      _syncOverlays();
      hudNotifier.value = sim.getHudSnapshot();
    }
  }

  void returnToTitle() {
    audio.playUiClick();
    audio.stopBgm();
    sim.setupAttractDemo();
    _syncOverlays();
    hudNotifier.value = sim.getHudSnapshot();
    minimapTick.value++;
  }

  void toggleAutoGas() {
    _settings = _settings.copyWith(autoGas: !_settings.autoGas);
    settingsNotifier.value = _settings;
    store.saveSettings(_settings);
    audio.playUiClick();
    audio.hapticTap();
  }

  void toggleSfx() {
    final next = !_settings.sfxEnabled;
    _settings = _settings.copyWith(sfxEnabled: next);
    settingsNotifier.value = _settings;
    audio.setSfxEnabled(next);
    store.saveSettings(_settings);
    if (next) audio.playUiClick();
    audio.hapticTap();
  }

  void toggleBgm() {
    final next = !_settings.bgmEnabled;
    _settings = _settings.copyWith(bgmEnabled: next);
    settingsNotifier.value = _settings;
    audio.setBgmEnabled(next);
    if (next && (sim.phase == GamePhase.playing || sim.phase == GamePhase.countdown)) {
      audio.startBgm();
    }
    store.saveSettings(_settings);
    audio.playUiClick();
    audio.hapticTap();
  }

  void toggleCrt() {
    _settings = _settings.copyWith(crtEnabled: !_settings.crtEnabled);
    settingsNotifier.value = _settings;
    store.saveSettings(_settings);
    audio.playUiClick();
    audio.hapticTap();
  }

  void onConfirmKey() {
    if (sim.phase == GamePhase.title) {
      startMode(GameMode.race);
    } else if (sim.phase == GamePhase.finished || sim.phase == GamePhase.gameover) {
      startMode(sim.mode);
    } else if (sim.phase == GamePhase.paused) {
      togglePause();
    }
  }

  void handleAppLifecyclePaused(bool isPaused) {
    if (isPaused && sim.phase == GamePhase.playing) {
      togglePause();
    } else if (isPaused) {
      audio.pauseAll();
    } else if (sim.phase == GamePhase.playing || sim.phase == GamePhase.countdown) {
      audio.resumeBgmIfActive();
    }
  }

  void _spawnParticleBurst(
    ParticleBurstType type,
    double normX,
    double normY,
    ui.Color colorA,
    ui.Color colorB,
    int count,
  ) {
    if (!isMounted || size.x <= 0 || size.y <= 0) return;

    final double originX = normX * size.x;
    final double originY = normY * size.y;
    final double unit = (size.x / 256.0).clamp(1.0, 2.5);

    final particle = Particle.generate(
      count: count,
      lifespan: type == ParticleBurstType.spark ? 0.44 : 0.32,
      generator: (i) {
        final double spread = type == ParticleBurstType.drift ? 0.85 : 1.15;
        final double angle = math.pi + (_rng.nextDouble() - 0.5) * math.pi * spread;
        final double spd = (45 + _rng.nextDouble() * 145) * unit;
        final double vx = math.cos(angle) * spd;
        final double vy = math.sin(angle) * spd - 35 * unit;
        final double sz = (_rng.nextBool() ? 2.2 : 3.2) * unit;
        final ui.Color c = _rng.nextDouble() > 0.45 ? colorA : colorB;

        return AcceleratedParticle(
          position: Vector2(originX, originY),
          speed: Vector2(vx, vy),
          acceleration: Vector2(0, 340 * unit),
          child: ComputedParticle(
            renderer: (canvas, p) {
              final double alpha = (1.0 - p.progress).clamp(0.0, 1.0);
              final paint = ui.Paint()..color = c.withValues(alpha: alpha);
              canvas.drawRect(
                ui.Rect.fromLTWH(-sz * 0.5, -sz * 0.5, sz, sz),
                paint,
              );
            },
          ),
        );
      },
    );

    add(
      ParticleSystemComponent(
        particle: particle,
        priority: 10,
      ),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    sim.update(dt, _currentInput, _settings);

    if (sim.phase != _lastOverlayPhase) {
      _syncOverlays();
      hudNotifier.value = sim.getHudSnapshot();
      minimapTick.value++;
      _uiSyncAccum = 0;
      return;
    }

    _uiSyncAccum += dt;
    if (_uiSyncAccum >= 0.032) {
      _uiSyncAccum = 0;
      hudNotifier.value = sim.getHudSnapshot();
      minimapTick.value++;
    }
  }

  void _syncOverlays({bool force = false}) {
    if (!force && _lastOverlayPhase == sim.phase) return;
    _lastOverlayPhase = sim.phase;

    overlays.removeAll(['title', 'pause', 'result']);
    switch (sim.phase) {
      case GamePhase.title:
        overlays.add('title');
        break;
      case GamePhase.paused:
        overlays.add('pause');
        break;
      case GamePhase.finished:
      case GamePhase.gameover:
        overlays.add('result');
        break;
      case GamePhase.countdown:
      case GamePhase.playing:
        break;
    }
  }

  @override
  void onRemove() {
    hudNotifier.dispose();
    minimapTick.dispose();
    inputNotifier.dispose();
    settingsNotifier.dispose();
    super.onRemove();
  }
}
