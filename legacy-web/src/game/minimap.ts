import { GameSimulation } from './simulation';
import { SEGMENT_LENGTH } from './types';

export class TrackMinimap {
  private canvas: HTMLCanvasElement;
  private ctx: CanvasRenderingContext2D;
  private animTime = 0;

  constructor(canvas: HTMLCanvasElement) {
    this.canvas = canvas;
    const ctx = canvas.getContext('2d');
    if (!ctx) throw new Error('Could not get minimap 2D context');
    this.ctx = ctx;
    this.ctx.imageSmoothingEnabled = false;
  }

  public render(sim: GameSimulation, dt: number) {
    this.animTime += dt;
    const ctx = this.ctx;
    const W = this.canvas.width;
    const H = this.canvas.height;
    const track = sim.track;
    const segs = track.segments;
    if (segs.length === 0) return;

    // Dark retro LCD radar background
    ctx.fillStyle = '#09101a';
    ctx.fillRect(0, 0, W, H);

    // Subtle radar grid ticks
    ctx.strokeStyle = 'rgba(48, 224, 255, 0.1)';
    ctx.lineWidth = 1;
    for (let gx = 16; gx < W; gx += 16) {
      ctx.beginPath();
      ctx.moveTo(gx + 0.5, 0);
      ctx.lineTo(gx + 0.5, H);
      ctx.stroke();
    }
    for (let gy = 14; gy < H; gy += 14) {
      ctx.beginPath();
      ctx.moveTo(0, gy + 0.5);
      ctx.lineTo(W, gy + 0.5);
      ctx.stroke();
    }

    const playerIdx = sim.getPlayerSegmentIndex();

    if (sim.mode === 'race') {
      this.renderRaceRoute(sim, playerIdx, W, H);
    } else {
      this.renderEndlessRadar(sim, playerIdx, W, H);
    }

    // Subtle upcoming sharp-turn indicator chevron in top-right of mini-map!
    if (sim.phase === 'playing' && sim.upcomingTurn !== 0) {
      const blink = Math.floor(this.animTime * 8) % 2 === 0;
      const sharp = Math.abs(sim.upcomingTurn) === 2;
      ctx.fillStyle = sharp
        ? blink
          ? '#ff406e'
          : '#ffb838'
        : '#3ef0ff';
      ctx.font = 'bold 9px monospace';
      ctx.textAlign = 'right';
      ctx.textBaseline = 'top';
      const arrow =
        sim.upcomingTurn === -2
          ? '◄◄'
          : sim.upcomingTurn === -1
            ? '◄'
            : sim.upcomingTurn === 1
              ? '►'
              : '►►';
      ctx.fillText(arrow, W - 4, 3);
    }
  }

  private renderRaceRoute(sim: GameSimulation, playerIdx: number, W: number, H: number) {
    const ctx = this.ctx;
    const track = sim.track;
    const segs = track.segments;
    const finishIdx = Math.min(segs.length - 1, track.finishSegment);

    const pad = 9;
    const spanX = Math.max(1, track.mapMaxX - track.mapMinX);
    const spanY = Math.max(1, track.mapMaxY - track.mapMinY);
    const scale = Math.min((W - pad * 2) / spanX, (H - pad * 2) / spanY);
    const offX = (W - spanX * scale) * 0.5 - track.mapMinX * scale;
    const offY = (H - spanY * scale) * 0.5 - track.mapMinY * scale;

    const toScreen = (idx: number): [number, number] => {
      const s = segs[Math.max(0, Math.min(finishIdx, idx))];
      return [s.mapX * scale + offX, s.mapY * scale + offY];
    };

    // Full route track outline (dim unvisited path)
    ctx.strokeStyle = 'rgba(130, 170, 215, 0.34)';
    ctx.lineWidth = 3;
    ctx.lineJoin = 'round';
    ctx.lineCap = 'round';
    ctx.beginPath();
    for (let i = 0; i <= finishIdx; i += 6) {
      const [sx, sy] = toScreen(i);
      if (i === 0) ctx.moveTo(sx, sy);
      else ctx.lineTo(sx, sy);
    }
    const [fx, fy] = toScreen(finishIdx);
    ctx.lineTo(fx, fy);
    ctx.stroke();

    // Bright cyan completed route trail behind player
    ctx.strokeStyle = '#2ad8ff';
    ctx.lineWidth = 2;
    ctx.beginPath();
    const clampedP = Math.min(finishIdx, playerIdx);
    for (let i = 0; i <= clampedP; i += 6) {
      const [sx, sy] = toScreen(i);
      if (i === 0) ctx.moveTo(sx, sy);
      else ctx.lineTo(sx, sy);
    }
    const [px, py] = toScreen(clampedP);
    ctx.lineTo(px, py);
    ctx.stroke();

    // Checkpoint markers (amber pips)
    for (let c = 0; c < track.checkpointSegments.length; c++) {
      const [cx, cy] = toScreen(track.checkpointSegments[c]);
      const passed = playerIdx >= track.checkpointSegments[c];
      ctx.fillStyle = passed ? '#4eff9c' : '#ffbe32';
      ctx.fillRect(Math.round(cx - 2), Math.round(cy - 2), 4, 4);
    }

    // Finish checkered pip
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(Math.round(fx - 3), Math.round(fy - 3), 6, 6);
    ctx.fillStyle = '#ff3868';
    ctx.fillRect(Math.round(fx - 2), Math.round(fy - 2), 2, 2);
    ctx.fillRect(Math.round(fx), Math.round(fy), 2, 2);

    // Rival racer blips!
    for (const car of sim.cars) {
      if (!car.isRival) continue;
      const rIdx = Math.floor(car.z / SEGMENT_LENGTH);
      const [rx, ry] = toScreen(rIdx);
      ctx.fillStyle = car.rivalColor ?? '#ffe048';
      ctx.fillRect(Math.round(rx - 1.5), Math.round(ry - 1.5), 3, 3);
    }

    // Pulsing Player blip on top!
    const pulse = Math.floor(this.animTime * 6) % 2 === 0;
    ctx.fillStyle = 'rgba(255, 58, 108, 0.45)';
    ctx.fillRect(Math.round(px - 4), Math.round(py - 4), 8, 8);
    ctx.fillStyle = pulse ? '#ffffff' : '#ff3a66';
    ctx.fillRect(Math.round(px - 2), Math.round(py - 2), 4, 4);
  }

