import 'dart:math' as math;
import 'dart:ui' show Color;

import 'audio/retro_audio.dart';
import 'palettes.dart';
import 'storage/persistence.dart';
import 'track.dart';
import 'types.dart';

const List<SpriteId> _sedanSprites = [
  SpriteId.sedanCyan,
  SpriteId.sedanAmber,
  SpriteId.sedanWhite,
  SpriteId.sedanCrimson,
];
const List<SpriteId> _hatchSprites = [SpriteId.hatchTeal, SpriteId.hatchOrange];
const List<SpriteId> _vanSprites = [SpriteId.vanSilver, SpriteId.vanBlue];
const List<SpriteId> _truckSprites = [SpriteId.truckWhite, SpriteId.truckDark];
const List<SpriteId> _oncomingSprites = [
  SpriteId.oncomingWhite,
  SpriteId.oncomingRed,
];

class _RivalStyle {
  final SpriteId sprite;
  final Color color;
  const _RivalStyle(this.sprite, this.color);
}

const List<_RivalStyle> _rivalStyles = [
  _RivalStyle(SpriteId.rivalCyan, Color(0xFF2AE8FF)),
  _RivalStyle(SpriteId.rivalYellow, Color(0xFFFFD93B)),
  _RivalStyle(SpriteId.rivalMagenta, Color(0xFFFF3EA5)),
  _RivalStyle(SpriteId.rivalLime, Color(0xFF4EF072)),
  _RivalStyle(SpriteId.rivalOrange, Color(0xFFFF822E)),
  _RivalStyle(SpriteId.rivalChrome, Color(0xFFE4EEFF)),
];

typedef ParticleSpawnCallback = void Function(
  ParticleBurstType type,
  double normX,
  double normY,
  Color colorA,
  Color colorB,
  int count,
);

class GameSimulation {
  final RetroAudio audio;
  final PersistenceStore? store;
  final math.Random _rng;
  ParticleSpawnCallback? onSpawnParticles;

  TrackData track;
  GameMode mode = GameMode.race;
  GamePhase phase = GamePhase.title;

  // Player kinematic state
  double playerZ = 0;
  double playerX = 0.25;
  double speed = 0;
  double steerVisual = 0;
  bool isBraking = false;
  bool isBoosting = false;
  bool isDrafting = false;
  double nitro = 45;
  double bounceVelX = 0;
  double invulnTimer = 0;
  double shakeTime = 0;
  double shakeMag = 0;
  double boostFlash = 0;
  double skyOffset = 0;
  double cityOffset = 0;
  double cloudOffset = 0;

  // Power Drift state
  bool isDrifting = false;
  int driftDir = 0; // -1 left, 1 right
  double driftDuration = 0;
  double driftCharge = 0; // 0..1
  double _driftSparkAccum = 0;
  double _offRoadSparkAccum = 0;

  // Race / Endless metrics
  double timeLeft = 36;
  double elapsedMs = 0;
  int score = 0;
  int combo = 0;
  double comboTimer = 0;
  int nearMisses = 0;
  int overtakes = 0;
  int place = 12;
  int totalRacers = raceRivalCount + 1;
  int endlessRank = 50;
  int finishTimeMs = 0;
  bool newRecord = false;

  // Countdown
  double countdownTimer = 0;
  int lastCountdownInt = 4;

  // Checkpoints & warnings
  int nextCheckpointIdx = 0;
  double _lowTimeBeepAccum = 0;

  // Entities & UI popups
  final List<RoadCar> cars = [];
  final List<FloatingPopup> popups = [];
  int _nextCarId = 1;
  double _lastTrafficSpawnZ = 0;
  double _nextEndlessRivalZ = 18000;

  HighScoreData highScores;
  double? oncomingWarningLane;
  int upcomingTurn = 0;
  RearThreat? closestRearRival;

  GameSimulation({
    required this.audio,
    this.store,
    int? seed,
    this.onSpawnParticles,
  })  : _rng = math.Random(seed ?? 19860812),
        highScores = store?.loadScores() ?? HighScoreData(),
        track = buildRaceTrack() {
    setupAttractDemo();
  }

  void setupAttractDemo() {
    phase = GamePhase.title;
    mode = GameMode.race;
    track = buildRaceTrack();
    playerZ = 6000;
    playerX = 0.25;
    speed = 8600;
    nitro = 62;
    isBoosting = false;
    isBraking = false;
    isDrafting = false;
    isDrifting = false;
    driftDir = 0;
    driftDuration = 0;
    driftCharge = 0;
    closestRearRival = null;
    cars.clear();
    popups.clear();
    _lastTrafficSpawnZ = playerZ + 4000;
    _spawnTrafficUpTo(playerZ + drawDistance * segmentLength);
    audio.updateEngine(
      dt: 0.016,
      active: false,
      rpmRatio: 0,
      speedNorm: 0,
      isBoosting: false,
      screechIntensity: 0,
    );
    _bucketCarsToSegments();
  }

