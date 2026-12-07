import { samplePalette, toCss, type ZonePalette } from './palettes';
import { getSpriteAtlas, type SpriteAtlas } from './sprites';
import { GameSimulation } from './simulation';
import {
  CAMERA_DEPTH,
  CAMERA_HEIGHT,
  DRAW_DISTANCE,
  MAX_NORMAL_SPEED,
  ROAD_WIDTH,
  RUMBLE_LENGTH,
  SEGMENT_LENGTH,
  type RoadPoint,
  type RoadSegment,
} from './types';

interface Star {
  x: number; // 0..1
  y: number; // 0..0.46
  phase: number;
  bright: boolean;
}

interface Building {
  x: number;
  w: number;
  h: number;
  accent: string;
  windowSeed: number;
}

export class GameRenderer {
  private canvas: HTMLCanvasElement;
  private ctx: CanvasRenderingContext2D;
  private atlas: SpriteAtlas;
  private stars: Star[] = [];
  private buildings: Building[] = [];
  private animTime = 0;

  // Logical low-res pixel dimensions (fixed width 256, height adapts to aspect ratio for 100% square pixels!)
  public width = 256;
  public height = 224;

  constructor(canvas: HTMLCanvasElement) {
    this.canvas = canvas;
    const ctx = canvas.getContext('2d', { alpha: false });
    if (!ctx) throw new Error('Could not acquire 2D canvas context');
    this.ctx = ctx;
    this.ctx.imageSmoothingEnabled = false;
    this.atlas = getSpriteAtlas();
    this.initBackdropElements();
  }

  private initBackdropElements() {
    let seed = 424242;
    const rand = () => {
      seed = (seed * 1664525 + 1013904223) >>> 0;
      return seed / 4294967296;
    };

    for (let i = 0; i < 65; i++) {
      this.stars.push({
        x: rand(),
        y: rand() * 0.42,
        phase: rand() * Math.PI * 2,
        bright: rand() > 0.72,
      });
    }

    // Tileable 512px wide pixel skyline
    let bx = 0;
    const accents = ['#34e8ff', '#ff409c', '#ffc842', '#70ff88'];
    while (bx < 512) {
      const bw = 10 + Math.floor(rand() * 18);
      const bh = 16 + Math.floor(rand() * 44);
      this.buildings.push({
        x: bx,
        w: bw,
        h: bh,
        accent: accents[Math.floor(rand() * accents.length)],
        windowSeed: Math.floor(rand() * 9999),
      });
      bx += bw + 1 + Math.floor(rand() * 4);
    }
  }

  public resizeToContainer(containerWidth: number, containerHeight: number) {
    if (containerWidth <= 0 || containerHeight <= 0) return;
    const targetWidth = 256;
    const ratio = containerHeight / containerWidth;
    const targetHeight = Math.max(184, Math.min(288, Math.round(targetWidth * ratio)));
    if (this.canvas.width !== targetWidth || this.canvas.height !== targetHeight) {
      this.canvas.width = targetWidth;
      this.canvas.height = targetHeight;
      this.width = targetWidth;
      this.height = targetHeight;
      this.ctx.imageSmoothingEnabled = false;
    }
  }

  private project(
    p: RoadPoint,
    cameraX: number,
    cameraY: number,
    cameraZ: number,
    cameraDepth: number,
    width: number,
    height: number,
    roadWidth: number,
    horizonY: number,
  ) {
    p.camera.x = p.world.x - cameraX;
    p.camera.y = p.world.y - cameraY;
    p.camera.z = p.world.z - cameraZ;
    const dz = Math.max(1, p.camera.z);
    p.screen.scale = cameraDepth / dz;
    p.screen.x = Math.round(width * 0.5 + p.screen.scale * p.camera.x * width * 0.5);
    p.screen.y = Math.round(horizonY - p.screen.scale * p.camera.y * height * 0.5);
    p.screen.w = Math.round(p.screen.scale * roadWidth * width * 0.5);
  }

  private drawQuad(
    x1: number,
    y1: number,
    w1: number,
    x2: number,
    y2: number,
    w2: number,
    color: string,
  ) {
    const ctx = this.ctx;
    ctx.fillStyle = color;
    ctx.beginPath();
    ctx.moveTo(x1 - w1, y1);
    ctx.lineTo(x2 - w2, y2);
    ctx.lineTo(x2 + w2, y2);
    ctx.lineTo(x1 + w1, y1);
    ctx.closePath();
    ctx.fill();
  }

