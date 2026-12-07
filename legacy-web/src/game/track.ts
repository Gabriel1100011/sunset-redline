import {
  SEGMENT_LENGTH,
  type GameMode,
  type RoadPoint,
  type RoadSegment,
  type RoadsideProp,
  type SpriteId,
} from './types';

function makePoint(z: number, y: number): RoadPoint {
  return {
    world: { x: 0, y, z },
    camera: { x: 0, y: 0, z: 0 },
    screen: { x: 0, y: 0, w: 0, scale: 0 },
  };
}

function easeIn(a: number, b: number, t: number): number {
  return a + (b - a) * t * t;
}

function easeInOut(a: number, b: number, t: number): number {
  return a + (b - a) * (0.5 - Math.cos(t * Math.PI) * 0.5);
}

const BILLBOARDS: SpriteId[] = [
  'billboard_turbo',
  'billboard_redline',
  'billboard_coast',
  'billboard_neon',
];

export interface TrackData {
  mode: GameMode;
  segments: RoadSegment[];
  totalLength: number;
  finishSegment: number;
  checkpointSegments: number[];
  // Map bounding box (used in Race Mode to draw full stage map cleanly)
  mapMinX: number;
  mapMaxX: number;
  mapMinY: number;
  mapMaxY: number;
  // Endless generator cursor state
  endlessCursorHeading: number;
  endlessCursorX: number;
  endlessCursorY: number;
  endlessChunkCount: number;
  endlessNextCheckpoint: number;
}

interface BuilderState {
  segments: RoadSegment[];
  lastY: number;
  heading: number;
  mapX: number;
  mapY: number;
  checkpointSegments: number[];
  rngSeed: number;
}

function nextRand(state: BuilderState): number {
  state.rngSeed = (state.rngSeed * 1664525 + 1013904223) >>> 0;
  return state.rngSeed / 4294967296;
}

function addSegment(
  state: BuilderState,
  curve: number,
  y: number,
  zone: number,
  tunnel: number,
  bridge: number,
): RoadSegment {
  const index = state.segments.length;
  const p1 = makePoint(index * SEGMENT_LENGTH, state.lastY);
  const p2 = makePoint((index + 1) * SEGMENT_LENGTH, y);
  state.lastY = y;

  // Integrate 2D top-down map spline from road curvature
  state.heading += curve * 0.0115;
  state.mapX += Math.sin(state.heading);
  state.mapY -= Math.cos(state.heading);

  const seg: RoadSegment = {
    index,
    p1,
    p2,
    curve,
    zone,
    tunnel,
    bridge,
    checkpointIndex: -1,
    isFinish: false,
    sprites: [],
    cars: [],
    clip: 0,
    mapX: state.mapX,
    mapY: state.mapY,
    mapHeading: state.heading,
  };
  state.segments.push(seg);
  return seg;
}

function addRoadSection(
  state: BuilderState,
  enter: number,
  hold: number,
  leave: number,
  curve: number,
  hillY: number,
  zoneStart: number,
  zoneEnd: number,
  tunnelLevel = 0,
  bridgeLevel = 0,
) {
  const startY = state.lastY;
  const endY = startY + hillY * SEGMENT_LENGTH;
  const total = enter + hold + leave;
  if (total <= 0) return;

  for (let n = 0; n < enter; n++) {
    const t = (n + 1) / total;
    const zVal = zoneStart + (zoneEnd - zoneStart) * t;
    const c = easeIn(0, curve, n / Math.max(1, enter));
    const y = easeInOut(startY, endY, t);
    const tun = tunnelLevel > 0 ? easeIn(0, tunnelLevel, n / Math.max(1, enter)) : 0;
    const br = bridgeLevel > 0 ? easeIn(0, bridgeLevel, n / Math.max(1, enter)) : 0;
    addSegment(state, c, y, zVal, tun, br);
  }
  for (let n = 0; n < hold; n++) {
    const t = (enter + n + 1) / total;
    const zVal = zoneStart + (zoneEnd - zoneStart) * t;
    const y = easeInOut(startY, endY, t);
    addSegment(state, curve, y, zVal, tunnelLevel, bridgeLevel);
  }
  for (let n = 0; n < leave; n++) {
    const t = (enter + hold + n + 1) / total;
    const zVal = zoneStart + (zoneEnd - zoneStart) * t;
    const c = easeInOut(curve, 0, n / Math.max(1, leave));
    const y = easeInOut(startY, endY, t);
    const tun = tunnelLevel > 0 ? easeInOut(tunnelLevel, 0, n / Math.max(1, leave)) : 0;
    const br = bridgeLevel > 0 ? easeInOut(bridgeLevel, 0, n / Math.max(1, leave)) : 0;
    addSegment(state, c, y, zVal, tun, br);
  }
}