  void startGame(GameMode newMode) {
    audio.unlock();
    audio.startBgm();
    mode = newMode;
    phase = GamePhase.countdown;
    track = newMode == GameMode.race ? buildRaceTrack() : buildEndlessTrack();

    playerZ = 4 * segmentLength;
    playerX = 0.25;
    speed = 0;
    steerVisual = 0;
    isBraking = false;
    isBoosting = false;
    isDrafting = false;
    isDrifting = false;
    driftDir = 0;
    driftDuration = 0;
    driftCharge = 0;
    nitro = 40;
    bounceVelX = 0;
    invulnTimer = 0;
    shakeTime = 0;
    shakeMag = 0;
    boostFlash = 0;
    skyOffset = 0;
    cityOffset = 0;
    cloudOffset = 0;

    timeLeft = newMode == GameMode.race ? 38.0 : 34.0;
    elapsedMs = 0;
    score = 0;
    combo = 0;
    comboTimer = 0;
    nearMisses = 0;
    overtakes = 0;
    totalRacers = newMode == GameMode.race ? raceRivalCount + 1 : 50;
    place = totalRacers;
    endlessRank = 50;
    finishTimeMs = 0;
    newRecord = false;
    nextCheckpointIdx = 0;
    _lowTimeBeepAccum = 0;
    closestRearRival = null;
    oncomingWarningLane = null;
    upcomingTurn = 0;

    countdownTimer = 2.65;
    lastCountdownInt = 4;

    cars.clear();
    popups.clear();
    _nextCarId = 1;
    _lastTrafficSpawnZ = playerZ + 22 * segmentLength;
    _nextEndlessRivalZ = playerZ + 85 * segmentLength;

    if (newMode == GameMode.race) {
      _spawnRaceRivals();
    } else {
      _spawnEndlessRival(playerZ + 45 * segmentLength);
      _spawnEndlessRival(playerZ + 95 * segmentLength);
    }

    _spawnTrafficUpTo(playerZ + (drawDistance + 40) * segmentLength);
    _bucketCarsToSegments();
  }

  void togglePause() {
    if (phase == GamePhase.playing) {
      phase = GamePhase.paused;
      audio.pauseAll();
      audio.playUiClick();
    } else if (phase == GamePhase.paused) {
      phase = GamePhase.playing;
      audio.resumeBgmIfActive();
      audio.playUiClick();
    }
  }

  void _spawnRaceRivals() {
    for (int i = 0; i < raceRivalCount; i++) {
      final int rankNum = raceRivalCount - i;
      final style = _rivalStyles[i % _rivalStyles.length];
      final int startSeg = 14 + i * 19 + (i > 6 ? (i - 6) * 10 : 0);
      final double lane = laneCenters[(i * 3 + 1) % 4];
      final double paceFactor = 0.68 + (i / (raceRivalCount - 1)) * 0.22;
      final double baseSpd = maxNormalSpeed * paceFactor;

      cars.add(RoadCar(
        id: _nextCarId++,
        kind: VehicleKind.rival,
        sprite: style.sprite,
        offset: lane,
        targetOffset: lane,
        z: startSeg * segmentLength,
        speed: baseSpd * 0.52,
        baseSpeed: baseSpd,
        width: 0.27,
        isRival: true,
        rivalNumber: rankNum,
        rivalColor: style.color,
        aiTimer: 0.6 + _rng.nextDouble() * 1.4,
      ));
    }
  }

  void _spawnEndlessRival(double zPos) {
    final style = _rivalStyles[_rng.nextInt(_rivalStyles.length)];
    final double lane = laneCenters[_rng.nextInt(4)];
    final double difficulty = math.min(0.18, overtakes * 0.006);
    final double baseSpd = maxNormalSpeed * (0.72 + difficulty + _rng.nextDouble() * 0.08);

    cars.add(RoadCar(
      id: _nextCarId++,
      kind: VehicleKind.rival,
      sprite: style.sprite,
      offset: lane,
      targetOffset: lane,
      z: zPos,
      speed: baseSpd,
      baseSpeed: baseSpd,
      width: 0.27,
      isRival: true,
      rivalNumber: math.max(1, endlessRank - 1),
      rivalColor: style.color,
      aiTimer: 0.8 + _rng.nextDouble() * 1.2,
    ));
  }