  public render(sim: GameSimulation, dt: number) {
    this.animTime += dt;
    const ctx = this.ctx;
    const W = this.width;
    const H = this.height;
    const track = sim.track;
    const segs = track.segments;
    if (segs.length === 0) return;

    const baseIdx = sim.getPlayerSegmentIndex();
    const baseSeg = segs[baseIdx];
    const basePercent = (sim.playerZ % SEGMENT_LENGTH) / SEGMENT_LENGTH;

    // Interpolate player elevation smoothly on hills
    const playerY =
      baseSeg.p1.world.y + (baseSeg.p2.world.y - baseSeg.p1.world.y) * basePercent;
    const nextSeg = segs[Math.min(segs.length - 1, baseIdx + 1)];
    const slope = (nextSeg.p2.world.y - baseSeg.p1.world.y) / SEGMENT_LENGTH;

    const palette = samplePalette(baseSeg.zone);
    // Subtle horizon shift with hills + boost FOV punch!
    const horizonY = Math.round(H * 0.45 - Math.max(-18, Math.min(18, slope * 16)));
    const boostFov = sim.isBoosting ? 0.76 : CAMERA_DEPTH;

    // Camera shake offset
    let shakeX = 0;
    let shakeY = 0;
    if (sim.shakeTime > 0) {
      shakeX = Math.round((Math.random() - 0.5) * 2 * sim.shakeMag);
      shakeY = Math.round((Math.random() - 0.5) * 2 * sim.shakeMag);
    }

    ctx.save();
    if (shakeX !== 0 || shakeY !== 0) {
      ctx.translate(shakeX, shakeY);
    }

    // 1. Render Dusk-to-Midnight Parallax Sky, Synthwave Sun, Stars & City Skyline
    this.drawSkyAndBackdrop(palette, W, H, horizonY, sim, baseSeg.bridge);

    // 2. Project visible road segments front-to-back
    let x = 0;
    let dx = -(baseSeg.curve * basePercent);
    let maxy = H;

    const camX = sim.playerX * ROAD_WIDTH;
    const camY = playerY + CAMERA_HEIGHT;
    const camZ = sim.playerZ;

    const drawCount = Math.min(DRAW_DISTANCE, segs.length - 1 - baseIdx);

    for (let n = 0; n < drawCount; n++) {
      const seg = segs[baseIdx + n];
      seg.clip = maxy;

      this.project(seg.p1, camX - x, camY, camZ, boostFov, W, H, ROAD_WIDTH, horizonY);
      this.project(seg.p2, camX - x - dx, camY, camZ, boostFov, W, H, ROAD_WIDTH, horizonY);

      x += dx;
      dx += seg.curve;

      if (seg.p1.camera.z <= boostFov || seg.p2.screen.y >= seg.p1.screen.y || seg.p2.screen.y >= maxy) {
        continue;
      }

      this.drawRoadSegment(seg, palette, W, n);
      maxy = seg.p2.screen.y;
    }

    // 3. Back-to-Front Painter's Algorithm: Tunnel ceilings, Roadside props, Arches, Vehicles
    for (let n = drawCount - 1; n >= 0; n--) {
      const seg = segs[baseIdx + n];

      // Draw tunnel ceiling arch & glowing overhead strip lights
      if (seg.tunnel > 0.25 && seg.p1.camera.z > boostFov) {
        this.drawTunnelSegment(seg, W, n);
      }

      // Roadside props (palms, lamps, billboards, bridge towers, neon pillars)
      const segHalfW = seg.p1.screen.w;
      for (const prop of seg.sprites) {
        const asset = this.atlas[prop.sprite];
        if (!asset) continue;
        const scale = seg.p1.screen.scale;
        const spriteX = seg.p1.screen.x + scale * prop.offset * ROAD_WIDTH * W * 0.5;
        const spriteY = seg.p1.screen.y;
        const propScale = prop.scale ?? 1;
        // Scale proportionally to road half-width (asset.w / 62 maps 40px palm -> ~0.65 * roadHalfW)
        const destW = (asset.w / 60) * segHalfW * propScale;
        const destH = destW * (asset.h / asset.w);
        const alignX = prop.offset < 0 ? -1 : 0;
        this.drawClippedSprite(asset.canvas, spriteX + destW * alignX, spriteY - destH, destW, destH, seg.clip);
      }

      // Checkpoint or Finish Overhead Gantry Arch!
      if (seg.checkpointIndex >= 0 || seg.isFinish) {
        this.drawRoadArch(seg, seg.isFinish ? 'FINISH' : 'CHECKPOINT', seg.isFinish);
      }

      // Vehicles on this segment (traffic + rival racers)
      for (const car of seg.cars) {
        const asset = this.atlas[car.sprite];
        if (!asset) continue;

        // Interpolate Z within segment for butter-smooth vehicle depth
        const carPct = (car.z % SEGMENT_LENGTH) / SEGMENT_LENGTH;
        const scale = seg.p1.screen.scale + (seg.p2.screen.scale - seg.p1.screen.scale) * carPct;
        const roadHalfW = seg.p1.screen.w + (seg.p2.screen.w - seg.p1.screen.w) * carPct;
        const screenX =
          seg.p1.screen.x +
          (seg.p2.screen.x - seg.p1.screen.x) * carPct +
          scale * car.offset * ROAD_WIDTH * W * 0.5;
        const screenY = seg.p1.screen.y + (seg.p2.screen.y - seg.p1.screen.y) * carPct;

        // 1 lane width = 0.5 * roadHalfW -> cars occupy 74%-92% of a lane!
        const laneWidthFactor =
          car.kind === 'truck'
            ? 0.46
            : car.kind === 'van'
              ? 0.41
              : car.isRival
                ? 0.41
                : car.kind === 'hatch'
                  ? 0.35
                  : 0.38;
        const destW = roadHalfW * laneWidthFactor;
        const destH = destW * (asset.h / asset.w);
        const dxPos = screenX - destW * 0.5;
        const dyPos = screenY - destH;

        this.drawClippedSprite(asset.canvas, dxPos, dyPos, destW, destH, seg.clip);

        // Extra dynamic lighting & indicators on vehicles if visible above hill clip
        if (screenY - destH * 0.3 < seg.clip && destW >= 7) {
          // Glowing red taillight bloom in dusk/night/tunnel
          if (car.kind !== 'oncoming' && (palette.headlightStrength > 0.25 || seg.tunnel > 0.3)) {
            const glowA = Math.min(0.62, (palette.headlightStrength + seg.tunnel * 0.4) * 0.48);
            ctx.fillStyle = `rgba(255,32,68,${glowA.toFixed(2)})`;
            const gw = Math.max(2, destW * 0.22);
            const gh = Math.max(2, destH * 0.16);
            ctx.fillRect(Math.round(dxPos + destW * 0.1), Math.round(dyPos + destH * 0.52), Math.round(gw), Math.round(gh));
            ctx.fillRect(Math.round(dxPos + destW * 0.68), Math.round(dyPos + destH * 0.52), Math.round(gw), Math.round(gh));
          }

          // Blazing headlight flare on oncoming fast-lane hazards!
          if (car.kind === 'oncoming') {
            ctx.fillStyle = 'rgba(255,250,190,0.65)';
            const r = Math.max(2, destW * 0.2);
            ctx.fillRect(Math.round(dxPos + destW * 0.08), Math.round(dyPos + destH * 0.46), Math.round(r), Math.round(r));
            ctx.fillRect(Math.round(dxPos + destW * 0.72), Math.round(dyPos + destH * 0.46), Math.round(r), Math.round(r));
          }

          // Blinking amber turn signal for lane-changing civilian cars!
          if (car.turnSignal !== 0 && Math.floor(this.animTime * 9) % 2 === 0) {
            ctx.fillStyle = '#ffbc22';
            const bx = car.turnSignal < 0 ? dxPos + destW * 0.06 : dxPos + destW * 0.82;
            ctx.fillRect(Math.round(bx), Math.round(dyPos + destH * 0.5), Math.max(2, Math.round(destW * 0.14)), Math.max(2, Math.round(destH * 0.14)));
          }

          // Crisp floating Rival tag so player instantly spots race opponents!
          if (car.isRival && destW >= 11) {
            this.drawRivalMarker(screenX, dyPos - 5, car.rivalColor ?? '#2ae8ff', car.rivalNumber);
          }
        }
      }
    }

    // 4. Player Headlight Beam Cone on dark midnight / tunnel asphalt
    if (palette.headlightStrength > 0.35 || baseSeg.tunnel > 0.3) {
      const beamAlpha = Math.min(0.24, (palette.headlightStrength + baseSeg.tunnel * 0.35) * 0.18);
      const grad = ctx.createLinearGradient(W * 0.5, H * 0.82, W * 0.5, horizonY + 14);
      grad.addColorStop(0, `rgba(220,242,255,${beamAlpha.toFixed(3)})`);
      grad.addColorStop(1, 'rgba(220,242,255,0)');
      ctx.fillStyle = grad;
      ctx.beginPath();
      ctx.moveTo(W * 0.4, H * 0.83);
      ctx.lineTo(W * 0.6, H * 0.83);
      ctx.lineTo(W * 0.74, horizonY + 18);
      ctx.lineTo(W * 0.26, horizonY + 18);
      ctx.closePath();
      ctx.fill();
    }

    // 5. Player Widebody Supercar
    this.drawPlayerCar(sim, W, H);

    // 6. Sparks, Slipstream Streaks & Nitro Speed Lines
    this.drawEffects(sim, W, H);

    // 7. In-Viewport Arcade Action Cues (Oncoming warning, Countdown, Floating Popups)
    this.drawViewportOverlays(sim, W, H);

    ctx.restore();
  }

