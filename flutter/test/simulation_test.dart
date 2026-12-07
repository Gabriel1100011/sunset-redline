import 'dart:ui' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:sunset_redline/game/audio/retro_audio.dart';
import 'package:sunset_redline/game/simulation.dart';
import 'package:sunset_redline/game/track.dart';
import 'package:sunset_redline/game/types.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Track generation', () {
    test('buildRaceTrack creates 3 checkpoints, finish line, 4 zones, and map bounds', () {
      final track = buildRaceTrack();
      expect(track.mode, GameMode.race);
      expect(track.checkpointSegments.length, 3);
      expect(track.finishSegment, greaterThan(track.checkpointSegments.last));
      expect(track.segments[track.finishSegment].isFinish, isTrue);
      expect(track.mapMaxX - track.mapMinX, greaterThan(1.0));
      expect(track.mapMaxY - track.mapMinY, greaterThan(1.0));

      final double maxZone = track.segments.map((s) => s.zone).reduce((a, b) => a > b ? a : b);
      expect(maxZone, greaterThan(3.8));
    });

    test('buildEndlessTrack dynamically appends chunks as player advances', () {
      final track = buildEndlessTrack();
      final int initialSegs = track.segments.length;
      expect(track.mode, GameMode.endless);
      expect(track.checkpointSegments.isNotEmpty, isTrue);

      appendEndlessChunk(track);
      expect(track.segments.length, greaterThan(initialSegs));
    });
  });

  group('GameSimulation driving & new mechanics', () {
    late GameSimulation sim;

    setUp(() {
      sim = GameSimulation(audio: RetroAudio(), seed: 42);
      sim.startGame(GameMode.race);
      // Fast-forward countdown
      for (int i = 0; i < 65; i++) {
        sim.update(0.05, InputState.empty, const SettingsState());
      }
      expect(sim.phase, GamePhase.playing);
    });

    test('accelerates cleanly, brakes, and Nitro boost reaches ~365 km/h', () {
      for (int i = 0; i < 80; i++) {
        sim.update(0.05, const InputState(gas: true), const SettingsState());
      }
      final int normalKmh = (sim.speed * unitsToKmh).round();
      expect(normalKmh, inInclusiveRange(285, 300));

      // Clear any cars immediately ahead to isolate pure boost speed
      sim.cars.clear();
      sim.nitro = 100;
      for (int i = 0; i < 25; i++) {
        sim.update(0.05, const InputState(gas: true, boost: true), const SettingsState());
      }
      final int boostKmh = (sim.speed * unitsToKmh).round();
      expect(boostKmh, greaterThanOrEqualTo(355));
      expect(sim.isBoosting, isTrue);

      // Braking drops speed sharply when straight
      for (int i = 0; i < 30; i++) {
        sim.update(0.05, const InputState(brake: true), const SettingsState());
      }
      expect(sim.speed, lessThan(4000));
    });

    test('Power Drift activates on brake+steer, charges Nitro, and fires DRIFT BOOST on exit', () {
      sim.cars.clear();
      sim.playerX = -0.85;
      sim.speed = maxNormalSpeed * 0.9;
      sim.nitro = 10;
      final double startNitro = sim.nitro;

      // Hold brake + right steer for 0.8s (16 steps * 0.05s)
      for (int i = 0; i < 16; i++) {
        sim.update(
          0.05,
          const InputState(right: true, brake: true, steerAxis: 1.0),
          const SettingsState(),
        );
      }

      expect(sim.isDrifting, isTrue);
      expect(sim.driftDir, 1);
      expect(sim.driftCharge, closeTo(1.0, 0.01));
      expect(sim.nitro, greaterThan(startNitro + 12.0));
      // Speed stays above drift floor instead of stopping
      expect(sim.speed, greaterThanOrEqualTo(8300));

      final int scoreBeforeExit = sim.score;
      // Release brake + steer to exit drift and trigger DRIFT BOOST!
      sim.update(0.05, const InputState(gas: true), const SettingsState());

      expect(sim.isDrifting, isFalse);
      expect(sim.score, greaterThan(scoreBeforeExit + 100));
      expect(sim.popups.any((p) => p.text == 'DRIFT BOOST!'), isTrue);
    });

    test('Rival Proximity Radar detects closest rival approaching from behind', () {
      sim.cars.clear();
      sim.playerX = 0.25;
      sim.playerZ = 5000;

      sim.cars.add(RoadCar(
        id: 99,
        kind: VehicleKind.rival,
        sprite: SpriteId.rivalCyan,
        offset: -0.25,
        targetOffset: -0.25,
        z: 5000 - 4 * segmentLength, // 800 units behind -> 16m
        speed: 9000,
        baseSpeed: 9000,
        width: 0.27,
        isRival: true,
        rivalNumber: 5,
        rivalColor: const Color(0xFF2AE8FF),
        aiTimer: 1.0,
      ));

      sim.update(0.016, const InputState(gas: true), const SettingsState());

      expect(sim.closestRearRival, isNotNull);
      expect(sim.closestRearRival!.rivalNumber, 5);
      expect(sim.closestRearRival!.laneOffset, -0.25);
      expect(sim.closestRearRival!.distanceMeters, inInclusiveRange(12, 20));
    });

    test('near-miss combo increments score & Nitro; collision drops speed without instant game over', () {
      sim.cars.clear();
      sim.playerX = 0.25;
      sim.playerZ = 4000;
      sim.speed = 9000;
      sim.nitro = 20;

      // Place civilian car cleanly in adjacent lane slightly ahead to pass
      sim.cars.add(RoadCar(
        id: 1,
        kind: VehicleKind.sedan,
        sprite: SpriteId.sedanCyan,
        offset: -0.25,
        targetOffset: -0.25,
        z: 4050,
        speed: 2000,
        baseSpeed: 2000,
        width: 0.26,
        isRival: false,
        aiTimer: 10.0,
      ));

      for (int i = 0; i < 6; i++) {
        sim.update(0.05, const InputState(gas: true), const SettingsState());
      }
      expect(sim.nearMisses, 1);
      expect(sim.combo, 1);
      expect(sim.nitro, greaterThan(30));

      // Now place car directly ahead in player lane to trigger collision
      sim.cars.add(RoadCar(
        id: 2,
        kind: VehicleKind.truck,
        sprite: SpriteId.truckWhite,
        offset: sim.playerX,
        targetOffset: sim.playerX,
        z: sim.playerZ + 60,
        speed: 2000,
        baseSpeed: 2000,
        width: 0.31,
        isRival: false,
        aiTimer: 10.0,
      ));

      final double preCrashSpeed = sim.speed;
      sim.update(0.016, const InputState(gas: true), const SettingsState());

      expect(sim.phase, GamePhase.playing); // No instant game-over
      expect(sim.speed, lessThan(preCrashSpeed * 0.65));
      expect(sim.combo, 0);
      expect(sim.invulnTimer, greaterThan(0.5));
    });
  });
}
