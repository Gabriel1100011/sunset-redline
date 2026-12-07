import 'dart:ui' show Color;

enum GameMode { race, endless }

enum GamePhase { title, countdown, playing, paused, finished, gameover }

enum SpriteId {
  playerDriftLeft,
  playerHardLeft,
  playerLeft,
  playerStraight,
  playerRight,
  playerHardRight,
  playerDriftRight,
  sedanCyan,
  sedanAmber,
  sedanWhite,
  sedanCrimson,
  hatchTeal,
  hatchOrange,
  vanSilver,
  vanBlue,
  truckWhite,
  truckDark,
  oncomingWhite,
  oncomingRed,
  rivalCyan,
  rivalYellow,
  rivalMagenta,
  rivalLime,
  rivalOrange,
  rivalChrome,
  palmLeft,
  palmRight,
  lampLeft,
  lampRight,
  billboardTurbo,
  billboardRedline,
  billboardCoast,
  billboardNeon,
  bridgeTower,
  rockCoast,
  cityPillar,
}

enum VehicleKind { sedan, hatch, van, truck, oncoming, rival }

enum ParticleBurstType { spark, gravel, drift, boost }

class RoadPoint {
  double worldX;
  double worldY;
  double worldZ;

  double camX = 0;
  double camY = 0;
  double camZ = 0;

  double screenX = 0;
  double screenY = 0;
  double screenW = 0;
  double screenScale = 0;

  RoadPoint({
    this.worldX = 0,
    required this.worldY,
    required this.worldZ,
  });
}

class RoadsideProp {
  final SpriteId sprite;
  final double offset; // road-width multiplier: < -1 left, > 1 right
  final double scale;

  const RoadsideProp({
    required this.sprite,
    required this.offset,
    this.scale = 1.0,
  });
}

class RoadCar {
  final int id;
  final VehicleKind kind;
  final SpriteId sprite;
  double offset;
  double targetOffset;
  double z;
  double speed;
  final double baseSpeed;
  final double width;
  final bool isRival;
  final int? rivalNumber;
  final Color? rivalColor;
  bool nearMissed = false;
  bool passedByPlayer = false;
  int turnSignal = 0; // -1 left, 0 none, 1 right
  double signalTimer = 0;
  double aiTimer;
  double hitCooldown = 0;

  RoadCar({
    required this.id,
    required this.kind,
    required this.sprite,
    required this.offset,
    required this.targetOffset,
    required this.z,
    required this.speed,
    required this.baseSpeed,
    required this.width,
    required this.isRival,
    this.rivalNumber,
    this.rivalColor,
    required this.aiTimer,
  });
}

class RoadSegment {
  final int index;
  final RoadPoint p1;
  final RoadPoint p2;
  final double curve;
  final double zone; // continuous 0..3.99
  final double tunnel; // 0..1
  final double bridge; // 0..1
  int checkpointIndex;
  bool isFinish;
  final List<RoadsideProp> sprites = [];
  final List<RoadCar> cars = [];
  double clip = 0;

  // Precomputed 2D top-down coordinates for mini-map
  final double mapX;
  final double mapY;
  final double mapHeading;

  RoadSegment({
    required this.index,
    required this.p1,
    required this.p2,
    required this.curve,
    required this.zone,
    required this.tunnel,
    required this.bridge,
    this.checkpointIndex = -1,
    this.isFinish = false,
    required this.mapX,
    required this.mapY,
    required this.mapHeading,
  });
}

class FloatingPopup {
  final String text;
  final String? subtext;
  final Color color;
  double life;
  final double maxLife;
  double yOffset = 0;
  final double scale;

  FloatingPopup({
    required this.text,
    this.subtext,
    required this.color,
    this.maxLife = 1.25,
    this.scale = 1.0,
  }) : life = maxLife;
}

class RearThreat {
  final int rivalNumber;
  final Color color;
  final double laneOffset;
  final int distanceMeters;