  private drawSkyAndBackdrop(
    pal: ZonePalette,
    W: number,
    H: number,
    horizonY: number,
    sim: GameSimulation,
    bridgeAmount: number,
  ) {
    const ctx = this.ctx;

    // Banded retro 16-bit sky gradient (12 stepped horizontal pixel bands for authentic dithered look!)
    const bands = 14;
    const bandH = Math.ceil((horizonY + 4) / bands);
    for (let i = 0; i < bands; i++) {
      const t = i / (bands - 1);
      let c;
      if (t < 0.55) {
        const u = t / 0.55;
        c = {
          r: Math.round(pal.skyTop.r + (pal.skyMid.r - pal.skyTop.r) * u),
          g: Math.round(pal.skyTop.g + (pal.skyMid.g - pal.skyTop.g) * u),
          b: Math.round(pal.skyTop.b + (pal.skyMid.b - pal.skyTop.b) * u),
        };
      } else {
        const u = (t - 0.55) / 0.45;
        c = {
          r: Math.round(pal.skyMid.r + (pal.skyHorizon.r - pal.skyMid.r) * u),
          g: Math.round(pal.skyMid.g + (pal.skyHorizon.g - pal.skyMid.g) * u),
          b: Math.round(pal.skyMid.b + (pal.skyHorizon.b - pal.skyMid.b) * u),
        };
      }
      ctx.fillStyle = toCss(c);
      ctx.fillRect(0, i * bandH, W, bandH + 1);
    }

    // Ground fill below horizon (fallback before road segments paint)
    ctx.fillStyle = toCss(pal.terrainDark);
    ctx.fillRect(0, horizonY, W, H - horizonY);

    // Twinkling pixel stars
    if (pal.starsAlpha > 0.05) {
      for (const s of this.stars) {
        const twinkle = 0.55 + 0.45 * Math.sin(this.animTime * 3.2 + s.phase);
        const sx = Math.round(((s.x * W - sim.skyOffset * 0.25) % W + W) % W);
        const sy = Math.round(s.y * horizonY * 1.9);
        if (sy < horizonY - 12) {
          ctx.fillStyle = `rgba(235,244,255,${(pal.starsAlpha * twinkle).toFixed(2)})`;
          ctx.fillRect(sx, sy, s.bright ? 2 : 1, 1);
        }
      }
    }

    // Iconic Striped Synthwave Sunset Sun (in Sunset Coast & Twilight Bay)
    if (pal.sunAlpha > 0.04) {
      const sunRadius = 28;
      const sunX = Math.round(W * 0.5 - ((sim.skyOffset * 0.35) % 80));
      const sunY = Math.round(horizonY - sunRadius * 0.58);

      ctx.save();
      ctx.globalAlpha = pal.sunAlpha;

      // Soft circular radial sunset glow behind sun
      const sunGlow = ctx.createRadialGradient(sunX, sunY, sunRadius * 0.4, sunX, sunY, sunRadius * 1.9);
      sunGlow.addColorStop(0, toCss(pal.skyHorizon, 0.42));
      sunGlow.addColorStop(1, toCss(pal.skyHorizon, 0));
      ctx.fillStyle = sunGlow;
      ctx.fillRect(0, Math.max(0, sunY - sunRadius * 2), W, horizonY - Math.max(0, sunY - sunRadius * 2));

      // Draw sliced retro pixel circle!
      for (let dy = -sunRadius; dy <= sunRadius; dy++) {
        const py = sunY + dy;
        if (py >= horizonY) break;
        // Classic synthwave horizontal cutlines in lower half of sun
        if (dy > 3 && (dy % 5 === 0 || (dy > 14 && dy % 5 === 1))) continue;
        const span = Math.round(Math.sqrt(sunRadius * sunRadius - dy * dy));
        const t = (dy + sunRadius) / (sunRadius * 2);
        const cr = Math.round(pal.sunTop.r + (pal.sunBottom.r - pal.sunTop.r) * t);
        const cg = Math.round(pal.sunTop.g + (pal.sunBottom.g - pal.sunTop.g) * t);
        const cb = Math.round(pal.sunTop.b + (pal.sunBottom.b - pal.sunTop.b) * t);
        ctx.fillStyle = `rgb(${cr},${cg},${cb})`;
        ctx.fillRect(sunX - span, py, span * 2, 1);
      }
      ctx.restore();
    }

    // Distant coastal mountain ridge silhouette
    const mShift = ((sim.skyOffset * 0.7) % W + W) % W;
    ctx.fillStyle = toCss(pal.mountainFar);
    ctx.beginPath();
    ctx.moveTo(0, horizonY);
    for (let px = 0; px <= W + 16; px += 12) {
      const worldX = px + mShift;
      const mh =
        9 +
        Math.sin(worldX * 0.025) * 7 +
        Math.cos(worldX * 0.062) * 4 +
        Math.sin(worldX * 0.012) * 5;
      ctx.lineTo(px, Math.round(horizonY - Math.max(3, mh)));
    }
    ctx.lineTo(W, horizonY);
    ctx.closePath();
    ctx.fill();

    // Glowing Neon City Skyline (low distant coast in Sunset, towering neon metropolis by Midnight!)
    const cityShift = ((sim.cityOffset) % 512 + 512) % 512;
    const cityHeightScale = 0.42 + pal.headlightStrength * 0.72;
    const windowLitStrength = Math.max(0.28, pal.headlightStrength);
    for (let tile = -1; tile <= 1; tile++) {
      const baseOff = tile * 512 - cityShift;
      for (const b of this.buildings) {
        const bx = Math.round(baseOff + b.x);
        if (bx + b.w < 0 || bx > W) continue;
        // Keep a scenic open sunset sun bay in the middle during bright Sunset Coast
        const centerDist = Math.abs(bx + b.w * 0.5 - W * 0.5);
        const bayGapScale = pal.sunAlpha > 0.5 && centerDist < 42 ? 0.35 : 1.0;
        const bh = Math.max(6, Math.round(b.h * cityHeightScale * bayGapScale));
        const by = horizonY - bh;
        ctx.fillStyle = toCss(pal.citySilhouette);
        ctx.fillRect(bx, by, b.w, bh);

        // Neon roof accent line
        ctx.fillStyle = b.accent;
        ctx.globalAlpha = 0.35 + windowLitStrength * 0.55;
        ctx.fillRect(bx + 1, by, b.w - 2, 1);

        // Tiny lit pixel windows
        ctx.fillStyle = b.windowSeed % 3 === 0 ? '#ffd875' : b.accent;
        ctx.globalAlpha = windowLitStrength * 0.75;
        for (let wy = by + 4; wy < horizonY - 3; wy += 4) {
          for (let wx = bx + 2; wx < bx + b.w - 2; wx += 4) {
            if (((wx * 13 + wy * 7 + b.windowSeed) & 3) !== 0) {
              ctx.fillRect(wx, wy, 2, 2);
            }
          }
        }
        ctx.globalAlpha = 1;
      }
    }

    // Horizon neon haze strip
    ctx.fillStyle = toCss(pal.cityGlow, 0.22);
    ctx.fillRect(0, horizonY - 3, W, 4);

    // Bay water reflection band when on Twilight Bay Bridge
    if (bridgeAmount > 0.3) {
      ctx.fillStyle = 'rgba(22,42,88,0.65)';
      ctx.fillRect(0, horizonY, W, 16);
      // Shimmering sunset/neon reflections on water
      ctx.fillStyle = toCss(pal.cityGlow, 0.42);
      for (let i = 0; i < 9; i++) {
        const ry = horizonY + 2 + i * 2;
        const rw = 18 + ((i * 19 + Math.floor(this.animTime * 12)) % 28);
        const rx = Math.round(W * 0.5 - rw * 0.5 + Math.sin(this.animTime * 2 + i) * 14);
        ctx.fillRect(rx, ry, rw, 1);
      }
    }
  }

