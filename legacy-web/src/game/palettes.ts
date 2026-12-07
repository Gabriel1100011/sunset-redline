export interface RGB {
  r: number;
  g: number;
  b: number;
}

export interface ZonePalette {
  name: string;
  skyTop: RGB;
  skyMid: RGB;
  skyHorizon: RGB;
  sunTop: RGB;
  sunBottom: RGB;
  sunAlpha: number;
  starsAlpha: number;
  mountainFar: RGB;
  mountainNear: RGB;
  cityGlow: RGB;
  citySilhouette: RGB;
  roadLight: RGB;
  roadDark: RGB;
  rumbleLight: RGB;
  rumbleDark: RGB;
  laneMarker: RGB;
  terrainLight: RGB;
  terrainDark: RGB;
  fog: RGB;
  ambientDarkness: number; // 0 = bright sunset, 0.45 = midnight neon
  headlightStrength: number; // 0..1
}

function rgb(r: number, g: number, b: number): RGB {
  return { r, g, b };
}

export function lerpNum(a: number, b: number, t: number): number {
  return a + (b - a) * t;
}

export function lerpRgb(a: RGB, b: RGB, t: number): RGB {
  return {
    r: Math.round(a.r + (b.r - a.r) * t),
    g: Math.round(a.g + (b.g - a.g) * t),
    b: Math.round(a.b + (b.b - a.b) * t),
  };
}

export function toCss(c: RGB, alpha = 1): string {
  if (alpha >= 0.999) {
    return `rgb(${c.r},${c.g},${c.b})`;
  }
  return `rgba(${c.r},${c.g},${c.b},${alpha.toFixed(3)})`;
}

// 4 cohesive dusk-to-midnight coastal neon zones
export const ZONE_PALETTES: ZonePalette[] = [
  // Zone 0: SUNSET PALM COAST (OutRun magenta-gold coast)
  {
    name: 'SUNSET COAST',
    skyTop: rgb(28, 16, 62),
    skyMid: rgb(146, 42, 108),
    skyHorizon: rgb(255, 134, 68),
    sunTop: rgb(255, 232, 104),
    sunBottom: rgb(255, 58, 118),
    sunAlpha: 1,
    starsAlpha: 0.18,
    mountainFar: rgb(72, 26, 78),
    mountainNear: rgb(42, 18, 56),
    cityGlow: rgb(255, 128, 92),
    citySilhouette: rgb(32, 14, 46),
    roadLight: rgb(62, 54, 72),
    roadDark: rgb(52, 44, 62),
    rumbleLight: rgb(255, 92, 106),
    rumbleDark: rgb(246, 232, 214),
    laneMarker: rgb(255, 206, 124),
    terrainLight: rgb(78, 38, 72),
    terrainDark: rgb(62, 28, 58),
    fog: rgb(198, 78, 104),
    ambientDarkness: 0.08,
    headlightStrength: 0.28,
  },
  // Zone 1: TWILIGHT BAY BRIDGE (Deep violet twilight + sodium lamps over ocean)
  {
    name: 'TWILIGHT BAY',
    skyTop: rgb(14, 14, 42),
    skyMid: rgb(58, 28, 86),
    skyHorizon: rgb(208, 76, 124),
    sunTop: rgb(255, 152, 92),
    sunBottom: rgb(192, 34, 112),
    sunAlpha: 0.52,
    starsAlpha: 0.55,
    mountainFar: rgb(34, 20, 62),
    mountainNear: rgb(18, 24, 52),
    cityGlow: rgb(255, 84, 154),
    citySilhouette: rgb(18, 16, 40),
    roadLight: rgb(46, 44, 62),
    roadDark: rgb(38, 36, 52),
    rumbleLight: rgb(255, 166, 52),
    rumbleDark: rgb(42, 54, 74),
    laneMarker: rgb(232, 240, 255),
    terrainLight: rgb(22, 34, 64),
    terrainDark: rgb(16, 26, 52),
    fog: rgb(92, 36, 92),
    ambientDarkness: 0.22,
    headlightStrength: 0.58,
  },
  // Zone 2: NEON TUNNEL & OVERPASS (Wangan midnight expressway + cyan/amber ceiling lights)
  {
    name: 'NEON TUNNEL',
    skyTop: rgb(8, 10, 24),
    skyMid: rgb(16, 22, 46),
    skyHorizon: rgb(44, 92, 138),
    sunTop: rgb(64, 210, 255),
    sunBottom: rgb(36, 98, 198),
    sunAlpha: 0.0,
    starsAlpha: 0.72,
    mountainFar: rgb(14, 18, 36),
    mountainNear: rgb(10, 14, 28),
    cityGlow: rgb(56, 222, 255),
    citySilhouette: rgb(12, 16, 30),
    roadLight: rgb(38, 42, 56),
    roadDark: rgb(30, 34, 46),
    rumbleLight: rgb(44, 232, 255),
    rumbleDark: rgb(28, 36, 52),
    laneMarker: rgb(255, 194, 68),
    terrainLight: rgb(18, 22, 34),
    terrainDark: rgb(14, 18, 28),
    fog: rgb(18, 32, 58),
    ambientDarkness: 0.34,
    headlightStrength: 0.88,
  },
  // Zone 3: MIDNIGHT METROPOLIS (Pitch starry sky + neon skyline + glossy expressway)
  {
    name: 'MIDNIGHT CITY',
    skyTop: rgb(6, 8, 20),
    skyMid: rgb(18, 16, 44),
    skyHorizon: rgb(84, 34, 102),
    sunTop: rgb(220, 238, 255),
    sunBottom: rgb(124, 186, 255),
    sunAlpha: 0.0,
    starsAlpha: 1.0,
    mountainFar: rgb(16, 14, 38),
    mountainNear: rgb(12, 12, 28),
    cityGlow: rgb(255, 68, 164),
    citySilhouette: rgb(10, 10, 24),
    roadLight: rgb(36, 38, 52),
    roadDark: rgb(28, 30, 42),
    rumbleLight: rgb(255, 62, 148),
    rumbleDark: rgb(66, 234, 255),
    laneMarker: rgb(242, 248, 255),
    terrainLight: rgb(16, 18, 34),
    terrainDark: rgb(12, 14, 26),
    fog: rgb(36, 20, 56),
    ambientDarkness: 0.4,
    headlightStrength: 1.0,
  },
];