  void _spawnTrafficUpTo(double targetZ) {
    final double maxZ = track.totalLength - 18 * segmentLength;
    final double limitZ = math.min(targetZ, maxZ);

    while (_lastTrafficSpawnZ < limitZ) {
      final int segIdx = (_lastTrafficSpawnZ / segmentLength).floor().clamp(0, track.segments.length - 1);
      final seg = track.segments[segIdx];
      final double zone = seg.zone;

      final double distanceKm = _lastTrafficSpawnZ / (segmentLength * 50);
      final double densityBoost = math.min(0.45, distanceKm * 0.055 + zone * 0.06);
      final int gapSegments = math.max(8, (14 - densityBoost * 6 + _rng.nextDouble() * 4).round());

      final double roll = _rng.nextDouble();
      int clusterCount = 1;
      if (roll < 0.30 + densityBoost * 0.35) {
        clusterCount = 3;
      } else if (roll < 0.78 + densityBoost * 0.15) {
        clusterCount = 2;
      }

      final availableLanes = [0, 1, 2, 3];
      for (int c = 0; c < clusterCount; c++) {
        final int pick = _rng.nextInt(availableLanes.length);
        final int laneIdx = availableLanes.removeAt(pick);
        final double laneOffset = laneCenters[laneIdx];
        final double zJitter = (_rng.nextDouble() - 0.5) * 4 * segmentLength;
        final double spawnZ = _lastTrafficSpawnZ + zJitter;

        final bool tooClose = cars.any(
          (other) => (other.z - spawnZ).abs() < 11 * segmentLength && (other.offset - laneOffset).abs() < 0.35,
        );
        if (tooClose) continue;

        final bool allowOncoming = (zone >= 1.6 || distanceKm >= 1.8) && laneIdx == 0 && clusterCount <= 2;
        if (allowOncoming && _rng.nextDouble() < 0.28) {
          final SpriteId spr = _oncomingSprites[_rng.nextInt(_oncomingSprites.length)];
          cars.add(RoadCar(
            id: _nextCarId++,
            kind: VehicleKind.oncoming,
            sprite: spr,
            offset: laneOffset,
            targetOffset: laneOffset,
            z: spawnZ,
            speed: -6400 - _rng.nextDouble() * 1800,
            baseSpeed: -7200,
            width: 0.25,
            isRival: false,
            aiTimer: 99,
          ));
          continue;
        }

        final double typeRoll = _rng.nextDouble();
        VehicleKind kind = VehicleKind.sedan;
        SpriteId sprite;
        double baseSpd;
        double width = 0.26;

        if (typeRoll < 0.22 && laneIdx >= 1) {
          kind = VehicleKind.truck;
          sprite = _truckSprites[_rng.nextInt(_truckSprites.length)];
          baseSpd = 4200 + _rng.nextDouble() * 1100;
          width = 0.31;
        } else if (typeRoll < 0.44) {
          kind = VehicleKind.van;
          sprite = _vanSprites[_rng.nextInt(_vanSprites.length)];
          baseSpd = 5200 + _rng.nextDouble() * 1300;
          width = 0.28;
        } else if (typeRoll < 0.68) {
          kind = VehicleKind.hatch;
          sprite = _hatchSprites[_rng.nextInt(_hatchSprites.length)];
          baseSpd = 5800 + _rng.nextDouble() * 1500;
          width = 0.24;
        } else {
          kind = VehicleKind.sedan;
          sprite = _sedanSprites[_rng.nextInt(_sedanSprites.length)];
          baseSpd = 6200 + _rng.nextDouble() * 1700;
          width = 0.26;
        }

        cars.add(RoadCar(
          id: _nextCarId++,
          kind: kind,
          sprite: sprite,
          offset: laneOffset,
          targetOffset: laneOffset,
          z: spawnZ,
          speed: baseSpd,
          baseSpeed: baseSpd,
          width: width,
          isRival: false,
          aiTimer: 1.8 + _rng.nextDouble() * 3.5,
        ));
      }

      _lastTrafficSpawnZ += gapSegments * segmentLength;
    }
  }

  void addPopup(String text, Color color, {String? subtext, double scale = 1.0}) {
    popups.add(FloatingPopup(
      text: text,
      subtext: subtext,
      color: color,
      scale: scale,
    ));
    if (popups.length > 4) {
      popups.removeAt(0);
    }
  }