  private drawRoadSegment(seg: RoadSegment, pal: ZonePalette, W: number, distIdx: number) {
    const ctx = this.ctx;
    const p1 = seg.p1.screen;
    const p2 = seg.p2.screen;
    const isLight = Math.floor(seg.index / RUMBLE_LENGTH) % 2 === 0;

    // 1. Off-road terrain (or deep bay water when on bridge!)
    if (seg.bridge > 0.5) {
      ctx.fillStyle = isLight ? '#152546' : '#101d3a';
    } else {
      ctx.fillStyle = toCss(isLight ? pal.terrainLight : pal.terrainDark);
    }
    ctx.fillRect(0, p2.y, W, p1.y - p2.y + 1);

    // 2. Shoulder / Bridge deck concrete apron
    const r1 = p1.w * 1.16;
    const r2 = p2.w * 1.16;
    const curbColor = toCss(isLight ? pal.rumbleLight : pal.rumbleDark);
    this.drawQuad(p1.x, p1.y, r1, p2.x, p2.y, r2, curbColor);

    // 3. Asphalt 4-lane road surface
    const roadColor = toCss(isLight ? pal.roadLight : pal.roadDark);
    this.drawQuad(p1.x, p1.y, p1.w, p2.x, p2.y, p2.w, roadColor);

    // 4. Bridge outer steel safety rails
    if (seg.bridge > 0.5) {
      const railColor = isLight ? '#5a6b98' : '#3d4a6e';
      const railW1 = Math.max(1, p1.w * 0.04);
      const railW2 = Math.max(1, p2.w * 0.04);
      this.drawQuad(p1.x - r1, p1.y, railW1, p2.x - r2, p2.y, railW2, railColor);
      this.drawQuad(p1.x + r1, p1.y, railW1, p2.x + r2, p2.y, railW2, railColor);
    }

    // 5. Crisp 4-Lane Divider Markings (3 inner dividers: center double amber + outer dashed white!)
    // Center divider (solid double-amber line separating left 2 & right 2 lanes)
    const centerW1 = Math.max(1, p1.w * 0.018);
    const centerW2 = Math.max(1, p2.w * 0.018);
    this.drawQuad(p1.x, p1.y, centerW1, p2.x, p2.y, centerW2, toCss(pal.laneMarker, 0.85));

    // Outer lane dashes (between lane 0/1 at -0.5 and lane 2/3 at +0.5)
    if (isLight) {
      const dashW1 = Math.max(1, p1.w * 0.015);
      const dashW2 = Math.max(1, p2.w * 0.015);
      const dashCol = toCss(pal.laneMarker, 0.72);
      this.drawQuad(p1.x - p1.w * 0.5, p1.y, dashW1, p2.x - p2.w * 0.5, p2.y, dashW2, dashCol);
      this.drawQuad(p1.x + p1.w * 0.5, p1.y, dashW1, p2.x + p2.w * 0.5, p2.y, dashW2, dashCol);
    }

    // Checkered road strip on Finish / Checkpoint segment!
    if (seg.isFinish || seg.checkpointIndex >= 0) {
      const cells = 10;
      const cellW1 = (p1.w * 2) / cells;
      const cellW2 = (p2.w * 2) / cells;
      for (let c = 0; c < cells; c++) {
        const cx1 = p1.x - p1.w + (c + 0.5) * cellW1;
        const cx2 = p2.x - p2.w + (c + 0.5) * cellW2;
        const col = seg.isFinish
          ? c % 2 === 0
            ? '#ffffff'
            : '#141620'
          : c % 2 === 0
            ? '#38f4ff'
            : '#ff3ca8';
        this.drawQuad(cx1, p1.y, cellW1 * 0.52, cx2, p2.y, cellW2 * 0.52, col);
      }
    }

    // Distance atmospheric horizon fog blend for deep 2.5D depth perception
    if (distIdx > DRAW_DISTANCE * 0.62) {
      const fogT = Math.min(0.75, ((distIdx - DRAW_DISTANCE * 0.62) / (DRAW_DISTANCE * 0.38)) * 0.75);
      ctx.fillStyle = toCss(pal.fog, fogT);
      ctx.fillRect(0, p2.y, W, p1.y - p2.y + 1);
    }
  }

