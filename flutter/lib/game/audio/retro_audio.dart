import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

class RetroAudio {
  bool sfxEnabled = true;
  bool bgmEnabled = true;

  bool _unlocked = false;
  bool _bgmActive = false;
  bool _enginePlaying = false;
  bool _screechPlaying = false;
  double _engineThrottleSec = 0.0;

  AudioPlayer? _bgmPlayer;
  AudioPlayer? _enginePlayer;
  AudioPlayer? _screechPlayer;
  final List<AudioPlayer> _sfxPool = [];
  int _sfxPoolIdx = 0;

  Future<void> init() async {
    try {
      _bgmPlayer = AudioPlayer();
      _bgmPlayer!.setReleaseMode(ReleaseMode.loop).catchError((_) {});
      _enginePlayer = AudioPlayer();
      _enginePlayer!.setReleaseMode(ReleaseMode.loop).catchError((_) {});
      _screechPlayer = AudioPlayer();
      _screechPlayer!.setReleaseMode(ReleaseMode.loop).catchError((_) {});
      for (int i = 0; i < 5; i++) {
        final sp = AudioPlayer();
        sp.setReleaseMode(ReleaseMode.stop).catchError((_) {});
        _sfxPool.add(sp);
      }
    } catch (_) {
      // Safe fallback in headless or restricted environments
    }
  }

  void unlock() {
    if (_unlocked) return;
    _unlocked = true;
  }

  void setSfxEnabled(bool enabled) {
    sfxEnabled = enabled;
    if (!enabled) {
      _stopContinuousLoops();
    }
  }

  void setBgmEnabled(bool enabled) {
    bgmEnabled = enabled;
    try {
      if (!enabled) {
        _bgmPlayer?.setVolume(0).catchError((_) {});
      } else if (_bgmActive) {
        _bgmPlayer?.setVolume(0.38).catchError((_) {});
      }
    } catch (_) {}
  }

  Future<void> startBgm() async {
    unlock();
    _bgmActive = true;
    final p = _bgmPlayer;
    if (p == null) return;
    try {
      await p.setVolume(bgmEnabled ? 0.38 : 0.0);
      if (p.state != PlayerState.playing) {
        await p.play(AssetSource('audio/bgm_synthwave.wav'));
      }
    } catch (_) {}
  }

  Future<void> stopBgm() async {
    _bgmActive = false;
    try {
      await _bgmPlayer?.stop();
    } catch (_) {}
  }

  Future<void> pauseAll() async {
    try {
      await _bgmPlayer?.pause();
    } catch (_) {}
    _stopContinuousLoops();
  }

  Future<void> resumeBgmIfActive() async {
    if (_bgmActive && bgmEnabled) {
      try {
        await _bgmPlayer?.resume();
      } catch (_) {}
    }
  }

  void _stopContinuousLoops() {
    try {
      if (_enginePlaying) {
        _enginePlaying = false;
        _enginePlayer?.setVolume(0).catchError((_) {});
        _enginePlayer?.pause().catchError((_) {});
      }
      if (_screechPlaying) {
        _screechPlaying = false;
        _screechPlayer?.setVolume(0).catchError((_) {});
        _screechPlayer?.pause().catchError((_) {});
      }
    } catch (_) {}
  }

  void updateEngine({
    required double dt,
    required bool active,
    required double rpmRatio,
    required double speedNorm,
    required bool isBoosting,
    required double screechIntensity,
  }) {
    if (!_unlocked || !active || !sfxEnabled) {
      _stopContinuousLoops();
      return;
    }

    _engineThrottleSec += dt;
    if (_engineThrottleSec < 0.06) return;
    _engineThrottleSec = 0.0;

    final double rate =
        (0.66 + rpmRatio * 0.85 + speedNorm * 0.24 + (isBoosting ? 0.16 : 0.0))
            .clamp(0.55, 1.95);
    final double engVol =
        (0.14 + speedNorm * 0.22 + (isBoosting ? 0.08 : 0.0)).clamp(0.0, 0.48);

    try {
      final eng = _enginePlayer;
      if (eng != null) {
        if (!_enginePlaying) {
          _enginePlaying = true;
          eng.play(AssetSource('audio/engine_loop.wav'), volume: engVol).catchError((_) {});
        } else {
          eng.setVolume(engVol).catchError((_) {});
        }
        eng.setPlaybackRate(rate).catchError((_) {});
      }

      final scr = _screechPlayer;
      if (scr != null) {
        final double scrVol = (screechIntensity * 0.36).clamp(0.0, 0.38);
        if (scrVol > 0.02) {
          if (!_screechPlaying) {
            _screechPlaying = true;
            scr.play(AssetSource('audio/screech_loop.wav'), volume: scrVol).catchError((_) {});
          } else {
            scr.setVolume(scrVol).catchError((_) {});
          }
        } else if (_screechPlaying) {
          _screechPlaying = false;
          scr.setVolume(0).catchError((_) {});
          scr.pause().catchError((_) {});
        }
      }
    } catch (_) {}
  }

  void _playSfx(String assetName, {double volume = 0.65, double rate = 1.0}) {
    if (!_unlocked || !sfxEnabled || _sfxPool.isEmpty) return;
    final p = _sfxPool[_sfxPoolIdx];
    _sfxPoolIdx = (_sfxPoolIdx + 1) % _sfxPool.length;
    try {
      p.stop().then((_) async {
        await p.setPlaybackRate(rate);
        await p.play(AssetSource('audio/$assetName'), volume: volume);
      }).catchError((_) {});
    } catch (_) {}
  }

  void playUiClick() {
    unlock();
    _playSfx('ui_click.wav', volume: 0.52);
  }

  void playCountdown(bool isGo) {
    unlock();
    _playSfx(isGo ? 'countdown_go.wav' : 'countdown_beep.wav', volume: 0.72);
  }

  void playNearMiss(int combo) {
    final double rate = (1.0 + (combo - 1).clamp(0, 8) * 0.06);
    _playSfx('near_miss.wav', volume: 0.68, rate: rate);
  }

  void playOvertake() => _playSfx('overtake.wav', volume: 0.62);

  void playNitroIgnite() => _playSfx('nitro_ignite.wav', volume: 0.75);

  void playDriftBoost() => _playSfx('drift_boost.wav', volume: 0.7);

  void playCrash() => _playSfx('crash.wav', volume: 0.85);

  void playCheckpoint() => _playSfx('checkpoint.wav', volume: 0.74);

  void playLowTimeBeep() => _playSfx('low_time.wav', volume: 0.55);

  void playFinish(bool won) =>
      _playSfx(won ? 'finish_win.wav' : 'finish_lose.wav', volume: 0.76);

  // Native mobile haptics (safe no-op on Web, desktop, or uninitialized test bindings)
  void _haptic(Future<void> Function() fn) {
    if (kIsWeb) return;
    try {
      fn().catchError((_) {});
    } catch (_) {}
  }

  void hapticTap() => _haptic(HapticFeedback.selectionClick);

  void hapticDrift() => _haptic(HapticFeedback.lightImpact);

  void hapticNearMiss() => _haptic(HapticFeedback.lightImpact);

  void hapticBoost() => _haptic(HapticFeedback.mediumImpact);

  void hapticCrash() => _haptic(HapticFeedback.heavyImpact);

  void hapticCheckpoint() => _haptic(HapticFeedback.mediumImpact);

  void dispose() {
    try {
      _bgmPlayer?.dispose();
      _enginePlayer?.dispose();
      _screechPlayer?.dispose();
      for (final p in _sfxPool) {
        p.dispose();
      }
    } catch (_) {}
  }
}