function decorateRange(state: BuilderState, startIdx: number, endIdx: number) {
  const segs = state.segments;
  for (let i = startIdx; i < endIdx && i < segs.length; i++) {
    const seg = segs[i];
    const zBand = Math.floor(((seg.zone % 4) + 4) % 4);
    const props: RoadsideProp[] = seg.sprites;

    // Inside deep tunnel: minimal outer props (ceiling & wall lights are drawn directly by renderer)
    if (seg.tunnel > 0.6) {
      continue;
    }

    // Bridge zone: towering suspension bridge pylons + sodium lamps
    if (seg.bridge > 0.5) {
      if (i % 34 === 0) {
        props.push({ sprite: 'bridge_tower', offset: -1.42, scale: 1.55 });
        props.push({ sprite: 'bridge_tower', offset: 1.42, scale: 1.55 });
      } else if (i % 10 === 0) {
        props.push({ sprite: 'lamp_left', offset: -1.16, scale: 1.05 });
        props.push({ sprite: 'lamp_right', offset: 1.16, scale: 1.05 });
      }
      continue;
    }

    // Zone 0: Sunset Palm Coast
    if (zBand === 0) {
      if (i % 7 === 0) {
        props.push({ sprite: 'palm_left', offset: -1.35 - (i % 3) * 0.22, scale: 1.25 });
      }
      if (i % 7 === 3) {
        props.push({ sprite: 'palm_right', offset: 1.35 + (i % 3) * 0.22, scale: 1.25 });
      }
      if (i % 16 === 0) {
        props.push({ sprite: 'lamp_left', offset: -1.18, scale: 1.0 });
        props.push({ sprite: 'lamp_right', offset: 1.18, scale: 1.0 });
      }
      if (i % 38 === 12) {
        const bb = BILLBOARDS[(i >> 3) % BILLBOARDS.length];
        props.push({ sprite: bb, offset: i % 76 < 38 ? -1.58 : 1.58, scale: 1.15 });
      }
      if (i % 19 === 6) {
        props.push({ sprite: 'rock_coast', offset: nextRand(state) > 0.5 ? -2.2 : 2.2, scale: 1.1 });
      }
    }
    // Zone 1: Twilight Bay approach/exit
    else if (zBand === 1) {
      if (i % 11 === 0) {
        props.push({ sprite: 'lamp_left', offset: -1.18, scale: 1.05 });
        props.push({ sprite: 'lamp_right', offset: 1.18, scale: 1.05 });
      }
      if (i % 18 === 5) {
        props.push({ sprite: 'palm_left', offset: -1.65, scale: 1.15 });
        props.push({ sprite: 'palm_right', offset: 1.65, scale: 1.15 });
      }
      if (i % 42 === 14) {
        const bb = BILLBOARDS[(i >> 2) % BILLBOARDS.length];
        props.push({ sprite: bb, offset: i % 84 < 42 ? -1.6 : 1.6, scale: 1.15 });
      }
    }
    // Zone 2: Neon Overpass (outside tunnel)
    else if (zBand === 2) {
      if (i % 9 === 0) {
        props.push({ sprite: 'lamp_left', offset: -1.16, scale: 1.05 });
        props.push({ sprite: 'lamp_right', offset: 1.16, scale: 1.05 });
      }
      if (i % 22 === 4) {
        props.push({ sprite: 'city_pillar', offset: -1.52, scale: 1.25 });
        props.push({ sprite: 'city_pillar', offset: 1.52, scale: 1.25 });
      }
      if (i % 34 === 10) {
        const bb = BILLBOARDS[(i + 1) % BILLBOARDS.length];
        props.push({ sprite: bb, offset: i % 68 < 34 ? -1.62 : 1.62, scale: 1.18 });
      }
    }
    // Zone 3: Midnight Metropolis
    else {
      if (i % 8 === 0) {
        props.push({ sprite: 'lamp_left', offset: -1.16, scale: 1.05 });
        props.push({ sprite: 'lamp_right', offset: 1.16, scale: 1.05 });
      }
      if (i % 16 === 4) {
        props.push({ sprite: 'city_pillar', offset: -1.48, scale: 1.3 });
        props.push({ sprite: 'city_pillar', offset: 1.48, scale: 1.3 });
      }
      if (i % 28 === 8) {
        const bb = BILLBOARDS[(i >> 1) % BILLBOARDS.length];
        props.push({ sprite: bb, offset: i % 56 < 28 ? -1.65 : 1.65, scale: 1.2 });
      }
    }
  }
}