  private drawTunnelSegment(seg: RoadSegment, W: number, distIdx: number) {
    const ctx = this.ctx;
    const p1 = seg.p1.screen;
    const p2 = seg.p2.screen;
    if (p2.y >= p1.y) return;

    const wallH1 = p1.w * 0.92;
    const wallH2 = p2.w * 0.92;
    const roofY1 = p1.y - wallH1;
    const roofY2 = p2.y - wallH2;
    const isRib = seg.index % 6 === 0;
    const alpha = Math.min(0.95, seg.tunnel * 0.94);

    ctx.save();
    ctx.globalAlpha = alpha;

    // Dark tunnel walls left & right
    ctx.fillStyle = isRib ? '#1e253b' : '#101424';
    // Left wall
    ctx.beginPath();
    ctx.moveTo(0, p1.y);
    ctx.lineTo(p1.x - p1.w * 1.16, p1.y);
    ctx.lineTo(p2.x - p2.w * 1.16, p2.y);
    ctx.lineTo(0, p2.y);
    ctx.closePath();
    ctx.fill();

    // Right wall
    ctx.beginPath();
    ctx.moveTo(W, p1.y);
    ctx.lineTo(p1.x + p1.w * 1.16, p1.y);
    ctx.lineTo(p2.x + p2.w * 1.16, p2.y);
    ctx.lineTo(W, p2.y);
    ctx.closePath();
    ctx.fill();

    // Overhead tunnel ceiling slab
    ctx.fillStyle = isRib ? '#232c46' : '#0d1120';
    ctx.beginPath();
    ctx.moveTo(0, Math.max(0, roofY1));
    ctx.lineTo(W, Math.max(0, roofY1));
    ctx.lineTo(W, Math.max(0, roofY2));
    ctx.lineTo(0, Math.max(0, roofY2));
    ctx.closePath();
    ctx.fill();

    // Glowing overhead neon light bars every 6 segments!
    if (isRib && distIdx < 90 && roofY1 > 0 && roofY1 < seg.clip) {
      const stripW = Math.max(4, p1.w * 0.55);
      const stripH = Math.max(2, Math.round(p1.w * 0.045));
      const neonColor = seg.index % 12 === 0 ? '#3ef0ff' : '#ffae38';
      ctx.fillStyle = neonColor;
      ctx.fillRect(Math.round(p1.x - stripW), Math.round(roofY1), Math.round(stripW * 2), stripH);
      // Side wall safety reflector dots
      ctx.fillStyle = '#ff4488';
      ctx.fillRect(Math.round(p1.x - p1.w * 1.12), Math.round(p1.y - wallH1 * 0.35), Math.max(2, stripH), stripH);
      ctx.fillRect(Math.round(p1.x + p1.w * 1.1), Math.round(p1.y - wallH1 * 0.35), Math.max(2, stripH), stripH);
    }

    ctx.restore();
  }