export function samplePalette(zoneValue: number): ZonePalette {
  const count = ZONE_PALETTES.length;
  const wrapped = ((zoneValue % count) + count) % count;
  const idxA = Math.floor(wrapped);
  const idxB = (idxA + 1) % count;
  const frac = wrapped - idxA;
  // Keep each zone crisp for 70% of its span, then blend smoothly over final 30%
  const t = frac <= 0.7 ? 0 : (frac - 0.7) / 0.3;
  const a = ZONE_PALETTES[idxA];
  if (t <= 0.001) return a;
  const b = ZONE_PALETTES[idxB];

  return {
    name: t < 0.5 ? a.name : b.name,
    skyTop: lerpRgb(a.skyTop, b.skyTop, t),
    skyMid: lerpRgb(a.skyMid, b.skyMid, t),
    skyHorizon: lerpRgb(a.skyHorizon, b.skyHorizon, t),
    sunTop: lerpRgb(a.sunTop, b.sunTop, t),
    sunBottom: lerpRgb(a.sunBottom, b.sunBottom, t),
    sunAlpha: lerpNum(a.sunAlpha, b.sunAlpha, t),
    starsAlpha: lerpNum(a.starsAlpha, b.starsAlpha, t),
    mountainFar: lerpRgb(a.mountainFar, b.mountainFar, t),
    mountainNear: lerpRgb(a.mountainNear, b.mountainNear, t),
    cityGlow: lerpRgb(a.cityGlow, b.cityGlow, t),
    citySilhouette: lerpRgb(a.citySilhouette, b.citySilhouette, t),
    roadLight: lerpRgb(a.roadLight, b.roadLight, t),
    roadDark: lerpRgb(a.roadDark, b.roadDark, t),
    rumbleLight: lerpRgb(a.rumbleLight, b.rumbleLight, t),
    rumbleDark: lerpRgb(a.rumbleDark, b.rumbleDark, t),
    laneMarker: lerpRgb(a.laneMarker, b.laneMarker, t),
    terrainLight: lerpRgb(a.terrainLight, b.terrainLight, t),
    terrainDark: lerpRgb(a.terrainDark, b.terrainDark, t),
    fog: lerpRgb(a.fog, b.fog, t),
    ambientDarkness: lerpNum(a.ambientDarkness, b.ambientDarkness, t),
    headlightStrength: lerpNum(a.headlightStrength, b.headlightStrength, t),
  };
}
