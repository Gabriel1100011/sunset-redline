import { RetroAudio } from './audio';
import { samplePalette } from './palettes';
import { appendEndlessChunk, buildEndlessTrack, buildRaceTrack, type TrackData } from './track';
import {
  DRAW_DISTANCE,
  LANE_CENTERS,
  MAX_BOOST_SPEED,
  MAX_NORMAL_SPEED,
  RACE_RIVAL_COUNT,
  SEGMENT_LENGTH,
  UNITS_TO_KMH,
  type FloatingPopup,
  type GameMode,
  type GamePhase,
  type HighScoreData,
  type HudSnapshot,
  type InputState,
  type Particle,
  type RoadCar,
  type SettingsState,
  type SpriteId,
} from './types';

const STORAGE_KEY = 'sunset_redline_scores_v1';

const SEDAN_SPRITES: SpriteId[] = ['sedan_cyan', 'sedan_amber', 'sedan_white', 'sedan_crimson'];
const HATCH_SPRITES: SpriteId[] = ['hatch_teal', 'hatch_orange'];
const VAN_SPRITES: SpriteId[] = ['van_silver', 'van_blue'];
const TRUCK_SPRITES: SpriteId[] = ['truck_white', 'truck_dark'];
const ONCOMING_SPRITES: SpriteId[] = ['oncoming_white', 'oncoming_red'];
const RIVAL_SPRITES: Array<{ sprite: SpriteId; color: string }> = [
  { sprite: 'rival_cyan', color: '#2ae8ff' },
  { sprite: 'rival_yellow', color: '#ffd93b' },
  { sprite: 'rival_magenta', color: '#ff3ea5' },
  { sprite: 'rival_lime', color: '#4ef072' },
  { sprite: 'rival_orange', color: '#ff822e' },
  { sprite: 'rival_chrome', color: '#e4eeff' },
];

export function loadHighScores(): HighScoreData {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (raw) {
      const parsed = JSON.parse(raw) as Partial<HighScoreData>;
      return {
        bestRaceTimeMs: typeof parsed.bestRaceTimeMs === 'number' ? parsed.bestRaceTimeMs : null,
        bestRacePlace: typeof parsed.bestRacePlace === 'number' ? parsed.bestRacePlace : null,
        bestRaceScore: typeof parsed.bestRaceScore === 'number' ? parsed.bestRaceScore : 0,
        bestEndlessDistanceKm: typeof parsed.bestEndlessDistanceKm === 'number' ? parsed.bestEndlessDistanceKm : 0,
        bestEndlessScore: typeof parsed.bestEndlessScore === 'number' ? parsed.bestEndlessScore : 0,
        bestEndlessRank: typeof parsed.bestEndlessRank === 'number' ? parsed.bestEndlessRank : 50,
      };
    }
  } catch {
    // Ignore restricted storage environments
  }
  return {
    bestRaceTimeMs: null,
    bestRacePlace: null,
    bestRaceScore: 0,
    bestEndlessDistanceKm: 0,
    bestEndlessScore: 0,
    bestEndlessRank: 50,
  };
}

function saveHighScores(scores: HighScoreData) {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(scores));
  } catch {
    // Ignore storage quota / sandbox restrictions
  }
}

function vibrate(pattern: number | number[]) {
  try {
    if (typeof navigator !== 'undefined' && typeof navigator.vibrate === 'function') {
      navigator.vibrate(pattern);
    }
  } catch {
    // Not supported
  }
}

export class GameSimulation {
  public track: TrackData;
  public mode: GameMode = 'race';
  public phase: GamePhase = 'title';

  // Player kinematic state
  public playerZ = 0;
  public playerX = 0.25; // road-offset units (-1..+1 is asphalt)
  public speed = 0; // world units/sec
  public steerVisual = 0; // smoothed -1..1 for car lean sprite
  public isBraking = false;
  public isBoosting = false;
  public isDrafting = false;
  public nitro = 45; // 0..100 (start with a teaser burst ready!)
  public bounceVelX = 0;
  public invulnTimer = 0;
  public shakeTime = 0;
  public shakeMag = 0;
  public boostFlash = 0;
  public skyOffset = 0;
  public cityOffset = 0;
  public cloudOffset = 0;

  // Race / Endless metrics
  public timeLeft = 36;
  public elapsedMs = 0;
  public score = 0;
  public combo = 0;
  public comboTimer = 0;
  public nearMisses = 0;
  public overtakes = 0;
  public place = 12;
  public totalRacers = RACE_RIVAL_COUNT + 1;
  public endlessRank = 50;
  public finishTimeMs = 0;
  public newRecord = false;

  // Countdown state
  public countdownTimer = 0;
  public lastCountdownInt = 4;

  // Checkpoints tracking
  public nextCheckpointIdx = 0;
  private lowTimeBeepAccum = 0;

  // Entities & juice
  public cars: RoadCar[] = [];
  public particles: Particle[] = [];
  public popups: FloatingPopup[] = [];
  private nextCarId = 1;
  private lastTrafficSpawnZ = 0;
  private nextEndlessRivalZ = 18000;

  // High scores & audio
  public highScores: HighScoreData;
  public audio: RetroAudio;

  // Derived telemetry cached each tick
  public oncomingWarningLane: number | null = null;
  public upcomingTurn: -2 | -1 | 0 | 1 | 2 = 0;

  constructor(audio: RetroAudio) {
    this.audio = audio;
    this.highScores = loadHighScores();
    this.track = buildRaceTrack();
    this.setupAttractDemo();
  }

