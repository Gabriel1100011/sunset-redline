import 'package:shared_preferences/shared_preferences.dart';
import '../types.dart';

class PersistenceStore {
  static const _kBestRaceTimeMs = 'sr_best_race_time_ms';
  static const _kBestRacePlace = 'sr_best_race_place';
  static const _kBestRaceScore = 'sr_best_race_score';
  static const _kBestEndlessKm = 'sr_best_endless_km';
  static const _kBestEndlessScore = 'sr_best_endless_score';
  static const _kBestEndlessRank = 'sr_best_endless_rank';

  static const _kAutoGas = 'sr_auto_gas';
  static const _kSfxEnabled = 'sr_sfx_enabled';
  static const _kBgmEnabled = 'sr_bgm_enabled';
  static const _kCrtEnabled = 'sr_crt_enabled';

  SharedPreferences? _prefs;

  Future<void> init() async {
    try {
      _prefs = await SharedPreferences.getInstance();
    } catch (_) {
      _prefs = null;
    }
  }

  HighScoreData loadScores() {
    final p = _prefs;
    if (p == null) return HighScoreData();
    try {
      return HighScoreData(
        bestRaceTimeMs: p.getInt(_kBestRaceTimeMs),
        bestRacePlace: p.getInt(_kBestRacePlace),
        bestRaceScore: p.getInt(_kBestRaceScore) ?? 0,
        bestEndlessDistanceKm: p.getDouble(_kBestEndlessKm) ?? 0.0,
        bestEndlessScore: p.getInt(_kBestEndlessScore) ?? 0,
        bestEndlessRank: p.getInt(_kBestEndlessRank) ?? 50,
      );
    } catch (_) {
      return HighScoreData();
    }
  }

  Future<void> saveScores(HighScoreData scores) async {
    final p = _prefs;
    if (p == null) return;
    try {
      if (scores.bestRaceTimeMs != null) {
        await p.setInt(_kBestRaceTimeMs, scores.bestRaceTimeMs!);
      }
      if (scores.bestRacePlace != null) {
        await p.setInt(_kBestRacePlace, scores.bestRacePlace!);
      }
      await p.setInt(_kBestRaceScore, scores.bestRaceScore);
      await p.setDouble(_kBestEndlessKm, scores.bestEndlessDistanceKm);
      await p.setInt(_kBestEndlessScore, scores.bestEndlessScore);
      await p.setInt(_kBestEndlessRank, scores.bestEndlessRank);
    } catch (_) {
      // Ignore storage write failure
    }
  }

  SettingsState loadSettings() {
    final p = _prefs;
    if (p == null) return const SettingsState();
    try {
      return SettingsState(
        autoGas: p.getBool(_kAutoGas) ?? false,
        sfxEnabled: p.getBool(_kSfxEnabled) ?? true,
        bgmEnabled: p.getBool(_kBgmEnabled) ?? true,
        crtEnabled: p.getBool(_kCrtEnabled) ?? true,
      );
    } catch (_) {
      return const SettingsState();
    }
  }

  Future<void> saveSettings(SettingsState s) async {
    final p = _prefs;
    if (p == null) return;
    try {
      await p.setBool(_kAutoGas, s.autoGas);
      await p.setBool(_kSfxEnabled, s.sfxEnabled);
      await p.setBool(_kBgmEnabled, s.bgmEnabled);
      await p.setBool(_kCrtEnabled, s.crtEnabled);
    } catch (_) {
      // Ignore
    }
  }
}
