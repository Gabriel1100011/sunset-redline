export type GameMode = 'race' | 'endless';
export type GamePhase = 'title' | 'countdown' | 'playing' | 'paused' | 'finished' | 'gameover';

export type SpriteId =
  | 'player_hard_left'
  | 'player_left'
  | 'player_straight'
  | 'player_right'
  | 'player_hard_right'
  | 'sedan_cyan'
  | 'sedan_amber'
  | 'sedan_white'
  | 'sedan_crimson'
  | 'hatch_teal'
  | 'hatch_orange'
  | 'van_silver'
  | 'van_blue'
  | 'truck_white'
  | 'truck_dark'
  | 'oncoming_white'
  | 'oncoming_red'
  | 'rival_cyan'
  | 'rival_yellow'
  | 'rival_magenta'
  | 'rival_lime'
  | 'rival_orange'
  | 'rival_chrome'
  | 'palm_left'
  | 'palm_right'
  | 'lamp_left'
  | 'lamp_right'
  | 'billboard_turbo'
  | 'billboard_redline'
  | 'billboard_coast'
  | 'billboard_neon'
  | 'bridge_tower'
  | 'rock_coast'
  | 'city_pillar';

export interface RoadPoint {
  world: { x: number; y: number; z: number };
  camera: { x: number; y: number; z: number };
  screen: { x: number; y: number; w: number; scale: number };
}

export interface RoadsideProp {
  sprite: SpriteId;
  offset: number; // road-width multiplier: < -1 left side, > 1 right side
  scale?: number;
}

export interface RoadSegment {
  index: number;
  p1: RoadPoint;
  p2: RoadPoint;
  curve: number;
  zone: number; // continuous 0..3.99 atmospheric zone blend
  tunnel: number; // 0..1 tunnel ceiling blend
  bridge: number; // 0..1 bridge deck & railing blend
  checkpointIndex: number; // -1 if none, 0..N if checkpoint
  isFinish: boolean;
  sprites: RoadsideProp[];
  cars: RoadCar[];
  clip: number;
  // Precomputed 2D top-down coordinates for track mini-map
  mapX: number;
  mapY: number;
  mapHeading: number;
}

export type VehicleKind = 'sedan' | 'hatch' | 'van' | 'truck' | 'oncoming' | 'rival';

export interface RoadCar {
  id: number;
  kind: VehicleKind;
  sprite: SpriteId;
  offset: number; // -0.75, -0.25, +0.25, +0.75 lane space
  targetOffset: number;
  z: number; // world Z position along track
  speed: number; // world units/sec (negative for oncoming)
  baseSpeed: number;
  width: number; // collision width in road-offset units (e.g. 0.28)
  isRival: boolean;
  rivalNumber?: number;
  rivalColor?: string;
  nearMissed: boolean;
  passedByPlayer: boolean;
  turnSignal: -1 | 0 | 1;
  signalTimer: number;
  aiTimer: number;
  hitCooldown: number;
}

export interface Particle {
  x: number; // screen/normalized coordinates
  y: number;
  vx: number;
  vy: number;
  life: number;
  maxLife: number;
  color: string;
  size: number;
}

export interface FloatingPopup {
  text: string;
  subtext?: string;
  color: string;
  life: number;
  maxLife: number;
  yOffset: number;
  scale: number;
}

export interface InputState {
  left: boolean;
  right: boolean;
  gas: boolean;
  brake: boolean;
  boost: boolean;
  steerAxis: number; // -1..1 continuous or digital
}

export interface SettingsState {
  autoGas: boolean;
  sfxEnabled: boolean;
  bgmEnabled: boolean;
  crtEnabled: boolean;
}

export interface HighScoreData {
  bestRaceTimeMs: number | null;
  bestRacePlace: number | null;
  bestRaceScore: number;
  bestEndlessDistanceKm: number;
  bestEndlessScore: number;
  bestEndlessRank: number;
}

export interface HudSnapshot {
  phase: GamePhase;
  mode: GameMode;
  speedKmh: number;
  rpmRatio: number; // 0..1
  gear: number; // 1..5
  nitro: number; // 0..100
  isBoosting: boolean;
  nitroReady: boolean;
  timeLeft: number;
  place: number;
  totalRacers: number;
  distanceKm: number;
  progress: number; // 0..1 in race mode
  score: number;
  combo: number;
  overtakes: number;
  nearMisses: number;
  zoneName: string;
  countdownValue: number; // 3, 2, 1, 0 (GO!)
  oncomingWarningLane: number | null; // lane offset if oncoming car approaching
  upcomingTurn: -2 | -1 | 0 | 1 | 2; // sharp/medium left/right
  finishTimeMs: number;
  newRecord: boolean;
}

// Core engine geometry & tuning constants
export const ROAD_WIDTH = 2200;
export const SEGMENT_LENGTH = 200;
export const RUMBLE_LENGTH = 3;
export const DRAW_DISTANCE = 135;
export const CAMERA_HEIGHT = 960;
export const CAMERA_DEPTH = 0.84;
export const LANES = 4;
export const LANE_CENTERS = [-0.75, -0.25, 0.25, 0.75] as const;

// Speed scale: world units/sec to km/h
// Max normal speed = 13200 units/s -> ~295 km/h; Boost = 16300 units/s -> ~365 km/h
export const UNITS_TO_KMH = 295 / 13200;
export const MAX_NORMAL_SPEED = 13200;
export const MAX_BOOST_SPEED = 16350;
export const RACE_RIVAL_COUNT = 11; // 12 total racers including player