  public setupAttractDemo() {
    this.phase = 'title';
    this.mode = 'race';
    this.track = buildRaceTrack();
    this.playerZ = 6000;
    this.playerX = 0.25;
    this.speed = 8600;
    this.nitro = 62;
    this.isBoosting = false;
    this.isBraking = false;
    this.isDrafting = false;
    this.cars = [];
    this.particles = [];
    this.popups = [];
    this.lastTrafficSpawnZ = this.playerZ + 4000;
    this.spawnTrafficUpTo(this.playerZ + DRAW_DISTANCE * SEGMENT_LENGTH);
    this.audio.updateEngine(false, 0, 0, false, 0);
  }

  public startGame(mode: GameMode) {
    this.audio.unlock();
    this.audio.startBgm();
    this.mode = mode;
    this.phase = 'countdown';
    this.track = mode === 'race' ? buildRaceTrack() : buildEndlessTrack();

    this.playerZ = 4 * SEGMENT_LENGTH;
    this.playerX = 0.25;
    this.speed = 0;
    this.steerVisual = 0;
    this.isBraking = false;
    this.isBoosting = false;
    this.isDrafting = false;
    this.nitro = 40;
    this.bounceVelX = 0;
    this.invulnTimer = 0;
    this.shakeTime = 0;
    this.shakeMag = 0;
    this.boostFlash = 0;
    this.skyOffset = 0;
    this.cityOffset = 0;
    this.cloudOffset = 0;

    this.timeLeft = mode === 'race' ? 38 : 34;
    this.elapsedMs = 0;
    this.score = 0;
    this.combo = 0;
    this.comboTimer = 0;
    this.nearMisses = 0;
    this.overtakes = 0;
    this.totalRacers = mode === 'race' ? RACE_RIVAL_COUNT + 1 : 50;
    this.place = this.totalRacers;
    this.endlessRank = 50;
    this.finishTimeMs = 0;
    this.newRecord = false;
    this.nextCheckpointIdx = 0;
    this.lowTimeBeepAccum = 0;

    this.countdownTimer = 2.65;
    this.lastCountdownInt = 4;

    this.cars = [];
    this.particles = [];
    this.popups = [];
    this.nextCarId = 1;
    this.lastTrafficSpawnZ = this.playerZ + 22 * SEGMENT_LENGTH;
    this.nextEndlessRivalZ = this.playerZ + 85 * SEGMENT_LENGTH;

    if (mode === 'race') {
      this.spawnRaceRivals();
    } else {
      this.spawnEndlessRival(this.playerZ + 45 * SEGMENT_LENGTH);
      this.spawnEndlessRival(this.playerZ + 95 * SEGMENT_LENGTH);
    }

    this.spawnTrafficUpTo(this.playerZ + DRAW_DISTANCE * SEGMENT_LENGTH + 40 * SEGMENT_LENGTH);
    this.bucketCarsToSegments();
  }

  public togglePause() {
    if (this.phase === 'playing') {
      this.phase = 'paused';
      this.audio.updateEngine(false, 0, 0, false, 0);
      this.audio.playUiClick();
    } else if (this.phase === 'paused') {
      this.phase = 'playing';
      this.audio.playUiClick();
    }
  }

  private spawnRaceRivals() {
    // 11 rival racers spaced progressively ahead of the player so overtaking begins immediately and duels stay tight!
    for (let i = 0; i < RACE_RIVAL_COUNT; i++) {
      const rankNum = RACE_RIVAL_COUNT - i; // 11 down to 1
      const style = RIVAL_SPRITES[i % RIVAL_SPRITES.length];
      // Stagger initial positions ahead of starting grid
      const startSeg = 14 + i * 19 + (i > 6 ? (i - 6) * 10 : 0);
      const lane = LANE_CENTERS[(i * 3 + 1) % 4];
      // Top rivals are faster, backmarkers slower (yet all beatable with clean weaving + Nitro!)
      const paceFactor = 0.68 + (i / (RACE_RIVAL_COUNT - 1)) * 0.22; // 0.68 .. 0.90 of MAX_NORMAL_SPEED
      const baseSpeed = MAX_NORMAL_SPEED * paceFactor;

      this.cars.push({
        id: this.nextCarId++,
        kind: 'rival',
        sprite: style.sprite,
        offset: lane,
        targetOffset: lane,
        z: startSeg * SEGMENT_LENGTH,
        speed: baseSpeed * 0.52,
        baseSpeed,
        width: 0.27,
        isRival: true,
        rivalNumber: rankNum,
        rivalColor: style.color,
        nearMissed: false,
        passedByPlayer: false,
        turnSignal: 0,
        signalTimer: 0,
        aiTimer: 0.6 + Math.random() * 1.4,
        hitCooldown: 0,
      });
    }
  }

  private spawnEndlessRival(zPos: number) {
    const idx = Math.floor(Math.random() * RIVAL_SPRITES.length);
    const style = RIVAL_SPRITES[idx];
    const lane = LANE_CENTERS[Math.floor(Math.random() * 4)];
    const difficulty = Math.min(0.18, this.overtakes * 0.006);
    const baseSpeed = MAX_NORMAL_SPEED * (0.72 + difficulty + Math.random() * 0.08);
    this.cars.push({
      id: this.nextCarId++,
      kind: 'rival',
      sprite: style.sprite,
      offset: lane,
      targetOffset: lane,
      z: zPos,
      speed: baseSpeed,
      baseSpeed,
      width: 0.27,
      isRival: true,
      rivalNumber: Math.max(1, this.endlessRank - 1),
      rivalColor: style.color,
      nearMissed: false,
      passedByPlayer: false,
      turnSignal: 0,
      signalTimer: 0,
      aiTimer: 0.8 + Math.random() * 1.2,
      hitCooldown: 0,
    });
  }