  void update(double dt, InputState input, SettingsState settings) {
    final double clampedDt = dt.clamp(0.001, 0.05);

    if (phase == GamePhase.paused) {
      return;
    }

    if (phase == GamePhase.title) {
      _updateAttract(clampedDt);
      return;
    }

    if (phase == GamePhase.countdown) {
      countdownTimer -= clampedDt;
      final int num = countdownTimer.ceil();
      if (num < lastCountdownInt && num >= 1 && num <= 3) {
        lastCountdownInt = num;
        audio.playCountdown(false);
      }
      final bool revving = input.gas || settings.autoGas;
      audio.updateEngine(
        dt: clampedDt,
        active: true,
        rpmRatio: revving ? 0.55 : 0.14,
        speedNorm: 0,
        isBoosting: false,
        screechIntensity: 0,
      );

      if (countdownTimer <= 0) {
        phase = GamePhase.playing;
        audio.playCountdown(true);
        addPopup('GO!!', const Color(0xFF4EFF8A), subtext: 'WEAVE & WIN!', scale: 1.25);
        audio.hapticTap();
      }
      _bucketCarsToSegments();
      return;
    }

    if (phase == GamePhase.finished || phase == GamePhase.gameover) {
      speed = math.max(0.0, speed - 5200 * clampedDt);
      playerZ += speed * clampedDt;
      isBoosting = false;
      isDrifting = false;
      _updatePopups(clampedDt);
      _updateParallax(clampedDt);
      audio.updateEngine(
        dt: clampedDt,
        active: false,
        rpmRatio: 0,
        speedNorm: 0,
        isBoosting: false,
        screechIntensity: 0,
      );
      _bucketCarsToSegments();
      return;
    }

    // --- ACTIVE GAMEPLAY ---
    elapsedMs += clampedDt * 1000;

    if (mode == GameMode.endless) {
      final double remaining = track.totalLength - playerZ;
      if (remaining < (drawDistance + 220) * segmentLength) {
        appendEndlessChunk(track);
      }
    }

    timeLeft = math.max(0.0, timeLeft - clampedDt);
    if (timeLeft > 0 && timeLeft <= 8.0) {
      _lowTimeBeepAccum += clampedDt;
      if (_lowTimeBeepAccum >= 1.0) {
        _lowTimeBeepAccum -= 1.0;
        audio.playLowTimeBeep();
      }
    } else {
      _lowTimeBeepAccum = 0;
    }

    if (timeLeft <= 0) {
      _triggerGameOver();
      return;
    }

    if (invulnTimer > 0) invulnTimer = math.max(0.0, invulnTimer - clampedDt);
    if (shakeTime > 0) shakeTime = math.max(0.0, shakeTime - clampedDt);
    if (boostFlash > 0) boostFlash = math.max(0.0, boostFlash - clampedDt);
    if (comboTimer > 0) {
      comboTimer -= clampedDt;
      if (comboTimer <= 0) combo = 0;
    }

    final int segIdx = getPlayerSegmentIndex();
    final curSeg = track.segments[segIdx];

    double steerInput = input.steerAxis;
    if (steerInput.abs() < 0.01) {
      steerInput = (input.right ? 1.0 : 0.0) - (input.left ? 1.0 : 0.0);
    }

    final bool gasActive = (input.gas || settings.autoGas) && !input.brake;
    isBraking = input.brake;

    // --- POWER DRIFT SYSTEM ---
    final bool canInitiateBrakeDrift =
        input.brake && steerInput.abs() > 0.35 && speed > maxNormalSpeed * 0.56;
    final bool hardCornerCarve =
        curSeg.curve.abs() >= 2.2 &&
        steerInput * curSeg.curve > 0.15 &&
        speed > maxNormalSpeed * 0.68 &&
        !isBoosting;
    final bool keepExistingDrift =
        isDrifting &&
        speed > maxNormalSpeed * 0.45 &&
        (steerInput * driftDir > 0.1 || (input.brake && steerInput.abs() > 0.2));

    if (!isDrifting && (canInitiateBrakeDrift || hardCornerCarve)) {
      isDrifting = true;
      driftDir = steerInput >= 0 ? 1 : -1;
      driftDuration = 0;
      driftCharge = 0;
      audio.hapticDrift();
    } else if (isDrifting && keepExistingDrift) {
      driftDuration += clampedDt;
      driftCharge = (driftDuration / 0.65).clamp(0.0, 1.0);
      nitro = math.min(100.0, nitro + 22.0 * clampedDt);
      _driftSparkAccum += clampedDt;
      if (_driftSparkAccum >= 0.045) {
        _driftSparkAccum = 0;
        onSpawnParticles?.call(
          ParticleBurstType.drift,
          0.5 + driftDir * 0.08,
          0.86,
          driftCharge >= 1.0 ? const Color(0xFF36EEFF) : const Color(0xFFFFAE34),
          const Color(0xFFFF4688),
          2,
        );
      }
    } else if (isDrifting) {
      // Drift exit: reward charged drift!
      if (driftDuration >= 0.65) {
        speed = math.min(maxBoostSpeed, speed + 650);
        score += 120;
        nitro = math.min(100.0, nitro + 6.0);
        audio.playDriftBoost();
        audio.hapticBoost();
        addPopup('DRIFT BOOST!', const Color(0xFF36EEFF), subtext: '+120  +N2O', scale: 1.05);
      }
      isDrifting = false;
      driftDir = 0;
      driftDuration = 0;
      driftCharge = 0;
    }

    // Nitro Boost activation & drain
    final bool wantsBoost = input.boost && !input.brake;
    if (wantsBoost && !isBoosting && nitro >= 15) {
      isBoosting = true;
      isDrifting = false;
      driftDir = 0;
      driftDuration = 0;
      driftCharge = 0;
      boostFlash = 0.25;
      shakeTime = math.max(shakeTime, 0.14);
      shakeMag = math.max(shakeMag, 2.2);
      audio.playNitroIgnite();
      audio.hapticBoost();
    }
    if (isBoosting) {
      if (!wantsBoost || nitro <= 0) {
        isBoosting = false;
      } else {
        nitro = math.max(0.0, nitro - 29 * clampedDt);
        if (nitro <= 0.01) isBoosting = false;
      }
    }

    // Target speed & acceleration curve
    final bool offRoad = playerX.abs() > 1.04;
    final double maxSpd = isBoosting
        ? maxBoostSpeed
        : isDrafting
            ? maxNormalSpeed * 1.06
            : maxNormalSpeed;

    if (isBoosting) {
      speed += 9800 * clampedDt;
    } else if (isDrifting && input.brake) {
      // Arcade Power Drift brakes softly to a ~188 km/h sliding floor instead of killing momentum
      const double driftFloor = 8400.0;
      if (speed > driftFloor) {
        speed = math.max(driftFloor, speed - 4400 * clampedDt);
      }
    } else if (gasActive) {
      final double ratio = speed / maxNormalSpeed;
      final double accel = ratio < 0.45 ? 7400 : ratio < 0.78 ? 5200 : 3200;
      speed += (accel + (isDrafting ? 1100 : 0)) * clampedDt;
    } else if (input.brake) {
      speed -= 13500 * clampedDt;
    } else {
      speed -= 2800 * clampedDt;
    }

    if (offRoad && speed > 4200) {
      speed -= (isBoosting ? 4200 : 7600) * clampedDt;
      _offRoadSparkAccum += clampedDt;
      if (_offRoadSparkAccum >= 0.05) {
        _offRoadSparkAccum = 0;
        onSpawnParticles?.call(
          ParticleBurstType.gravel,
          0.5 + (playerX > 0 ? 0.12 : -0.12),
          0.86,
          const Color(0xFFFF9C44),
          const Color(0xFFC87248),
          2,
        );
      }
    }

    speed = speed.clamp(0.0, maxSpd);

    // Steering + centrifugal pull (Power Drift cuts outward pull by 75% & gives controlled 0.92 slide grip!)
    final double speedPct = (speed / maxNormalSpeed).clamp(0.0, 1.0);
    final double gripMult = isDrifting ? 0.92 : 1.0;
    final double steerRate = 2.05 * gripMult * (0.35 + 0.65 * speedPct);
    final double dx = steerInput * steerRate * clampedDt;
    final double centMult = isDrifting ? 0.25 : 1.0;
    final double centrifugal = curSeg.curve * 0.29 * centMult * speedPct * speedPct * clampedDt;

    playerX += dx - centrifugal + bounceVelX * clampedDt;
    bounceVelX *= math.pow(0.015, clampedDt).toDouble();
    playerX = playerX.clamp(-1.42, 1.42);

    // Smooth visual lean (-1..1 normally, pushed past +/-1.35 during Power Drift!)
    final double targetLean = isDrifting ? driftDir * 1.45 : steerInput;
    steerVisual += (targetLean - steerVisual) * math.min(1.0, clampedDt * 14);

    // Advance forward
    final double prevZ = playerZ;
    playerZ += speed * clampedDt;

    score += ((speed * clampedDt) * 0.032 * (isBoosting ? 1.5 : isDrifting ? 1.25 : 1.0)).round();

    if (!isBoosting && speedPct > 0.72) {
      nitro = math.min(100.0, nitro + 1.8 * clampedDt);
    }

    _updateParallax(clampedDt);

    _spawnTrafficUpTo(playerZ + (drawDistance + 45) * segmentLength);
    if (mode == GameMode.endless && playerZ + 115 * segmentLength > _nextEndlessRivalZ) {
      _spawnEndlessRival(_nextEndlessRivalZ);
      _nextEndlessRivalZ += (52 + _rng.nextInt(28)) * segmentLength;
    }

    _updateVehicles(clampedDt, prevZ);
    _checkCheckpointsAndFinish();
    _updateRanking();
    _scanRoadAhead(segIdx);
    _updatePopups(clampedDt);

    final (:gear, :rpmRatio) = computeGearAndRpm();
    final double driftScreech = isDrifting ? 0.85 : 0.0;
    final double cornerSlip = speedPct > 0.55 && steerInput.abs() > 0.5 && curSeg.curve.abs() > 1.8
        ? math.min(1.0, (curSeg.curve.abs() - 1.5) * 0.4)
        : 0.0;
    final double brakeSlip = (input.brake && !isDrifting && speedPct > 0.5) ? 0.55 : 0.0;
    audio.updateEngine(
      dt: clampedDt,
      active: true,
      rpmRatio: rpmRatio,
      speedNorm: speedPct,
      isBoosting: isBoosting,
      screechIntensity: math.max(driftScreech, math.max(cornerSlip, brakeSlip)),
    );

    _bucketCarsToSegments();
  }