  const RearThreat({
    required this.rivalNumber,
    required this.color,
    required this.laneOffset,
    required this.distanceMeters,
  });
}

class InputState {
  final bool left;
  final bool right;
  final bool gas;
  final bool brake;
  final bool boost;
  final double steerAxis;

  const InputState({
    this.left = false,
    this.right = false,
    this.gas = false,
    this.brake = false,
    this.boost = false,
    this.steerAxis = 0,
  });

  static const empty = InputState();

  @override
  bool operator ==(Object other) =>
      other is InputState &&
      left == other.left &&
      right == other.right &&
      gas == other.gas &&
      brake == other.brake &&
      boost == other.boost &&
      steerAxis == other.steerAxis;

  @override
  int get hashCode => Object.hash(left, right, gas, brake, boost, steerAxis);
}

class SettingsState {
  final bool autoGas;
  final bool sfxEnabled;
  final bool bgmEnabled;
  final bool crtEnabled;

  const SettingsState({
    this.autoGas = false,
    this.sfxEnabled = true,
    this.bgmEnabled = true,
    this.crtEnabled = true,
  });

  SettingsState copyWith({
    bool? autoGas,
    bool? sfxEnabled,
    bool? bgmEnabled,
    bool? crtEnabled,
  }) {
    return SettingsState(
      autoGas: autoGas ?? this.autoGas,
      sfxEnabled: sfxEnabled ?? this.sfxEnabled,
      bgmEnabled: bgmEnabled ?? this.bgmEnabled,
      crtEnabled: crtEnabled ?? this.crtEnabled,
    );
  }
}

class HighScoreData {
  int? bestRaceTimeMs;
  int? bestRacePlace;
  int bestRaceScore;
  double bestEndlessDistanceKm;
  int bestEndlessScore;
  int bestEndlessRank;

  HighScoreData({
    this.bestRaceTimeMs,
    this.bestRacePlace,
    this.bestRaceScore = 0,
    this.bestEndlessDistanceKm = 0,
    this.bestEndlessScore = 0,
    this.bestEndlessRank = 50,
  });
}

class HudSnapshot {
  final GamePhase phase;
  final GameMode mode;
  final int speedKmh;
  final double rpmRatio;
  final int gear;
  final double nitro;
  final bool isBoosting;
  final bool isDrifting;
  final double driftCharge;
  final bool nitroReady;
  final double timeLeft;
  final int place;
  final int totalRacers;
  final double distanceKm;
  final double progress;
  final int score;
  final int combo;
  final int overtakes;
  final int nearMisses;
  final String zoneName;
  final int countdownValue;
  final double? oncomingWarningLane;
  final int upcomingTurn; // -2, -1, 0, 1, 2
  final int finishTimeMs;
  final bool newRecord;

  const HudSnapshot({
    required this.phase,
    required this.mode,
    required this.speedKmh,
    required this.rpmRatio,
    required this.gear,
    required this.nitro,
    required this.isBoosting,
    required this.isDrifting,
    required this.driftCharge,
    required this.nitroReady,
    required this.timeLeft,
    required this.place,
    required this.totalRacers,
    required this.distanceKm,
    required this.progress,
    required this.score,
    required this.combo,
    required this.overtakes,
    required this.nearMisses,
    required this.zoneName,
    required this.countdownValue,
    required this.oncomingWarningLane,
    required this.upcomingTurn,
    required this.finishTimeMs,
    required this.newRecord,
  });
}

// Core engine geometry & tuning constants
const double roadWidth = 2200.0;
const double segmentLength = 200.0;
const int rumbleLength = 3;
const int drawDistance = 135;
const double cameraHeight = 960.0;
const double cameraDepth = 0.84;
const int laneCount = 4;
const List<double> laneCenters = [-0.75, -0.25, 0.25, 0.75];

const double maxNormalSpeed = 13200.0;
const double maxBoostSpeed = 16350.0;
const double unitsToKmh = 295.0 / 13200.0;
const int raceRivalCount = 11;