  private drawRoadArch(seg: RoadSegment, label: string, isFinish: boolean) {
    const ctx = this.ctx;
    const p = seg.p1.screen;
    if (p.w < 12 || p.y > seg.clip + 20) return;

    const archH = Math.round(p.w * 0.85);
    const leftX = Math.round(p.x - p.w * 1.18);
    const rightX = Math.round(p.x + p.w * 1.18);
    const topY = Math.round(p.y - archH);
    const pillarW = Math.max(2, Math.round(p.w * 0.08));
    const bannerH = Math.max(5, Math.round(p.w * 0.19));

    if (topY > seg.clip) return;

    // Steel gantry legs
    ctx.fillStyle = '#252c44';
    const legH = Math.min(archH, seg.clip - topY);
    ctx.fillRect(leftX - pillarW, topY, pillarW, legH);
    ctx.fillRect(rightX, topY, pillarW, legH);

    // Top glowing banner
    const spanW = rightX - leftX + pillarW * 2;
    ctx.fillStyle = isFinish ? '#141622' : '#141c34';
    ctx.fillRect(leftX - pillarW, topY, spanW, bannerH);

    // Neon trim top & bottom
    ctx.fillStyle = isFinish ? '#ffd93b' : '#36f0ff';
    ctx.fillRect(leftX - pillarW, topY, spanW, Math.max(1, Math.round(bannerH * 0.18)));
    ctx.fillStyle = isFinish ? '#ff3a66' : '#ff3da6';
    ctx.fillRect(leftX - pillarW, topY + bannerH - Math.max(1, Math.round(bannerH * 0.18)), spanW, Math.max(1, Math.round(bannerH * 0.18)));

    if (p.w > 34) {
      ctx.fillStyle = '#ffffff';
      ctx.font = `bold ${Math.max(7, Math.min(13, Math.round(bannerH * 0.65)))}px monospace`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(label, p.x, topY + bannerH * 0.52);
    }
  }

  private drawClippedSprite(
    img: HTMLCanvasElement,
    destX: number,
    destY: number,
    destW: number,
    destH: number,
    clipY: number,
  ) {
    if (destW < 1 || destH < 1) return;
    const clipH = Math.max(0, destY + destH - clipY);
    if (clipH >= destH) return;

    const visibleH = destH - clipH;
    const srcH = img.height * (visibleH / destH);

    this.ctx.drawImage(
      img,
      0,
      0,
      img.width,
      srcH,
      Math.round(destX),
      Math.round(destY),
      Math.round(destW),
      Math.round(visibleH),
    );
  }

  private drawRivalMarker(cx: number, y: number, color: string, num?: number) {
    const ctx = this.ctx;
    const iy = Math.round(y);
    const ix = Math.round(cx);
    // Crisp downward chevron arrow
    ctx.fillStyle = '#0c0e18';
    ctx.fillRect(ix - 5, iy - 5, 10, 6);
    ctx.fillStyle = color;
    ctx.fillRect(ix - 4, iy - 4, 8, 4);
    ctx.fillRect(ix - 2, iy, 4, 2);
    ctx.fillRect(ix - 1, iy + 2, 2, 1);

    if (num !== undefined) {
      ctx.fillStyle = '#0b0c14';
      ctx.font = 'bold 6px monospace';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(`#${num}`, ix, iy - 2);
    }
  }