  void _updateAttract(double dt) {
    final int segIdx = getPlayerSegmentIndex();
    final seg = track.segments[segIdx];
    speed = 8800;
    playerZ += speed * dt;
    if (playerZ > (track.finishSegment - 150) * segmentLength) {
      playerZ = 4000;
      cars.clear();
      _lastTrafficSpawnZ = playerZ + 20 * segmentLength;
    }

    double targetX = 0.25;
    for (final car in cars) {
      final double dz = car.z - playerZ;
      if (dz > 0 && dz < 28 * segmentLength && (car.offset - targetX).abs() < 0.42) {
        targetX = car.offset > 0 ? -0.25 : 0.75;
        break;
      }
    }
    final double diff = targetX - playerX;
    playerX += diff.sign * math.min(diff.abs(), 1.2 * dt);
    steerVisual += ((diff * 2.5 - seg.curve * 0.2).clamp(-1.0, 1.0) - steerVisual) * math.min(1.0, dt * 8);

    _updateParallax(dt);
    _spawnTrafficUpTo(playerZ + (drawDistance + 25) * segmentLength);

    for (int i = cars.length - 1; i >= 0; i--) {
      final c = cars[i];
      c.z += c.speed * dt;
      if (c.z < playerZ - 16 * segmentLength || c.z > track.totalLength - 4 * segmentLength) {
        cars.removeAt(i);
      }
    }
    _bucketCarsToSegments();
  }

  void _updateParallax(double dt) {
    final int segIdx = getPlayerSegmentIndex();
    final curSeg = track.segments[segIdx];
    final double speedFactor = (speed / maxNormalSpeed) * dt;
    skyOffset += curSeg.curve * speedFactor * 26;
    cityOffset += curSeg.curve * speedFactor * 52;
    cloudOffset += curSeg.curve * speedFactor * 18 + dt * 4.5;
  }