function computeMapBounds(segments: RoadSegment[]) {
  let minX = Infinity;
  let maxX = -Infinity;
  let minY = Infinity;
  let maxY = -Infinity;
  for (const s of segments) {
    if (s.mapX < minX) minX = s.mapX;
    if (s.mapX > maxX) maxX = s.mapX;
    if (s.mapY < minY) minY = s.mapY;
    if (s.mapY > maxY) maxY = s.mapY;
  }
  return { minX, maxX, minY, maxY };
}

export function buildRaceTrack(): TrackData {
  const state: BuilderState = {
    segments: [],
    lastY: 0,
    heading: 0,
    mapX: 0,
    mapY: 0,
    checkpointSegments: [],
    rngSeed: 19860812,
  };

  // --- ZONE 0: SUNSET PALM COAST (0..~335) ---
  // Launch straightaway
  addRoadSection(state, 10, 38, 10, 0, 0, 0.0, 0.15);
  // Sweeping coastal right + gentle rise
  addRoadSection(state, 18, 42, 18, 2.2, 22, 0.15, 0.38);
  // Ocean crest dip & left bend
  addRoadSection(state, 16, 36, 16, -2.8, -18, 0.38, 0.62);
  // Chicane S-curve along the palms
  addRoadSection(state, 14, 24, 14, 3.2, 12, 0.62, 0.80);
  addRoadSection(state, 14, 28, 14, -2.4, -10, 0.80, 0.96);
  // Straight into Checkpoint 1
  addRoadSection(state, 8, 20, 8, 0, 6, 0.96, 1.05);

  const cp1 = state.segments.length - 12;
  state.segments[cp1].checkpointIndex = 0;
  state.checkpointSegments.push(cp1);

  // --- ZONE 1: TWILIGHT BAY BRIDGE (~335..~665) ---
  // Ascend bridge approach ramp
  addRoadSection(state, 16, 36, 16, 1.6, 36, 1.05, 1.28, 0, 0.75);
  // High-speed sweeping bridge deck right
  addRoadSection(state, 20, 50, 20, 2.5, 10, 1.28, 1.56, 0, 1.0);
  // Bridge apex & sweeping left
  addRoadSection(state, 18, 46, 18, -3.1, -24, 1.56, 1.82, 0, 1.0);
  // Bridge descent toward Checkpoint 2
  addRoadSection(state, 16, 40, 16, 1.8, -22, 1.82, 2.02, 0, 0.85);

  const cp2 = state.segments.length - 14;
  state.segments[cp2].checkpointIndex = 1;
  state.checkpointSegments.push(cp2);

  // --- ZONE 2: NEON TUNNEL & OVERPASS (~665..~980) ---
  // Tunnel entry straight & dip
  addRoadSection(state, 14, 28, 14, 0.8, -14, 2.02, 2.22, 0.9, 0);
  // Deep Neon Tunnel sweeping left
  addRoadSection(state, 18, 46, 18, -3.3, 6, 2.22, 2.50, 1.0, 0);
  // Deep Neon Tunnel sweeping right & climb out
  addRoadSection(state, 18, 44, 18, 3.4, 20, 2.50, 2.78, 1.0, 0);
  // Burst out onto elevated neon overpass toward Checkpoint 3
  addRoadSection(state, 16, 36, 16, -2.2, -12, 2.78, 3.02, 0, 0);

  const cp3 = state.segments.length - 14;
  state.segments[cp3].checkpointIndex = 2;
  state.checkpointSegments.push(cp3);

  // --- ZONE 3: MIDNIGHT METROPOLIS (~980..~1310) ---
  // Fast downtown entry
  addRoadSection(state, 14, 34, 14, 2.9, 14, 3.02, 3.24);
  // Technical neon S-bends with hills
  addRoadSection(state, 16, 34, 16, -3.6, -20, 3.24, 3.48);
  addRoadSection(state, 16, 36, 16, 3.5, 18, 3.48, 3.72);
  addRoadSection(state, 14, 30, 14, -2.8, -14, 3.72, 3.92);
  // Final blazing midnight straight to the Finish Line!
  addRoadSection(state, 12, 52, 12, 0.4, 0, 3.92, 3.98);

  const finishIdx = state.segments.length - 36;
  state.segments[finishIdx].isFinish = true;

  // Extra runoff segments past finish so road renders smoothly as you cross
  addRoadSection(state, 10, 60, 10, 0, 0, 3.98, 3.99);

  decorateRange(state, 0, state.segments.length);
  const bounds = computeMapBounds(state.segments);

  return {
    mode: 'race',
    segments: state.segments,
    totalLength: state.segments.length * SEGMENT_LENGTH,
    finishSegment: finishIdx,
    checkpointSegments: state.checkpointSegments,
    mapMinX: bounds.minX,
    mapMaxX: bounds.maxX,
    mapMinY: bounds.minY,
    mapMaxY: bounds.maxY,
    endlessCursorHeading: state.heading,
    endlessCursorX: state.mapX,
    endlessCursorY: state.mapY,
    endlessChunkCount: 0,
    endlessNextCheckpoint: 0,
  };
}