  private spawnTrafficUpTo(targetZ: number) {
    const maxZ = this.track.totalLength - 18 * SEGMENT_LENGTH;
    const limitZ = Math.min(targetZ, maxZ);

    // Dense heavy-traffic clusters spaced every 9–15 segments (always leaving at least 1 weaving gap!)
    while (this.lastTrafficSpawnZ < limitZ) {
      const segIdx = Math.floor(this.lastTrafficSpawnZ / SEGMENT_LENGTH);
      const seg = this.track.segments[segIdx];
      const zone = seg ? seg.zone : 0;

      // Traffic density ramps smoothly with distance / zone
      const distanceKm = this.lastTrafficSpawnZ / (SEGMENT_LENGTH * 50);
      const densityBoost = Math.min(0.45, distanceKm * 0.055 + zone * 0.06);
      const gapSegments = Math.max(8, Math.round(14 - densityBoost * 6 + Math.random() * 4));

      // Decide how many cars in this cluster: 1, 2, or 3 out of 4 lanes — NEVER all 4!
      const roll = Math.random();
      let clusterCount = 1;
      if (roll < 0.30 + densityBoost * 0.35) clusterCount = 3;
      else if (roll < 0.78 + densityBoost * 0.15) clusterCount = 2;

      const availableLanes = [0, 1, 2, 3];
      for (let c = 0; c < clusterCount; c++) {
        const pick = Math.floor(Math.random() * availableLanes.length);
        const laneIdx = availableLanes.splice(pick, 1)[0];
        const laneOffset = LANE_CENTERS[laneIdx];
        const zJitter = (Math.random() - 0.5) * 4 * SEGMENT_LENGTH;
        const spawnZ = this.lastTrafficSpawnZ + zJitter;

        // Avoid spawning on top of an existing car in same lane
        const tooClose = this.cars.some(
          (other) => Math.abs(other.z - spawnZ) < 11 * SEGMENT_LENGTH && Math.abs(other.offset - laneOffset) < 0.35,
        );
        if (tooClose) continue;

        // Occasional oncoming fast-lane hazard in leftmost lane (-0.75) in later stretches!
        const allowOncoming = (zone >= 1.6 || distanceKm >= 1.8) && laneIdx === 0 && clusterCount <= 2;
        if (allowOncoming && Math.random() < 0.28) {
          const sprite = ONCOMING_SPRITES[Math.floor(Math.random() * ONCOMING_SPRITES.length)];
          this.cars.push({
            id: this.nextCarId++,
            kind: 'oncoming',
            sprite,
            offset: laneOffset,
            targetOffset: laneOffset,
            z: spawnZ,
            speed: -6400 - Math.random() * 1800,
            baseSpeed: -7200,
            width: 0.25,
            isRival: false,
            nearMissed: false,
            passedByPlayer: false,
            turnSignal: 0,
            signalTimer: 0,
            aiTimer: 99,
            hitCooldown: 0,
          });
          continue;
        }

        // Civilian multi-speed traffic: sedan, hatch, van, or heavy cargo box truck!
        const typeRoll = Math.random();
        let kind: RoadCar['kind'] = 'sedan';
        let sprite: SpriteId;
        let baseSpeed: number;
        let width = 0.26;

        if (typeRoll < 0.22 && laneIdx >= 1) {
          kind = 'truck';
          sprite = TRUCK_SPRITES[Math.floor(Math.random() * TRUCK_SPRITES.length)];
          baseSpeed = 4200 + Math.random() * 1100; // ~95-118 km/h
          width = 0.31;
        } else if (typeRoll < 0.44) {
          kind = 'van';
          sprite = VAN_SPRITES[Math.floor(Math.random() * VAN_SPRITES.length)];
          baseSpeed = 5200 + Math.random() * 1300; // ~115-145 km/h
          width = 0.28;
        } else if (typeRoll < 0.68) {
          kind = 'hatch';
          sprite = HATCH_SPRITES[Math.floor(Math.random() * HATCH_SPRITES.length)];
          baseSpeed = 5800 + Math.random() * 1500;
          width = 0.24;
        } else {
          kind = 'sedan';
          sprite = SEDAN_SPRITES[Math.floor(Math.random() * SEDAN_SPRITES.length)];
          baseSpeed = 6200 + Math.random() * 1700; // ~138-176 km/h
          width = 0.26;
        }

        this.cars.push({
          id: this.nextCarId++,
          kind,
          sprite,
          offset: laneOffset,
          targetOffset: laneOffset,
          z: spawnZ,
          speed: baseSpeed,
          baseSpeed,
          width,
          isRival: false,
          nearMissed: false,
          passedByPlayer: false,
          turnSignal: 0,
          signalTimer: 0,
          aiTimer: 1.8 + Math.random() * 3.5,
          hitCooldown: 0,
        });
      }

      this.lastTrafficSpawnZ += gapSegments * SEGMENT_LENGTH;
    }
  }

  public addPopup(text: string, color: string, subtext?: string, scale = 1) {
    this.popups.push({
      text,
      subtext,
      color,
      life: 1.25,
      maxLife: 1.25,
      yOffset: 0,
      scale,
    });
    if (this.popups.length > 4) {
      this.popups.shift();
    }
  }

  private spawnSparks(xNorm: number, count: number, colorA: string, colorB: string) {
    for (let i = 0; i < count; i++) {
      const angle = Math.PI + (Math.random() - 0.5) * Math.PI * 1.1;
      const spd = 40 + Math.random() * 130;
      this.particles.push({
        x: xNorm,
        y: 0.84,
        vx: Math.cos(angle) * spd,
        vy: Math.sin(angle) * spd - 35,
        life: 0.3 + Math.random() * 0.28,
        maxLife: 0.58,
        color: Math.random() > 0.45 ? colorA : colorB,
        size: Math.random() > 0.5 ? 2 : 3,
      });
    }
  }