  private drawPlayerCar(sim: GameSimulation, W: number, H: number) {
    const ctx = this.ctx;

    // Brief translucent recovery blink after impact (keeps car readable at all times!)
    const isRecoveryBlink = sim.invulnTimer > 0 && Math.floor(this.animTime * 18) % 2 === 0;
    ctx.save();
    if (isRecoveryBlink) {
      ctx.globalAlpha = 0.45;
    }

    // Choose crisp 5-step steering lean sprite
    let spriteId: keyof SpriteAtlas = 'player_straight';
    if (sim.steerVisual < -0.58) spriteId = 'player_hard_left';
    else if (sim.steerVisual < -0.16) spriteId = 'player_left';
    else if (sim.steerVisual > 0.58) spriteId = 'player_hard_right';
    else if (sim.steerVisual > 0.16) spriteId = 'player_right';

    const asset = this.atlas[spriteId];
    const scale = 1.48;
    const destW = Math.round(asset.w * scale);
    const destH = Math.round(asset.h * scale);

    // Subtle suspension bounce proportional to speed & off-road rumble
    const offRoad = Math.abs(sim.playerX) > 1.04;
    const speedPct = sim.speed / MAX_NORMAL_SPEED;
    const bounceAmp = speedPct > 0.05 ? (offRoad ? 2.5 : sim.isBoosting ? 1.5 : 0.8) : 0;
    const bounceY = Math.round(Math.sin(this.animTime * (offRoad ? 45 : 28)) * bounceAmp);

    const drawX = Math.round(W * 0.5 - destW * 0.5 + sim.steerVisual * 4);
    const drawY = Math.round(H - destH - 7 + bounceY);

    // Subtle neon underglow reflection on dark asphalt
    ctx.fillStyle = sim.isBoosting ? 'rgba(54,238,255,0.34)' : 'rgba(255,44,104,0.18)';
    ctx.fillRect(drawX + 8, drawY + destH - 5, destW - 16, 4);

    ctx.drawImage(asset.canvas, drawX, drawY, destW, destH);

    // Extra blazing red brake light flare when braking
    if (sim.isBraking && sim.phase === 'playing') {
      ctx.fillStyle = 'rgba(255,34,62,0.75)';
      ctx.fillRect(drawX + 11, drawY + Math.round(destH * 0.54), 19, 6);
      ctx.fillRect(drawX + destW - 30, drawY + Math.round(destH * 0.54), 19, 6);
      ctx.fillStyle = '#ffe0e0';
      ctx.fillRect(drawX + 15, drawY + Math.round(destH * 0.57), 11, 2);
      ctx.fillRect(drawX + destW - 26, drawY + Math.round(destH * 0.57), 11, 2);
    }

    // Twin pulsing Neon Nitro Exhaust Flames!
    if (sim.isBoosting) {
      const flicker = Math.floor(this.animTime * 40) % 3;
      const flameH = 9 + flicker * 4;
      const leftEx = drawX + 24;
      const rightEx = drawX + destW - 30;
      const ey = drawY + destH - 8;

      for (const ex of [leftEx, rightEx]) {
        ctx.fillStyle = '#ff2ea6';
        ctx.fillRect(ex - 2, ey, 8, flameH);
        ctx.fillStyle = '#38f4ff';
        ctx.fillRect(ex, ey, 4, Math.max(4, flameH - 3));
        ctx.fillStyle = '#ffffff';
        ctx.fillRect(ex + 1, ey, 2, Math.max(2, flameH - 6));
      }
    }
    ctx.restore();
  }

  private drawEffects(sim: GameSimulation, W: number, H: number) {
    const ctx = this.ctx;

    // Collision / shoulder sparks
    for (const p of sim.particles) {
      const alpha = Math.max(0, p.life / p.maxLife);
      ctx.fillStyle = p.color;
      ctx.globalAlpha = alpha;
      ctx.fillRect(Math.round(p.x * W), Math.round(p.y * H), p.size, p.size);
    }
    ctx.globalAlpha = 1;

    // Slipstream drafting wind streaks!
    if (sim.isDrafting && sim.phase === 'playing') {
      ctx.fillStyle = 'rgba(72,242,255,0.55)';
      for (let i = 0; i < 6; i++) {
        const t = ((this.animTime * 4.5 + i * 0.17) % 1);
        const side = i % 2 === 0 ? -1 : 1;
        const sx = Math.round(W * 0.5 + side * (22 + t * 24));
        const sy = Math.round(H * 0.58 + t * H * 0.34);
        ctx.fillRect(sx, sy, 2, 10 + Math.round(t * 10));
      }
    }

    // Nitro Boost edge speed lines + initial flash
    if (sim.isBoosting) {
      ctx.strokeStyle = 'rgba(70,244,255,0.48)';
      ctx.lineWidth = 1;
      for (let i = 0; i < 12; i++) {
        const angle = (i / 12) * Math.PI * 2 + Math.floor(this.animTime * 22) * 0.23;
        const r1 = 76 + ((i * 19 + Math.floor(this.animTime * 60)) % 24);
        const r2 = 158;
        ctx.beginPath();
        ctx.moveTo(W * 0.5 + Math.cos(angle) * r1, H * 0.5 + Math.sin(angle) * r1);
        ctx.lineTo(W * 0.5 + Math.cos(angle) * r2, H * 0.5 + Math.sin(angle) * r2);
        ctx.stroke();
      }
    }

    if (sim.boostFlash > 0) {
      ctx.fillStyle = `rgba(80,245,255,${(sim.boostFlash * 0.55).toFixed(2)})`;
      ctx.fillRect(0, 0, W, H);
    }
  }