  void _updateVehicles(double dt, double prevPlayerZ) {
    isDrafting = false;
    double? warningLane;
    RearThreat? nearestRear;
    double nearestRearDz = double.infinity;
    const double playerWidth = 0.27;

    for (int i = cars.length - 1; i >= 0; i--) {
      final car = cars[i];
      if (car.hitCooldown > 0) car.hitCooldown -= dt;

      if (car.isRival) {
        if (mode == GameMode.race) {
          final double distAhead = car.z - playerZ;
          double targetSpd = car.baseSpeed;
          if (distAhead > 110 * segmentLength) {
            targetSpd *= 0.86;
          } else if (distAhead < -35 * segmentLength) {
            targetSpd *= 1.07;
          }
          car.speed += (targetSpd - car.speed) * math.min(1.0, dt * 2.5);
        }

        car.aiTimer -= dt;
        if (car.aiTimer <= 0) {
          car.aiTimer = 0.35 + _rng.nextDouble() * 0.4;
          final bool blocked = cars.any(
            (other) =>
                !identical(other, car) &&
                other.z > car.z &&
                other.z - car.z < 20 * segmentLength &&
                (other.offset - car.offset).abs() < 0.38,
          );
          if (blocked) {
            final bestLane = _findOpenLane(car, car.z, 22 * segmentLength);
            if (bestLane != null) car.targetOffset = bestLane;
          }
        }
        car.offset += (car.targetOffset - car.offset) * math.min(1.0, dt * 4.5);
      } else if (car.kind != VehicleKind.oncoming) {
        car.aiTimer -= dt;
        if (car.turnSignal != 0) {
          car.signalTimer -= dt;
          if (car.signalTimer <= 0) {
            final double diff = car.targetOffset - car.offset;
            if (diff.abs() < 0.02) {
              car.offset = car.targetOffset;
              car.turnSignal = 0;
              car.aiTimer = 3.5 + _rng.nextDouble() * 4.0;
            } else {
              car.offset += diff.sign * math.min(diff.abs(), 0.72 * dt);
            }
          }
        } else if (car.aiTimer <= 0) {
          car.aiTimer = 2.8 + _rng.nextDouble() * 4.5;
          final double dzAhead = car.z - playerZ;
          if (dzAhead > 26 * segmentLength && dzAhead < 85 * segmentLength && _rng.nextDouble() < 0.26) {
            int curLaneIdx = 0;
            for (int k = 1; k < laneCenters.length; k++) {
              if ((laneCenters[k] - car.offset).abs() < (laneCenters[curLaneIdx] - car.offset).abs()) {
                curLaneIdx = k;
              }
            }
            final candidates = <int>[];
            if (curLaneIdx > 1) candidates.add(curLaneIdx - 1);
            if (curLaneIdx < 3) candidates.add(curLaneIdx + 1);
            if (candidates.isNotEmpty) {
              final int targetIdx = candidates[_rng.nextInt(candidates.length)];
              final double targetOff = laneCenters[targetIdx];
              final bool laneClear = !cars.any(
                (other) =>
                    !identical(other, car) &&
                    (other.z - car.z).abs() < 16 * segmentLength &&
                    (other.offset - targetOff).abs() < 0.36,
              );
              if (laneClear) {
                car.targetOffset = targetOff;
                car.turnSignal = targetOff > car.offset ? 1 : -1;
                car.signalTimer = 1.1;
              }
            }
          }
        }
      }

      final double prevCarZ = car.z;
      car.z += car.speed * dt;

      if (!car.isRival) {
        if (car.z < playerZ - 18 * segmentLength || car.z > track.totalLength - 4 * segmentLength) {
          cars.removeAt(i);
          continue;
        }
      } else if (mode == GameMode.endless && car.z < playerZ - 35 * segmentLength) {
        cars.removeAt(i);
        continue;
      } else if (mode == GameMode.race) {
        car.z = math.min(car.z, (track.finishSegment + 35) * segmentLength);
      }

      final double dz = car.z - playerZ;
      final double latDist = (car.offset - playerX).abs();

      // Rearview rival proximity radar (1.2 to 24 segments behind player -> ~5m to ~96m)
      if (car.isRival && dz < -1.2 * segmentLength && dz > -24 * segmentLength) {
        final double behindDist = -dz;
        if (behindDist < nearestRearDz) {
          nearestRearDz = behindDist;
          nearestRear = RearThreat(
            rivalNumber: car.rivalNumber ?? 1,
            color: car.rivalColor ?? const Color(0xFF2AE8FF),
            laneOffset: car.offset,
            distanceMeters: math.max(2, (behindDist / 50.0).round()),
          );
        }
      }

      if (car.kind == VehicleKind.oncoming && dz > 8 * segmentLength && dz < 72 * segmentLength) {
        warningLane = car.offset;
      }

      // Slipstream Drafting
      if (!car.isRival &&
          car.kind != VehicleKind.oncoming &&
          dz > 1.6 * segmentLength &&
          dz < 17 * segmentLength &&
          latDist < 0.25 &&
          speed > 7200) {
        isDrafting = true;
        nitro = math.min(100.0, nitro + 14 * dt);
      } else if (car.isRival &&
          dz > 1.6 * segmentLength &&
          dz < 19 * segmentLength &&
          latDist < 0.26 &&
          speed > 7200) {
        isDrafting = true;
        nitro = math.min(100.0, nitro + 18 * dt);
      }

      final bool hitZ = dz.abs() < segmentLength * 1.12;
      final bool hitX = latDist < (car.width + playerWidth) * 0.82;
      if (hitZ && hitX && invulnTimer <= 0 && car.hitCooldown <= 0) {
        _handleCollision(car);
        continue;
      }

      final bool crossedBehind =
          prevCarZ >= prevPlayerZ - segmentLength * 0.4 && car.z < playerZ - segmentLength * 0.4;
      if (crossedBehind &&
          !car.nearMissed &&
          car.hitCooldown <= 0 &&
          speed > 5800 &&
          latDist < car.width + playerWidth + 0.34) {
        car.nearMissed = true;
        nearMisses += 1;
        combo += 1;
        comboTimer = 4.2;

        final bool isOncoming = car.kind == VehicleKind.oncoming;
        final double nitroGain = isOncoming ? 26.0 : 15.0;
        final int pts = (isOncoming ? 350 : 150) * combo;
        nitro = math.min(100.0, nitro + nitroGain);
        score += pts;

        audio.playNearMiss(combo);
        audio.hapticNearMiss();
        addPopup(
          isOncoming ? 'ONCOMING DODGE! x$combo' : 'NEAR MISS! x$combo',
          isOncoming ? const Color(0xFFFF52B8) : const Color(0xFF3CF0FF),
          subtext: '+$pts  +NITRO',
          scale: isOncoming ? 1.15 : 1.0,
        );
      }

      if (car.isRival && !car.passedByPlayer && car.z < playerZ - segmentLength) {
        car.passedByPlayer = true;
        overtakes += 1;
        if (mode == GameMode.endless) {
          endlessRank = math.max(1, endlessRank - 1);
          score += 500;
          nitro = math.min(100.0, nitro + 12);
          audio.playOvertake();
          addPopup('RIVAL PASSED!', const Color(0xFFFFE248), subtext: 'RANK #$endlessRank  +500', scale: 1.05);
        } else {
          score += 300;
          audio.playOvertake();
        }
      } else if (car.isRival && car.passedByPlayer && car.z > playerZ + 2 * segmentLength) {
        car.passedByPlayer = false;
      }
    }

    oncomingWarningLane = warningLane;
    closestRearRival = nearestRear;
  }