  public update(dt: number, input: InputState, settings: SettingsState) {
    const clampedDt = Math.min(0.05, Math.max(0.001, dt));

    if (this.phase === 'paused') {
      return;
    }

    // Attract background loop on title screen
    if (this.phase === 'title') {
      this.updateAttract(clampedDt);
      return;
    }

    // Countdown 3..2..1..GO!
    if (this.phase === 'countdown') {
      this.countdownTimer -= clampedDt;
      const num = Math.ceil(this.countdownTimer);
      if (num < this.lastCountdownInt && num >= 1 && num <= 3) {
        this.lastCountdownInt = num;
        this.audio.playCountdown(false);
      }
      // Allow revving engine on grid
      const revving = input.gas || settings.autoGas;
      this.audio.updateEngine(true, revving ? 0.55 : 0.14, 0, false, 0);

      if (this.countdownTimer <= 0) {
        this.phase = 'playing';
        this.audio.playCountdown(true);
        this.addPopup('GO!!', '#4eff8a', 'WEAVE & WIN!', 1.25);
        vibrate(30);
      }
      this.bucketCarsToSegments();
      return;
    }

    // Finished or Game Over coast-down
    if (this.phase === 'finished' || this.phase === 'gameover') {
      this.speed = Math.max(0, this.speed - 5200 * clampedDt);
      this.playerZ += this.speed * clampedDt;
      this.isBoosting = false;
      this.updateParticlesAndPopups(clampedDt);
      this.updateParallax(clampedDt);
      this.audio.updateEngine(false, 0, 0, false, 0);
      this.bucketCarsToSegments();
      return;
    }

    // --- ACTIVE GAMEPLAY ---
    this.elapsedMs += clampedDt * 1000;

    // Endless track extension ahead of player
    if (this.mode === 'endless') {
      const remaining = this.track.totalLength - this.playerZ;
      if (remaining < (DRAW_DISTANCE + 220) * SEGMENT_LENGTH) {
        appendEndlessChunk(this.track);
      }
    }

    // Timer countdown
    this.timeLeft = Math.max(0, this.timeLeft - clampedDt);
    if (this.timeLeft > 0 && this.timeLeft <= 8.0) {
      this.lowTimeBeepAccum += clampedDt;
      if (this.lowTimeBeepAccum >= 1.0) {
        this.lowTimeBeepAccum -= 1.0;
        this.audio.playLowTimeBeep();
      }
    } else {
      this.lowTimeBeepAccum = 0;
    }

    if (this.timeLeft <= 0) {
      this.triggerGameOver();
      return;
    }

    // Invulnerability / shake / combo timers
    if (this.invulnTimer > 0) this.invulnTimer = Math.max(0, this.invulnTimer - clampedDt);
    if (this.shakeTime > 0) this.shakeTime = Math.max(0, this.shakeTime - clampedDt);
    if (this.boostFlash > 0) this.boostFlash = Math.max(0, this.boostFlash - clampedDt);
    if (this.comboTimer > 0) {
      this.comboTimer -= clampedDt;
      if (this.comboTimer <= 0) {
        this.combo = 0;
      }
    }

    // Current segment under player
    const segIdx = this.getPlayerSegmentIndex();
    const curSeg = this.track.segments[segIdx] ?? this.track.segments[0];

    // Steering & Nitro inputs
    const gasActive = (input.gas || settings.autoGas) && !input.brake;
    this.isBraking = input.brake;

    // Nitro boost activation & drain
    const wantsBoost = input.boost && !input.brake;
    if (wantsBoost && !this.isBoosting && this.nitro >= 15) {
      this.isBoosting = true;
      this.boostFlash = 0.25;
      this.shakeTime = Math.max(this.shakeTime, 0.14);
      this.shakeMag = Math.max(this.shakeMag, 2.2);
      this.audio.playNitroIgnite();
      vibrate([20, 15, 25]);
    }
    if (this.isBoosting) {
      if (!wantsBoost || this.nitro <= 0) {
        this.isBoosting = false;
      } else {
        this.nitro = Math.max(0, this.nitro - 29 * clampedDt);
        if (this.nitro <= 0.01) {
          this.isBoosting = false;
        }
      }
    }

    // Target speed & acceleration curve
    const offRoad = Math.abs(this.playerX) > 1.04;
    const maxSpd = this.isBoosting
      ? MAX_BOOST_SPEED
      : this.isDrafting
        ? MAX_NORMAL_SPEED * 1.06
        : MAX_NORMAL_SPEED;

    if (this.isBoosting) {
      this.speed += 9800 * clampedDt;
    } else if (gasActive) {
      const ratio = this.speed / MAX_NORMAL_SPEED;
      const accel = ratio < 0.45 ? 7400 : ratio < 0.78 ? 5200 : 3200;
      this.speed += (accel + (this.isDrafting ? 1100 : 0)) * clampedDt;
    } else if (input.brake) {
      this.speed -= 13500 * clampedDt;
    } else {
      // Natural coasting drag
      this.speed -= 2800 * clampedDt;
    }

    // Off-road shoulder drag & rumble
    if (offRoad && this.speed > 4200) {
      this.speed -= (this.isBoosting ? 4200 : 7600) * clampedDt;
      if (Math.random() < 0.45) {
        this.spawnSparks(0.5 + (this.playerX > 0 ? 0.12 : -0.12), 1, '#ff9c44', '#c87248');
      }
    }

    this.speed = Math.max(0, Math.min(maxSpd, this.speed));

    // Steering responsiveness + centrifugal curve pull
    const speedPct = Math.min(1, this.speed / MAX_NORMAL_SPEED);
    let steerInput = input.steerAxis;
    if (Math.abs(steerInput) < 0.01) {
      steerInput = (input.right ? 1 : 0) - (input.left ? 1 : 0);
    }

    const steerRate = 2.05 * (0.35 + 0.65 * speedPct);
    const dx = steerInput * steerRate * clampedDt;
    // Centrifugal force pushes player toward outside of curve at high speed
    const centrifugal = curSeg.curve * 0.29 * speedPct * speedPct * clampedDt;

    this.playerX += dx - centrifugal + this.bounceVelX * clampedDt;
    this.bounceVelX *= Math.pow(0.015, clampedDt);
    this.playerX = Math.max(-1.42, Math.min(1.42, this.playerX));

    // Smooth visual lean for car sprite frames
    this.steerVisual += (steerInput - this.steerVisual) * Math.min(1, clampedDt * 14);

    // Advance player forward
    const prevZ = this.playerZ;
    this.playerZ += this.speed * clampedDt;

    // Distance-based trickle score
    this.score += Math.round((this.speed * clampedDt) * 0.032 * (this.isBoosting ? 1.5 : 1));

    // Passive tiny nitro regen when cruising fast
    if (!this.isBoosting && speedPct > 0.72) {
      this.nitro = Math.min(100, this.nitro + 1.8 * clampedDt);
    }

    // Update Parallax
    this.updateParallax(clampedDt);

    // Spawn upcoming traffic & Endless rivals
    this.spawnTrafficUpTo(this.playerZ + (DRAW_DISTANCE + 45) * SEGMENT_LENGTH);
    if (this.mode === 'endless' && this.playerZ + 115 * SEGMENT_LENGTH > this.nextEndlessRivalZ) {
      this.spawnEndlessRival(this.nextEndlessRivalZ);
      this.nextEndlessRivalZ += (52 + Math.floor(Math.random() * 28)) * SEGMENT_LENGTH;
    }

    // Update all traffic & rival vehicles, drafting, near-misses, collisions
    this.updateVehicles(clampedDt, prevZ);

    // Checkpoints & Finish line
    this.checkCheckpointsAndFinish();

    // Update race place / leaderboard rank
    this.updateRanking();

    // Scan ahead for upcoming turns & oncoming warnings
    this.scanRoadAhead(segIdx);

    // Update particles & floating popups
    this.updateParticlesAndPopups(clampedDt);

    // Update Web Audio engine + tire screech
    const { rpmRatio } = this.computeGearAndRpm();
    const cornerSlip =
      speedPct > 0.55 && (Math.abs(steerInput) > 0.5 && Math.abs(curSeg.curve) > 1.8)
        ? Math.min(1, (Math.abs(curSeg.curve) - 1.5) * 0.4)
        : 0;
    const brakeSlip = input.brake && speedPct > 0.5 ? 0.55 : 0;
    this.audio.updateEngine(true, rpmRatio, speedPct, this.isBoosting, Math.max(cornerSlip, brakeSlip));

    // Bucket vehicles onto their road segments for painter's-algorithm rendering
    this.bucketCarsToSegments();
  }