  private drawViewportOverlays(sim: GameSimulation, W: number, H: number) {
    const ctx = this.ctx;

    // Subtle zone & combo header chips (never clutters road view)
    if (sim.phase === 'playing') {
      // Zone name pill top-left
      const seg = sim.track.segments[sim.getPlayerSegmentIndex()];
      const zoneName = samplePalette(seg?.zone ?? 0).name;
      ctx.fillStyle = 'rgba(10,12,24,0.62)';
      ctx.fillRect(6, 6, 86, 13);
      ctx.fillStyle = '#3ef0ff';
      ctx.fillRect(6, 6, 2, 13);
      ctx.fillStyle = '#e8f4ff';
      ctx.font = 'bold 7px monospace';
      ctx.textAlign = 'left';
      ctx.textBaseline = 'middle';
      ctx.fillText(zoneName, 11, 13);

      // Score / Combo chip top-right
      ctx.fillStyle = 'rgba(10,12,24,0.62)';
      ctx.fillRect(W - 86, 6, 80, 13);
      ctx.fillStyle = sim.combo > 1 ? '#ff46a6' : '#ffd84c';
      ctx.fillRect(W - 8, 6, 2, 13);
      ctx.fillStyle = '#ffffff';
      ctx.textAlign = 'right';
      const rightText = sim.combo > 1 ? `COMBO x${sim.combo}` : `${sim.score.toLocaleString()}`;
      ctx.fillText(rightText, W - 11, 13);

      // Drafting badge when actively slipstreaming
      if (sim.isDrafting) {
        ctx.fillStyle = 'rgba(10,20,38,0.75)';
        ctx.fillRect(W * 0.5 - 32, 6, 64, 13);
        ctx.fillStyle = '#42f5ff';
        ctx.textAlign = 'center';
        ctx.fillText('DRAFT +N2O', W * 0.5, 13);
      }

      // Oncoming fast-lane hazard flashing chevron!
      if (sim.oncomingWarningLane !== null && Math.floor(this.animTime * 12) % 2 === 0) {
        const warnX = Math.round(W * 0.24);
        ctx.fillStyle = 'rgba(255,34,74,0.88)';
        ctx.fillRect(warnX - 28, 24, 56, 14);
        ctx.fillStyle = '#ffffff';
        ctx.font = 'bold 8px monospace';
        ctx.textAlign = 'center';
        ctx.fillText('! ONCOMING', warnX, 31);
      }
    }

    // Countdown 3..2..1 banner
    if (sim.phase === 'countdown') {
      const val = Math.max(1, Math.ceil(sim.countdownTimer));
      const boxW = 54;
      const boxH = 44;
      ctx.fillStyle = 'rgba(10,12,26,0.8)';
      ctx.fillRect(W * 0.5 - boxW * 0.5, H * 0.34 - boxH * 0.5, boxW, boxH);
      ctx.strokeStyle = val === 1 ? '#4eff8a' : '#ffd84c';
      ctx.lineWidth = 2;
      ctx.strokeRect(W * 0.5 - boxW * 0.5, H * 0.34 - boxH * 0.5, boxW, boxH);
      ctx.fillStyle = val === 1 ? '#4eff8a' : '#ffd84c';
      ctx.font = 'bold 26px monospace';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(String(val), W * 0.5, H * 0.34 + 1);
    }

    // Floating popups (NEAR MISS, CHECKPOINT +19s, RIVAL PASSED!)
    for (let i = 0; i < sim.popups.length; i++) {
      const pop = sim.popups[i];
      const alpha = Math.min(1, (pop.life / pop.maxLife) * 2.2);
      const py = Math.round(H * 0.27 + pop.yOffset - i * 21);
      ctx.save();
      ctx.globalAlpha = alpha;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      const fontSize = Math.round(9.5 * pop.scale);
      ctx.font = `bold ${fontSize}px monospace`;
      const textW = Math.max(ctx.measureText(pop.text).width + 14, 78);
      const boxH = pop.subtext ? 22 : 14;
      ctx.fillStyle = 'rgba(8,10,22,0.82)';
      ctx.fillRect(Math.round(W * 0.5 - textW * 0.5), py - 7, Math.round(textW), boxH);
      ctx.fillStyle = pop.color;
      ctx.fillRect(Math.round(W * 0.5 - textW * 0.5), py - 7, 2, boxH);
      ctx.fillRect(Math.round(W * 0.5 + textW * 0.5 - 2), py - 7, 2, boxH);

      ctx.fillStyle = pop.color;
      ctx.fillText(pop.text, W * 0.5, py);

      if (pop.subtext) {
        ctx.font = 'bold 7px monospace';
        ctx.fillStyle = '#edf4ff';
        ctx.fillText(pop.subtext, W * 0.5, py + 10);
      }
      ctx.restore();
    }
  }
}