export function buildEndlessTrack(): TrackData {
  const track: TrackData = {
    mode: 'endless',
    segments: [],
    totalLength: 0,
    finishSegment: -1,
    checkpointSegments: [],
    mapMinX: 0,
    mapMaxX: 1,
    mapMinY: 0,
    mapMaxY: 1,
    endlessCursorHeading: 0,
    endlessCursorX: 0,
    endlessCursorY: 0,
    endlessChunkCount: 0,
    endlessNextCheckpoint: 230,
  };

  // Start with initial launch straight + 3 chunks ahead
  const state: BuilderState = {
    segments: track.segments,
    lastY: 0,
    heading: 0,
    mapX: 0,
    mapY: 0,
    checkpointSegments: track.checkpointSegments,
    rngSeed: 8675309,
  };
  addRoadSection(state, 8, 36, 8, 0, 0, 0, 0.12);
  decorateRange(state, 0, state.segments.length);

  track.endlessCursorHeading = state.heading;
  track.endlessCursorX = state.mapX;
  track.endlessCursorY = state.mapY;
  track.totalLength = track.segments.length * SEGMENT_LENGTH;

  appendEndlessChunk(track);
  appendEndlessChunk(track);
  appendEndlessChunk(track);

  return track;
}

export function appendEndlessChunk(track: TrackData) {
  const startIdx = track.segments.length;
  const lastSeg = track.segments[startIdx - 1];
  const state: BuilderState = {
    segments: track.segments,
    lastY: lastSeg ? lastSeg.p2.world.y : 0,
    heading: track.endlessCursorHeading,
    mapX: track.endlessCursorX,
    mapY: track.endlessCursorY,
    checkpointSegments: track.checkpointSegments,
    rngSeed: 1337 + track.endlessChunkCount * 7919,
  };

  const chunkIdx = track.endlessChunkCount;
  // Smoothly cycle zones every ~2 chunks: Sunset -> Bay Bridge -> Neon Tunnel -> Midnight City -> repeat!
  const zoneStart = (chunkIdx * 0.52) % 4;
  const zoneEnd = zoneStart + 0.52;
  const zBand = Math.floor(zoneStart) % 4;
  const isBridge = zBand === 1 && chunkIdx % 2 === 1 ? 1.0 : 0;
  const isTunnel = zBand === 2 && chunkIdx % 2 === 1 ? 1.0 : 0;

  // 3 varied bends/hills per chunk (~180-210 segments per chunk)
  const intensity = Math.min(4.0, 2.2 + chunkIdx * 0.14);
  for (let p = 0; p < 3; p++) {
    const zA = zoneStart + (zoneEnd - zoneStart) * (p / 3);
    const zB = zoneStart + (zoneEnd - zoneStart) * ((p + 1) / 3);
    const dir = (chunkIdx + p) % 2 === 0 ? 1 : -1;
    const curve = dir * (0.9 + nextRand(state) * intensity);
    const hill = Math.round((nextRand(state) - 0.48) * 34);
    const hold = 24 + Math.floor(nextRand(state) * 24);
    addRoadSection(state, 14, hold, 14, curve, hill, zA, zB, isTunnel, isBridge);
  }

  // Place checkpoint markers every ~235 segments
  while (track.endlessNextCheckpoint < track.segments.length) {
    const cpIdx = track.endlessNextCheckpoint;
    track.segments[cpIdx].checkpointIndex = track.checkpointSegments.length;
    track.checkpointSegments.push(cpIdx);
    track.endlessNextCheckpoint += 235;
  }

  decorateRange(state, startIdx, track.segments.length);

  track.endlessCursorHeading = state.heading;
  track.endlessCursorX = state.mapX;
  track.endlessCursorY = state.mapY;
  track.endlessChunkCount += 1;
  track.totalLength = track.segments.length * SEGMENT_LENGTH;
}