  private updateAttract(dt: number) {
    const segIdx = this.getPlayerSegmentIndex();
    const seg = this.track.segments[segIdx] ?? this.track.segments[0];
    this.speed = 8800;
    this.playerZ += this.speed * dt;
    if (this.playerZ > (this.track.finishSegment - 150) * SEGMENT_LENGTH) {
      this.playerZ = 4000;
      this.cars = [];
      this.lastTrafficSpawnZ = this.playerZ + 20 * SEGMENT_LENGTH;
    }

    // Gentle autopilot weaving around traffic ahead
    let targetX = 0.25;
    for (const car of this.cars) {
      const dz = car.z - this.playerZ;
      if (dz > 0 && dz < 28 * SEGMENT_LENGTH && Math.abs(car.offset - targetX) < 0.42) {
        targetX = car.offset > 0 ? -0.25 : 0.75;
        break;
      }
    }
    const diff = targetX - this.playerX;
    this.playerX += Math.sign(diff) * Math.min(Math.abs(diff), 1.2 * dt);
    this.steerVisual += (Math.max(-1, Math.min(1, diff * 2.5 - seg.curve * 0.2)) - this.steerVisual) * Math.min(1, dt * 8);

    this.updateParallax(dt);
    this.spawnTrafficUpTo(this.playerZ + (DRAW_DISTANCE + 25) * SEGMENT_LENGTH);

    // Move demo traffic
    for (let i = this.cars.length - 1; i >= 0; i--) {
      const c = this.cars[i];
      c.z += c.speed * dt;
      if (c.z < this.playerZ - 16 * SEGMENT_LENGTH || c.z > this.track.totalLength - 4 * SEGMENT_LENGTH) {
        this.cars.splice(i, 1);
      }
    }
    this.bucketCarsToSegments();
  }

  private updateParallax(dt: number) {
    const segIdx = this.getPlayerSegmentIndex();
    const curSeg = this.track.segments[segIdx] ?? this.track.segments[0];
    const speedFactor = (this.speed / MAX_NORMAL_SPEED) * dt;
    this.skyOffset += curSeg.curve * speedFactor * 26;
    this.cityOffset += curSeg.curve * speedFactor * 52;
    this.cloudOffset += (curSeg.curve * speedFactor * 18) + dt * 4.5;
  }