  private renderEndlessRadar(sim: GameSimulation, playerIdx: number, W: number, H: number) {
    const ctx = this.ctx;
    const segs = sim.track.segments;
    const anchor = segs[playerIdx];
    if (!anchor) return;

    // Rotate upcoming 145 segments relative to player's current heading so "up" is always straight ahead!
    const cosH = Math.cos(-anchor.mapHeading);
    const sinH = Math.sin(-anchor.mapHeading);
    const scale = 0.56;
    const originX = W * 0.5;
    const originY = H * 0.82;

    const projectLocal = (idx: number): [number, number] => {
      const s = segs[Math.max(0, Math.min(segs.length - 1, idx))];
      const dx = s.mapX - anchor.mapX;
      const dy = s.mapY - anchor.mapY;
      const rx = dx * cosH - dy * sinH;
      const ry = dx * sinH + dy * cosH;
      return [originX + rx * scale, originY + ry * scale];
    };

    const lookBack = Math.max(0, playerIdx - 22);
    const lookAhead = Math.min(segs.length - 1, playerIdx + 145);

    // Draw curving upcoming highway ribbon
    ctx.strokeStyle = 'rgba(52, 232, 255, 0.72)';
    ctx.lineWidth = 3;
    ctx.lineJoin = 'round';
    ctx.beginPath();
    for (let i = lookBack; i <= lookAhead; i += 3) {
      const [sx, sy] = projectLocal(i);
      if (i === lookBack) ctx.moveTo(sx, sy);
      else ctx.lineTo(sx, sy);
    }
    ctx.stroke();

    // Upcoming checkpoints inside window
    for (const cpIdx of sim.track.checkpointSegments) {
      if (cpIdx >= lookBack && cpIdx <= lookAhead) {
        const [cx, cy] = projectLocal(cpIdx);
        ctx.fillStyle = '#ffbe32';
        ctx.fillRect(Math.round(cx - 3), Math.round(cy - 3), 6, 6);
      }
    }

    // Rival blips ahead/behind in window
    for (const car of sim.cars) {
      if (!car.isRival) continue;
      const rIdx = Math.floor(car.z / SEGMENT_LENGTH);
      if (rIdx >= lookBack && rIdx <= lookAhead) {
        const [rx, ry] = projectLocal(rIdx);
        ctx.fillStyle = car.rivalColor ?? '#ffe048';
        ctx.fillRect(Math.round(rx - 2), Math.round(ry - 2), 4, 4);
      }
    }

    // Player chevron fixed at radar origin
    ctx.fillStyle = '#ff3866';
    ctx.beginPath();
    ctx.moveTo(originX, originY - 5);
    ctx.lineTo(originX + 4, originY + 3);
    ctx.lineTo(originX - 4, originY + 3);
    ctx.closePath();
    ctx.fill();
    ctx.fillStyle = '#ffffff';
    ctx.fillRect(Math.round(originX - 1), Math.round(originY - 2), 2, 2);

    // Subtle "INF" tag bottom-left
    ctx.fillStyle = 'rgba(62, 240, 255, 0.55)';
    ctx.font = 'bold 7px monospace';
    ctx.textAlign = 'left';
    ctx.textBaseline = 'bottom';
    ctx.fillText('INF', 3, H - 2);
  }
}