  double? _findOpenLane(RoadCar self, double zPos, double lookAhead) {
    for (final lane in laneCenters) {
      if ((lane - self.offset).abs() < 0.1) continue;
      final bool busy = cars.any(
        (other) =>
            !identical(other, self) &&
            other.z > zPos - 6 * segmentLength &&
            other.z < zPos + lookAhead &&
            (other.offset - lane).abs() < 0.38,
      );
      if (!busy) return lane;
    }
    return null;
  }

  void _handleCollision(RoadCar car) {
    final double pushDir = playerX >= car.offset ? 1.0 : -1.0;
    bounceVelX = pushDir * 2.9;
    final bool isOncoming = car.kind == VehicleKind.oncoming;
    speed = math.max(2200.0, speed * (isOncoming ? 0.36 : 0.52));
    isBoosting = false;
    isDrifting = false;
    driftDir = 0;
    driftDuration = 0;
    driftCharge = 0;
    invulnTimer = 0.78;
    car.hitCooldown = 1.0;
    shakeTime = 0.28;
    shakeMag = isOncoming ? 6.0 : 4.2;
    combo = 0;
    comboTimer = 0;

    onSpawnParticles?.call(
      ParticleBurstType.spark,
      0.5 - pushDir * 0.08,
      0.84,
      const Color(0xFFFFB834),
      const Color(0xFFFFFFFF),
      16,
    );
    audio.playCrash();
    audio.hapticCrash();
    addPopup(
      isOncoming ? 'HEAD-ON IMPACT!' : 'IMPACT!',
      const Color(0xFFFF4860),
      subtext: 'SPEED LOST',
      scale: 1.05,
    );
  }

  void _checkCheckpointsAndFinish() {
    final int segIdx = getPlayerSegmentIndex();

    final cpList = track.checkpointSegments;
    if (nextCheckpointIdx < cpList.length && segIdx >= cpList[nextCheckpointIdx]) {
      final int cpNum = nextCheckpointIdx + 1;
      nextCheckpointIdx += 1;

      final int bonusSec = mode == GameMode.race
          ? math.max(16, 21 - cpNum)
          : math.max(12, 18 - (cpNum ~/ 2));

      timeLeft = math.min(99.0, timeLeft + bonusSec);
      nitro = math.min(100.0, nitro + 22);
      score += 1000;
      audio.playCheckpoint();
      audio.hapticCheckpoint();

      final String zoneName = samplePalette(track.segments[segIdx].zone).name;
      addPopup('CHECKPOINT! +${bonusSec}s', const Color(0xFF4EFF9C), subtext: zoneName, scale: 1.2);
    }

    if (mode == GameMode.race && segIdx >= track.finishSegment) {
      finishTimeMs = elapsedMs.round();
      phase = GamePhase.finished;
      _updateRanking();

      final int placeBonus = math.max(0, (13 - place) * 500);
      final int timeBonus = (timeLeft * 120).round();
      score += placeBonus + timeBonus;

      bool isNew = false;
      if (highScores.bestRacePlace == null || place < highScores.bestRacePlace!) {
        highScores.bestRacePlace = place;
        isNew = true;
      }
      if (place <= 3 && (highScores.bestRaceTimeMs == null || finishTimeMs < highScores.bestRaceTimeMs!)) {
        highScores.bestRaceTimeMs = finishTimeMs;
        isNew = true;
      }
      if (score > highScores.bestRaceScore) {
        highScores.bestRaceScore = score;
        isNew = true;
      }
      newRecord = isNew;
      if (isNew) {
        store?.saveScores(highScores);
      }

      final bool won = place <= 3;
      audio.playFinish(won);
      if (won) {
        audio.hapticCheckpoint();
      } else {
        audio.hapticCrash();
      }
    }
  }