  private updateVehicles(dt: number, prevPlayerZ: number) {
    this.isDrafting = false;
    let warningLane: number | null = null;
    const playerWidth = 0.27;

    for (let i = this.cars.length - 1; i >= 0; i--) {
      const car = this.cars[i];
      if (car.hitCooldown > 0) car.hitCooldown -= dt;

      // Rival AI pacing & lane weaving
      if (car.isRival) {
        // Gentle competitive rubber-banding in Race Mode so pack stays exciting
        if (this.mode === 'race') {
          const distAhead = car.z - this.playerZ;
          let targetSpd = car.baseSpeed;
          if (distAhead > 110 * SEGMENT_LENGTH) {
            targetSpd *= 0.86; // Don't runaway impossibly far ahead
          } else if (distAhead < -35 * SEGMENT_LENGTH) {
            targetSpd *= 1.07; // Keep fighting behind you
          }
          car.speed += (targetSpd - car.speed) * Math.min(1, dt * 2.5);
        }

        // Weave around slower civilian traffic ahead
        car.aiTimer -= dt;
        if (car.aiTimer <= 0) {
          car.aiTimer = 0.35 + Math.random() * 0.4;
          const blocked = this.cars.some(
            (other) =>
              other !== car &&
              other.z > car.z &&
              other.z - car.z < 20 * SEGMENT_LENGTH &&
              Math.abs(other.offset - car.offset) < 0.38,
          );
          if (blocked) {
            const bestLane = this.findOpenLane(car, car.z, 22 * SEGMENT_LENGTH);
            if (bestLane !== null) {
              car.targetOffset = bestLane;
            }
          }
        }
        car.offset += (car.targetOffset - car.offset) * Math.min(1, dt * 4.5);
      } else if (car.kind !== 'oncoming') {
        // Civilian traffic: occasional signaled lane change!
        car.aiTimer -= dt;
        if (car.turnSignal !== 0) {
          car.signalTimer -= dt;
          if (car.signalTimer <= 0) {
            // Smoothly complete lane shift
            const diff = car.targetOffset - car.offset;
            if (Math.abs(diff) < 0.02) {
              car.offset = car.targetOffset;
              car.turnSignal = 0;
              car.aiTimer = 3.5 + Math.random() * 4.0;
            } else {
              car.offset += Math.sign(diff) * Math.min(Math.abs(diff), 0.72 * dt);
            }
          }
        } else if (car.aiTimer <= 0) {
          car.aiTimer = 2.8 + Math.random() * 4.5;
          // Only trigger signaled lane change if reasonably ahead of player so player can read it!
          const dzAhead = car.z - this.playerZ;
          if (dzAhead > 26 * SEGMENT_LENGTH && dzAhead < 85 * SEGMENT_LENGTH && Math.random() < 0.26) {
            const curLaneIdx = LANE_CENTERS.reduce(
              (best, val, idx) => (Math.abs(val - car.offset) < Math.abs(LANE_CENTERS[best] - car.offset) ? idx : best),
              0,
            );
            const candidates: number[] = [];
            if (curLaneIdx > 1) candidates.push(curLaneIdx - 1); // Keep out of oncoming left lane
            if (curLaneIdx < 3) candidates.push(curLaneIdx + 1);
            if (candidates.length > 0) {
              const targetIdx = candidates[Math.floor(Math.random() * candidates.length)];
              const targetOff = LANE_CENTERS[targetIdx];
              const laneClear = !this.cars.some(
                (other) =>
                  other !== car &&
                  Math.abs(other.z - car.z) < 16 * SEGMENT_LENGTH &&
                  Math.abs(other.offset - targetOff) < 0.36,
              );
              if (laneClear) {
                car.targetOffset = targetOff;
                car.turnSignal = targetOff > car.offset ? 1 : -1;
                car.signalTimer = 1.1; // Blink turn signal before sliding!
              }
            }
          }
        }
      }

      const prevCarZ = car.z;
      car.z += car.speed * dt;

      // Remove out-of-range non-rival traffic (keep race rivals alive so leaderboard stays accurate!)
      if (!car.isRival) {
        if (car.z < this.playerZ - 18 * SEGMENT_LENGTH || car.z > this.track.totalLength - 4 * SEGMENT_LENGTH) {
          this.cars.splice(i, 1);
          continue;
        }
      } else if (this.mode === 'endless' && car.z < this.playerZ - 35 * SEGMENT_LENGTH) {
        this.cars.splice(i, 1);
        continue;
      } else if (this.mode === 'race') {
        car.z = Math.min(car.z, (this.track.finishSegment + 35) * SEGMENT_LENGTH);
      }

      const dz = car.z - this.playerZ;
      const latDist = Math.abs(car.offset - this.playerX);

      // Early oncoming headlight hazard warning!
      if (car.kind === 'oncoming' && dz > 8 * SEGMENT_LENGTH && dz < 72 * SEGMENT_LENGTH) {
        warningLane = car.offset;
      }

      // Slipstream Drafting check!
      if (
        !car.isRival &&
        car.kind !== 'oncoming' &&
        dz > 1.6 * SEGMENT_LENGTH &&
        dz < 17 * SEGMENT_LENGTH &&
        latDist < 0.25 &&
        this.speed > 7200
      ) {
        this.isDrafting = true;
        this.nitro = Math.min(100, this.nitro + 14 * dt);
      } else if (
        car.isRival &&
        dz > 1.6 * SEGMENT_LENGTH &&
        dz < 19 * SEGMENT_LENGTH &&
        latDist < 0.26 &&
        this.speed > 7200
      ) {
        this.isDrafting = true;
        this.nitro = Math.min(100, this.nitro + 18 * dt);
      }

      // Collision detection (overlapping Z band & lateral width)
      const hitZ = Math.abs(dz) < SEGMENT_LENGTH * 1.12;
      const hitX = latDist < (car.width + playerWidth) * 0.82;
      if (hitZ && hitX && this.invulnTimer <= 0 && car.hitCooldown <= 0) {
        this.handleCollision(car);
        continue;
      }

      // Near-miss detection when player cleanly sweeps past a vehicle at speed!
      const crossedBehind = prevCarZ >= prevPlayerZ - SEGMENT_LENGTH * 0.4 && car.z < this.playerZ - SEGMENT_LENGTH * 0.4;
      if (
        crossedBehind &&
        !car.nearMissed &&
        car.hitCooldown <= 0 &&
        this.speed > 5800 &&
        latDist < car.width + playerWidth + 0.34
      ) {
        car.nearMissed = true;
        this.nearMisses += 1;
        this.combo += 1;
        this.comboTimer = 4.2;

        const isOncoming = car.kind === 'oncoming';
        const nitroGain = isOncoming ? 26 : 15;
        const pts = (isOncoming ? 350 : 150) * this.combo;
        this.nitro = Math.min(100, this.nitro + nitroGain);
        this.score += pts;

        this.audio.playNearMiss(this.combo);
        vibrate(12);
        this.addPopup(
          isOncoming ? `ONCOMING DODGE! x${this.combo}` : `NEAR MISS! x${this.combo}`,
          isOncoming ? '#ff52b8' : '#3cf0ff',
          `+${pts}  +NITRO`,
          isOncoming ? 1.15 : 1.0,
        );
      }

      // Rival overtake tracking (especially for Endless Mode & popups!)
      if (car.isRival && !car.passedByPlayer && car.z < this.playerZ - SEGMENT_LENGTH) {
        car.passedByPlayer = true;
        this.overtakes += 1;
        if (this.mode === 'endless') {
          this.endlessRank = Math.max(1, this.endlessRank - 1);
          this.score += 500;
          this.nitro = Math.min(100, this.nitro + 12);
          this.audio.playOvertake();
          this.addPopup(`RIVAL PASSED!`, '#ffe248', `RANK #${this.endlessRank}  +500`, 1.05);
        } else {
          this.score += 300;
          this.audio.playOvertake();
        }
      } else if (car.isRival && car.passedByPlayer && car.z > this.playerZ + 2 * SEGMENT_LENGTH) {
        // Rival reclaimed position in Race Mode
        car.passedByPlayer = false;
      }
    }

    this.oncomingWarningLane = warningLane;
  }

  private findOpenLane(self: RoadCar, zPos: number, lookAhead: number): number | null {
    for (const lane of LANE_CENTERS) {
      if (Math.abs(lane - self.offset) < 0.1) continue;
      const busy = this.cars.some(
        (other) =>
          other !== self &&
          other.z > zPos - 6 * SEGMENT_LENGTH &&
          other.z < zPos + lookAhead &&
          Math.abs(other.offset - lane) < 0.38,
      );
      if (!busy) return lane;
    }
    return null;
  }

  private handleCollision(car: RoadCar) {
    // Crunchy arcade bounce — heavy speed drop, sparks, haptic feedback, NO instant game over!
    const pushDir = this.playerX >= car.offset ? 1 : -1;
    this.bounceVelX = pushDir * 2.9;
    const isOncoming = car.kind === 'oncoming';
    this.speed = Math.max(2200, this.speed * (isOncoming ? 0.36 : 0.52));
    this.isBoosting = false;
    this.invulnTimer = 0.78;
    car.hitCooldown = 1.0;
    this.shakeTime = 0.28;
    this.shakeMag = isOncoming ? 6.0 : 4.2;
    this.combo = 0;
    this.comboTimer = 0;

    this.spawnSparks(0.5 - pushDir * 0.08, 16, '#ffb834', '#ffffff');
    this.audio.playCrash();
    vibrate([45, 25, 45]);
    this.addPopup(isOncoming ? 'HEAD-ON IMPACT!' : 'IMPACT!', '#ff4860', 'SPEED LOST', 1.05);
  }

  private checkCheckpointsAndFinish() {
    const segIdx = this.getPlayerSegmentIndex();

    // Checkpoints
    const cpList = this.track.checkpointSegments;
    if (this.nextCheckpointIdx < cpList.length && segIdx >= cpList[this.nextCheckpointIdx]) {
      const cpNum = this.nextCheckpointIdx + 1;
      this.nextCheckpointIdx += 1;

      const bonusSec =
        this.mode === 'race'
          ? Math.max(16, 21 - cpNum)
          : Math.max(12, 18 - Math.floor(cpNum / 2));

      this.timeLeft = Math.min(99, this.timeLeft + bonusSec);
      this.nitro = Math.min(100, this.nitro + 22);
      this.score += 1000;
      this.audio.playCheckpoint();
      vibrate([25, 20, 35]);

      const zoneName = samplePalette(this.track.segments[segIdx]?.zone ?? 0).name;
      this.addPopup(`CHECKPOINT! +${bonusSec}s`, '#4eff9c', zoneName, 1.2);
    }

    // Finish line in Race Mode
    if (this.mode === 'race' && segIdx >= this.track.finishSegment) {
      this.finishTimeMs = Math.round(this.elapsedMs);
      this.phase = 'finished';
      this.updateRanking();

      // Podium bonus points!
      const placeBonus = Math.max(0, (13 - this.place) * 500);
      const timeBonus = Math.round(this.timeLeft * 120);
      this.score += placeBonus + timeBonus;

      // Check & save localStorage records
      let isNew = false;
      if (this.highScores.bestRacePlace === null || this.place < this.highScores.bestRacePlace) {
        this.highScores.bestRacePlace = this.place;
        isNew = true;
      }
      if (
        this.place <= 3 &&
        (this.highScores.bestRaceTimeMs === null || this.finishTimeMs < this.highScores.bestRaceTimeMs)
      ) {
        this.highScores.bestRaceTimeMs = this.finishTimeMs;
        isNew = true;
      }
      if (this.score > this.highScores.bestRaceScore) {
        this.highScores.bestRaceScore = this.score;
        isNew = true;
      }
      this.newRecord = isNew;
      if (isNew) saveHighScores(this.highScores);

      const won = this.place <= 3;
      this.audio.playFinish(won);
      vibrate(won ? [40, 30, 40, 30, 80] : [60, 40, 60]);
    }
  }