  void _triggerGameOver() {
    phase = GamePhase.gameover;
    finishTimeMs = elapsedMs.round();

    if (mode == GameMode.endless) {
      final double distKm = getDistanceKm();
      bool isNew = false;
      if (distKm > highScores.bestEndlessDistanceKm) {
        highScores.bestEndlessDistanceKm = double.parse(distKm.toStringAsFixed(2));
        isNew = true;
      }
      if (score > highScores.bestEndlessScore) {
        highScores.bestEndlessScore = score;
        isNew = true;
      }
      if (endlessRank < highScores.bestEndlessRank) {
        highScores.bestEndlessRank = endlessRank;
        isNew = true;
      }
      newRecord = isNew;
      if (isNew) {
        store?.saveScores(highScores);
      }
    }

    audio.playFinish(false);
    audio.hapticCrash();
  }

  void _updateRanking() {
    if (mode == GameMode.race) {
      int ahead = 0;
      for (final car in cars) {
        if (car.isRival && car.z > playerZ) ahead += 1;
      }
      place = ahead + 1;
    } else {
      place = endlessRank;
    }
  }

  void _scanRoadAhead(int segIdx) {
    double curveSum = 0;
    final segs = track.segments;
    for (int i = 10; i < 44; i++) {
      if (segIdx + i >= segs.length) break;
      curveSum += segs[segIdx + i].curve;
    }
    if (curveSum > 76) {
      upcomingTurn = 2;
    } else if (curveSum > 36) {
      upcomingTurn = 1;
    } else if (curveSum < -76) {
      upcomingTurn = -2;
    } else if (curveSum < -36) {
      upcomingTurn = -1;
    } else {
      upcomingTurn = 0;
    }
  }

  void _updatePopups(double dt) {
    for (int i = popups.length - 1; i >= 0; i--) {
      final pop = popups[i];
      pop.life -= dt;
      pop.yOffset -= 18 * dt;
      if (pop.life <= 0) {
        popups.removeAt(i);
      }
    }
  }

  void _bucketCarsToSegments() {
    final int baseIdx = getPlayerSegmentIndex();
    final int startClear = math.max(0, baseIdx - 20);
    final int endClear = math.min(track.segments.length - 1, baseIdx + drawDistance + 25);
    for (int i = startClear; i <= endClear; i++) {
      track.segments[i].cars.clear();
    }

    for (final car in cars) {
      final int idx = (car.z / segmentLength).floor();
      if (idx >= startClear && idx <= endClear) {
        track.segments[idx].cars.add(car);
      }
    }
  }

  int getPlayerSegmentIndex() {
    return (playerZ / segmentLength).floor().clamp(0, track.segments.length - 1);
  }

  double getDistanceKm() {
    return math.max(0.0, (playerZ - 4 * segmentLength) / (segmentLength * 50));
  }

  ({int gear, double rpmRatio}) computeGearAndRpm() {
    final double kmh = speed * unitsToKmh;
    const thresholds = [0.0, 68.0, 128.0, 188.0, 248.0, 375.0];
    int gear = 1;
    for (int g = 1; g <= 5; g++) {
      if (kmh >= thresholds[g - 1]) gear = g;
    }
    final double low = thresholds[gear - 1];
    final double high = thresholds[gear];
    final double rpmRatio = (0.24 + ((kmh - low) / math.max(1.0, high - low)) * 0.76).clamp(0.12, 1.0);
    return (gear: gear, rpmRatio: rpmRatio);
  }

  HudSnapshot getHudSnapshot() {
    final int segIdx = getPlayerSegmentIndex();
    final curSeg = track.segments[segIdx];
    final (:gear, :rpmRatio) = computeGearAndRpm();
    final double progress = mode == GameMode.race
        ? (segIdx / math.max(1, track.finishSegment)).clamp(0.0, 1.0)
        : 0.0;

    return HudSnapshot(
      phase: phase,
      mode: mode,
      speedKmh: (speed * unitsToKmh).round(),
      rpmRatio: rpmRatio,
      gear: gear,
      nitro: nitro,
      isBoosting: isBoosting,
      isDrifting: isDrifting,
      driftCharge: driftCharge,
      nitroReady: nitro >= 15,
      timeLeft: timeLeft,
      place: place,
      totalRacers: totalRacers,
      distanceKm: getDistanceKm(),
      progress: progress,
      score: score,
      combo: combo,
      overtakes: overtakes,
      nearMisses: nearMisses,
      zoneName: samplePalette(curSeg.zone).name,
      countdownValue: math.max(0, countdownTimer.ceil()),
      oncomingWarningLane: oncomingWarningLane,
      upcomingTurn: upcomingTurn,
      finishTimeMs: finishTimeMs,
      newRecord: newRecord,
    );
  }
}