  private triggerGameOver() {
    this.phase = 'gameover';
    this.finishTimeMs = Math.round(this.elapsedMs);

    if (this.mode === 'endless') {
      const distKm = this.getDistanceKm();
      let isNew = false;
      if (distKm > this.highScores.bestEndlessDistanceKm) {
        this.highScores.bestEndlessDistanceKm = Number(distKm.toFixed(2));
        isNew = true;
      }
      if (this.score > this.highScores.bestEndlessScore) {
        this.highScores.bestEndlessScore = this.score;
        isNew = true;
      }
      if (this.endlessRank < this.highScores.bestEndlessRank) {
        this.highScores.bestEndlessRank = this.endlessRank;
        isNew = true;
      }
      this.newRecord = isNew;
      if (isNew) saveHighScores(this.highScores);
    }

    this.audio.playFinish(false);
    vibrate([80, 40, 100]);
  }

  private updateRanking() {
    if (this.mode === 'race') {
      let ahead = 0;
      for (const car of this.cars) {
        if (car.isRival && car.z > this.playerZ) {
          ahead += 1;
        }
      }
      this.place = ahead + 1;
    } else {
      this.place = this.endlessRank;
    }
  }

  private scanRoadAhead(segIdx: number) {
    let curveSum = 0;
    const segs = this.track.segments;
    for (let i = 10; i < 44; i++) {
      const s = segs[segIdx + i];
      if (!s) break;
      curveSum += s.curve;
    }
    if (curveSum > 76) this.upcomingTurn = 2;
    else if (curveSum > 36) this.upcomingTurn = 1;
    else if (curveSum < -76) this.upcomingTurn = -2;
    else if (curveSum < -36) this.upcomingTurn = -1;
    else this.upcomingTurn = 0;
  }

  private updateParticlesAndPopups(dt: number) {
    for (let i = this.particles.length - 1; i >= 0; i--) {
      const p = this.particles[i];
      p.life -= dt;
      if (p.life <= 0) {
        this.particles.splice(i, 1);
        continue;
      }
      p.x += (p.vx * dt) / 256;
      p.y += (p.vy * dt) / 220;
      p.vy += 260 * dt;
    }
    for (let i = this.popups.length - 1; i >= 0; i--) {
      const pop = this.popups[i];
      pop.life -= dt;
      pop.yOffset -= 18 * dt;
      if (pop.life <= 0) {
        this.popups.splice(i, 1);
      }
    }
  }

  private bucketCarsToSegments() {
    // Clear visible window buckets cleanly
    const baseIdx = this.getPlayerSegmentIndex();
    const startClear = Math.max(0, baseIdx - 20);
    const endClear = Math.min(this.track.segments.length - 1, baseIdx + DRAW_DISTANCE + 25);
    for (let i = startClear; i <= endClear; i++) {
      this.track.segments[i].cars.length = 0;
    }

    for (const car of this.cars) {
      const idx = Math.floor(car.z / SEGMENT_LENGTH);
      if (idx >= startClear && idx <= endClear) {
        this.track.segments[idx].cars.push(car);
      }
    }
  }

  public getPlayerSegmentIndex(): number {
    return Math.max(
      0,
      Math.min(this.track.segments.length - 1, Math.floor(this.playerZ / SEGMENT_LENGTH)),
    );
  }

  public getDistanceKm(): number {
    return Math.max(0, (this.playerZ - 4 * SEGMENT_LENGTH) / (SEGMENT_LENGTH * 50));
  }

  public computeGearAndRpm(): { gear: number; rpmRatio: number } {
    const kmh = this.speed * UNITS_TO_KMH;
    const gearThresholds = [0, 68, 128, 188, 248, 375];
    let gear = 1;
    for (let g = 1; g <= 5; g++) {
      if (kmh >= gearThresholds[g - 1]) gear = g;
    }
    const low = gearThresholds[gear - 1];
    const high = gearThresholds[gear];
    const rpmRatio = Math.max(0.12, Math.min(1, 0.24 + ((kmh - low) / Math.max(1, high - low)) * 0.76));
    return { gear, rpmRatio };
  }

  public getHudSnapshot(): HudSnapshot {
    const segIdx = this.getPlayerSegmentIndex();
    const curSeg = this.track.segments[segIdx] ?? this.track.segments[0];
    const { gear, rpmRatio } = this.computeGearAndRpm();
    const progress =
      this.mode === 'race'
        ? Math.max(0, Math.min(1, segIdx / Math.max(1, this.track.finishSegment)))
        : 0;

    return {
      phase: this.phase,
      mode: this.mode,
      speedKmh: Math.round(this.speed * UNITS_TO_KMH),
      rpmRatio,
      gear,
      nitro: this.nitro,
      isBoosting: this.isBoosting,
      nitroReady: this.nitro >= 15,
      timeLeft: this.timeLeft,
      place: this.place,
      totalRacers: this.totalRacers,
      distanceKm: this.getDistanceKm(),
      progress,
      score: this.score,
      combo: this.combo,
      overtakes: this.overtakes,
      nearMisses: this.nearMisses,
      zoneName: samplePalette(curSeg.zone).name,
      countdownValue: Math.max(0, Math.ceil(this.countdownTimer)),
      oncomingWarningLane: this.oncomingWarningLane,
      upcomingTurn: this.upcomingTurn,
      finishTimeMs: this.finishTimeMs,
      newRecord: this.newRecord,
    };
  }
}
