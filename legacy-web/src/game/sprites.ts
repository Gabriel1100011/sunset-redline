import type { SpriteId } from './types';

export interface SpriteAsset {
  canvas: HTMLCanvasElement;
  w: number;
  h: number;
}

function makeCanvas(w: number, h: number): [HTMLCanvasElement, CanvasRenderingContext2D] {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  const ctx = c.getContext('2d')!;
  ctx.imageSmoothingEnabled = false;
  return [c, ctx];
}

function px(ctx: CanvasRenderingContext2D, x: number, y: number, w: number, h: number, color: string) {
  ctx.fillStyle = color;
  ctx.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h));
}

/**
 * Draw the player's iconic 80s widebody wedge supercar (54x32 pixel art)
 * steer: -2 (hard left), -1 (left), 0 (straight), 1 (right), 2 (hard right)
 */
function buildPlayerCar(steer: -2 | -1 | 0 | 1 | 2): SpriteAsset {
  const w = 54;
  const h = 32;
  const [c, ctx] = makeCanvas(w, h);
  const shift = steer * 1.5;
  const roofShift = steer * 2.2;

  // Ground shadow
  px(ctx, 4, 27, 46, 4, 'rgba(6,4,16,0.68)');
  px(ctx, 2, 28, 50, 2, 'rgba(6,4,16,0.45)');

  // Rear tires (chunky wide slicks)
  const leftTireX = 5 + (steer < 0 ? 1 : 0);
  const rightTireX = 40 + (steer > 0 ? -1 : 0);
  px(ctx, leftTireX, 20, 9, 9, '#12131c');
  px(ctx, leftTireX + 1, 21, 7, 7, '#1d2030');
  px(ctx, leftTireX + 2, 23, 3, 2, '#343952');

  px(ctx, rightTireX, 20, 9, 9, '#12131c');
  px(ctx, rightTireX + 1, 21, 7, 7, '#1d2030');
  px(ctx, rightTireX + 4, 23, 3, 2, '#343952');

  // Front tire peek on hard turn
  if (steer <= -1) {
    px(ctx, 3, 18, 4, 6, '#141520');
  } else if (steer >= 1) {
    px(ctx, 47, 18, 4, 6, '#141520');
  }

  // Lower diffuser & quad exhaust
  px(ctx, 12, 23, 30, 5, '#191a26');
  px(ctx, 14, 24, 26, 3, '#25283a');
  // Exhaust tips
  px(ctx, 15, 25, 3, 2, '#9ba6c8');
  px(ctx, 19, 25, 3, 2, '#9ba6c8');
  px(ctx, 32, 25, 3, 2, '#9ba6c8');
  px(ctx, 36, 25, 3, 2, '#9ba6c8');
  px(ctx, 16, 25, 1, 1, '#31374d');
  px(ctx, 37, 25, 1, 1, '#31374d');

  // Main widebody lower fenders (sunset crimson-red)
  px(ctx, 5 + shift * 0.4, 15, 44, 9, '#a81434');
  px(ctx, 6 + shift * 0.4, 14, 42, 9, '#dc1f43');
  px(ctx, 8 + shift * 0.4, 13, 38, 4, '#ff3b5c'); // upper fender highlight
  // Side intake vent hints
  px(ctx, 6 + shift * 0.5, 17, 4, 4, '#4e0a1d');
  px(ctx, 44 + shift * 0.5, 17, 4, 4, '#4e0a1d');

  // Upper cabin & sloped fastback roof
  const cabX = 12 + roofShift * 0.7;
  px(ctx, cabX - 2, 10, 34, 5, '#c8193b');
  px(ctx, cabX, 6, 30, 5, '#ef2d50');
  px(ctx, cabX + 2, 5, 26, 2, '#ff6e82'); // roof specular line

  // Side mirrors
  px(ctx, cabX - 4, 10, 3, 2, '#dc1f43');
  px(ctx, cabX + 31, 10, 3, 2, '#dc1f43');

  // Rear louvered glass window (classic 80s Testarossa / Countach vibe)
  const winX = 14 + roofShift * 0.85;
  px(ctx, winX, 7, 26, 6, '#14172b');
  px(ctx, winX + 2, 8, 22, 1, '#36447a'); // louver 1
  px(ctx, winX + 1, 10, 24, 1, '#2b3663'); // louver 2
  px(ctx, winX + 1, 12, 24, 1, '#222b50'); // louver 3
  // Sunset reflection streak on glass
  px(ctx, winX + 4, 7, 6, 2, '#ff9878');
  px(ctx, winX + 16, 8, 4, 1, '#68d8ff');

  // Iconic full-width rear taillight grille
  px(ctx, 8 + shift * 0.4, 17, 38, 5, '#260814');
  // Glowing red tail bars
  px(ctx, 9 + shift * 0.4, 18, 12, 3, '#ff2644');
  px(ctx, 10 + shift * 0.4, 19, 10, 1, '#ff9e9e');
  px(ctx, 33 + shift * 0.4, 18, 12, 3, '#ff2644');
  px(ctx, 34 + shift * 0.4, 19, 10, 1, '#ff9e9e');
  // Amber outer turn lamp accents
  px(ctx, 9 + shift * 0.4, 18, 3, 2, '#ffaa28');
  px(ctx, 42 + shift * 0.4, 18, 3, 2, '#ffaa28');
  // Center license plate ("86")
  px(ctx, 23 + shift * 0.4, 18, 8, 4, '#e8eef8');
  px(ctx, 24 + shift * 0.4, 19, 6, 2, '#243058');

  // Wide rear GT wing spoiler
  const wingX = 6 + roofShift * 0.5;
  px(ctx, wingX + 4, 12, 3, 3, '#700c24'); // left strut
  px(ctx, wingX + 35, 12, 3, 3, '#700c24'); // right strut
  px(ctx, wingX, 11, 42, 2, '#9c102e');
  px(ctx, wingX + 1, 10, 40, 2, '#ff4d6d'); // bright wing top edge
  // Wing endplates
  px(ctx, wingX, 10, 2, 4, '#5a091c');
  px(ctx, wingX + 40, 10, 2, 4, '#5a091c');

  return { canvas: c, w, h };
}

/**
 * Sleek Rival Street Racer sprite (46x28)
 */
function buildRivalCar(bodyMain: string, bodyDark: string, bodyLight: string, accent: string): SpriteAsset {
  const w = 46;
  const h = 28;
  const [c, ctx] = makeCanvas(w, h);

  // Shadow
  px(ctx, 4, 24, 38, 3, 'rgba(6,4,16,0.65)');
  // Tires
  px(ctx, 5, 18, 7, 8, '#12131c');
  px(ctx, 34, 18, 7, 8, '#12131c');
  // Diffuser
  px(ctx, 11, 21, 24, 4, '#1b1d2b');
  px(ctx, 14, 22, 3, 2, '#9ba6c8');
  px(ctx, 29, 22, 3, 2, '#9ba6c8');

  // Lower body
  px(ctx, 4, 13, 38, 9, bodyDark);
  px(ctx, 5, 12, 36, 8, bodyMain);
  px(ctx, 7, 11, 32, 3, bodyLight);

  // Cabin
  px(ctx, 10, 5, 26, 7, bodyMain);
  px(ctx, 12, 4, 22, 2, bodyLight);
  // Racing stripe
  px(ctx, 21, 4, 4, 18, accent);

  // Rear window
  px(ctx, 12, 6, 22, 5, '#151c36');
  px(ctx, 14, 7, 8, 2, '#4f6ea8');

  // Tail light bar
  px(ctx, 6, 15, 34, 4, '#1e0a18');
  px(ctx, 7, 16, 10, 2, '#ff2c4e');
  px(ctx, 29, 16, 10, 2, '#ff2c4e');
  px(ctx, 8, 16, 6, 1, '#ffa8b4');
  px(ctx, 32, 16, 6, 1, '#ffa8b4');

  // Rear wing
  px(ctx, 5, 10, 36, 2, bodyDark);
  px(ctx, 6, 9, 34, 1, bodyLight);

  return { canvas: c, w, h };
}

/**
 * Civilian 80s Sedan (42x26)
 */
function buildSedan(main: string, dark: string, light: string): SpriteAsset {
  const w = 42;
  const h = 26;
  const [c, ctx] = makeCanvas(w, h);

  px(ctx, 4, 22, 34, 3, 'rgba(6,4,16,0.58)');
  px(ctx, 6, 17, 6, 7, '#12131c');
  px(ctx, 30, 17, 6, 7, '#12131c');

  // Bumper
  px(ctx, 4, 18, 34, 3, '#252838');
  px(ctx, 5, 19, 32, 1, '#3d435c');

  // Trunk & fenders
  px(ctx, 4, 12, 34, 7, dark);
  px(ctx, 5, 11, 32, 6, main);
  px(ctx, 6, 11, 30, 2, light);

  // Cabin
  px(ctx, 9, 4, 24, 7, main);
  px(ctx, 11, 3, 20, 2, light);
  // Rear window
  px(ctx, 11, 5, 20, 5, '#19223c');
  px(ctx, 13, 6, 7, 2, '#4a6094');

  // Rectangular taillights
  px(ctx, 6, 13, 8, 3, '#ff243c');
  px(ctx, 7, 14, 5, 1, '#ff988c');
  px(ctx, 28, 13, 8, 3, '#ff243c');
  px(ctx, 30, 14, 5, 1, '#ff988c');
  // License plate
  px(ctx, 18, 14, 6, 3, '#dce4f2');

  return { canvas: c, w, h };
}

/**
 * Compact Hatchback (38x25)
 */
function buildHatch(main: string, dark: string, light: string): SpriteAsset {
  const w = 38;
  const h = 25;
  const [c, ctx] = makeCanvas(w, h);

  px(ctx, 4, 21, 30, 3, 'rgba(6,4,16,0.58)');
  px(ctx, 5, 16, 6, 7, '#12131c');
  px(ctx, 27, 16, 6, 7, '#12131c');

  px(ctx, 4, 17, 30, 3, '#262a3b');
  px(ctx, 4, 10, 30, 8, dark);
  px(ctx, 5, 9, 28, 7, main);
  px(ctx, 7, 3, 24, 7, main);
  px(ctx, 9, 2, 20, 2, light);
  // Tall rear hatch window
  px(ctx, 9, 4, 20, 6, '#172038');
  px(ctx, 11, 5, 6, 2, '#4f6aa4');
  // Taillights
  px(ctx, 5, 12, 7, 3, '#ff2640');
  px(ctx, 26, 12, 7, 3, '#ff2640');
  px(ctx, 16, 13, 6, 3, '#dce4f2');

  return { canvas: c, w, h };
}

/**
 * Retro Delivery Van / Minivan (42x34)
 */
function buildVan(main: string, dark: string, light: string, stripe: string): SpriteAsset {
  const w = 42;
  const h = 34;
  const [c, ctx] = makeCanvas(w, h);

  px(ctx, 4, 30, 34, 3, 'rgba(6,4,16,0.62)');
  px(ctx, 5, 24, 7, 8, '#12131c');
  px(ctx, 30, 24, 7, 8, '#12131c');

  // Bumper
  px(ctx, 4, 25, 34, 3, '#2a2e40');
  // Tall van body
  px(ctx, 4, 5, 34, 21, dark);
  px(ctx, 5, 4, 32, 20, main);
  px(ctx, 7, 3, 28, 2, light);
  // Side stripe
  px(ctx, 5, 17, 32, 2, stripe);
  // Twin rear windows
  px(ctx, 8, 7, 11, 7, '#18213a');
  px(ctx, 23, 7, 11, 7, '#18213a');
  px(ctx, 9, 8, 4, 2, '#4e6aa0');
  px(ctx, 24, 8, 4, 2, '#4e6aa0');
  // Center door seam
  px(ctx, 20, 5, 2, 20, dark);
  // Vertical taillights
  px(ctx, 5, 18, 4, 6, '#ff2a40');
  px(ctx, 33, 18, 4, 6, '#ff2a40');
  px(ctx, 6, 19, 2, 2, '#ffae42');
  px(ctx, 34, 19, 2, 2, '#ffae42');

  return { canvas: c, w, h };
}

/**
 * Heavy Cargo Box Truck (52x48)
 */
function buildTruck(boxMain: string, boxShade: string, stripe: string): SpriteAsset {
  const w = 52;
  const h = 48;
  const [c, ctx] = makeCanvas(w, h);

  // Shadow
  px(ctx, 3, 44, 46, 4, 'rgba(6,4,16,0.72)');
  // Dual rear truck tires
  px(ctx, 5, 35, 10, 11, '#11121a');
  px(ctx, 37, 35, 10, 11, '#11121a');
  px(ctx, 10, 37, 2, 7, '#222638');
  px(ctx, 40, 37, 2, 7, '#222638');

  // Undercarriage & DOT red/white guard bar
  px(ctx, 8, 35, 36, 6, '#1a1d2a');
  for (let x = 10; x < 42; x += 6) {
    px(ctx, x, 39, 3, 2, '#ff3048');
    px(ctx, x + 3, 39, 3, 2, '#f0f4ff');
  }

  // Tall cargo container
  px(ctx, 4, 4, 44, 32, boxShade);
  px(ctx, 6, 5, 40, 29, boxMain);
  // Roof highlight & 3 amber clearance lights
  px(ctx, 5, 3, 42, 2, '#eef2ff');
  px(ctx, 20, 4, 2, 2, '#ffaa22');
  px(ctx, 25, 4, 2, 2, '#ffaa22');
  px(ctx, 30, 4, 2, 2, '#ffaa22');

  // Roll-up rear door slats
  px(ctx, 10, 9, 32, 23, boxShade);
  for (let y = 10; y < 31; y += 3) {
    px(ctx, 11, y, 30, 2, boxMain);
  }
  // Color stripe across door
  px(ctx, 6, 22, 40, 4, stripe);

  // Tail lamps
  px(ctx, 6, 33, 6, 3, '#ff263c');
  px(ctx, 40, 33, 6, 3, '#ff263c');
  px(ctx, 7, 34, 4, 1, '#ff9988');
  px(ctx, 41, 34, 4, 1, '#ff9988');

  return { canvas: c, w, h };
}

/**
 * Oncoming Fast-Lane Car (front-facing with blazing headlights!) (42x26)
 */
function buildOncomingCar(main: string, dark: string, light: string): SpriteAsset {
  const w = 42;
  const h = 26;
  const [c, ctx] = makeCanvas(w, h);

  px(ctx, 4, 22, 34, 3, 'rgba(6,4,16,0.62)');
  px(ctx, 6, 17, 6, 7, '#12131c');
  px(ctx, 30, 17, 6, 7, '#12131c');

  // Front bumper & grille
  px(ctx, 4, 17, 34, 4, '#202434');
  px(ctx, 13, 14, 16, 4, '#10131e');
  px(ctx, 14, 15, 14, 1, '#4c5878');

  // Hood
  px(ctx, 4, 11, 34, 7, dark);
  px(ctx, 5, 10, 32, 6, main);
  px(ctx, 7, 10, 28, 2, light);

  // Cabin & windshield
  px(ctx, 9, 3, 24, 8, main);
  px(ctx, 11, 4, 20, 6, '#14203c');
  px(ctx, 13, 5, 8, 2, '#6ed8ff');

  // Blazing bright headlights!
  px(ctx, 5, 12, 8, 4, '#fff8c4');
  px(ctx, 6, 13, 6, 2, '#ffffff');
  px(ctx, 29, 12, 8, 4, '#fff8c4');
  px(ctx, 30, 13, 6, 2, '#ffffff');
  // Headlight glow halo
  px(ctx, 3, 11, 12, 6, 'rgba(255,248,180,0.28)');
  px(ctx, 27, 11, 12, 6, 'rgba(255,248,180,0.28)');

  return { canvas: c, w, h };
}

/**
 * Silhouetted Sunset Palm Tree (40x68)
 */
function buildPalm(flip: boolean): SpriteAsset {
  const w = 40;
  const h = 68;
  const [c, ctx] = makeCanvas(w, h);

  if (flip) {
    ctx.translate(w, 0);
    ctx.scale(-1, 1);
  }

  // Curved trunk
  for (let i = 0; i < 44; i++) {
    const t = i / 44;
    const x = 18 - Math.sin(t * 1.45) * 6;
    const y = 66 - i;
    const thickness = Math.max(3, Math.round(6 - t * 2.6));
    px(ctx, x, y, thickness, 2, i % 4 < 2 ? '#20102d' : '#351844');
    // Sunset rim highlight on trunk edge
    px(ctx, x + thickness - 1, y, 1, 2, '#7d2e68');
  }

  // Crown & sweeping palm fronds (dark silhouette with coral/magenta rim)
  const cx = 13;
  const cy = 22;
  const fronds: Array<[number, number, number]> = [
    [-12, -2, -10],
    [-11, -9, -4],
    [-4, -15, 2],
    [6, -15, 6],
    [16, -9, 10],
    [20, -1, 12],
    [14, 7, 11],
    [-8, 6, -6],
  ];
  for (const [dx, dy, droop] of fronds) {
    const steps = 10;
    for (let s = 0; s <= steps; s++) {
      const f = s / steps;
      const fx = cx + dx * f;
      const fy = cy + dy * f + droop * f * f * 0.45;
      const fw = Math.max(2, Math.round(5 - f * 3));
      px(ctx, fx, fy, fw, 3, '#170b26');
      if (s > 2 && s < 8) {
        px(ctx, fx, fy, fw, 1, '#582058'); // rim light
      }
    }
  }
  px(ctx, cx - 2, cy - 2, 6, 5, '#120820');

  return { canvas: c, w, h };
}

/**
 * Glowing Highway Streetlamp (22x64)
 */
function buildLamp(side: 'left' | 'right'): SpriteAsset {
  const w = 22;
  const h = 64;
  const [c, ctx] = makeCanvas(w, h);

  if (side === 'right') {
    ctx.translate(w, 0);
    ctx.scale(-1, 1);
  }

  // Pole (on left edge, arm extends right toward road)
  px(ctx, 2, 6, 3, 58, '#262b42');
  px(ctx, 4, 6, 1, 58, '#4a547a');
  // Base pedestal
  px(ctx, 1, 58, 5, 6, '#1a1e30');
  // Cantilever arm
  px(ctx, 3, 5, 16, 2, '#353c5c');
  px(ctx, 3, 7, 4, 3, '#262b42');
  // Glowing lamp housing & halo
  px(ctx, 12, 6, 8, 3, '#ffe29a');
  px(ctx, 14, 8, 5, 2, '#ffffff');
  px(ctx, 9, 4, 13, 10, 'rgba(255,196,92,0.22)');

  return { canvas: c, w, h };
}

/**
 * Retro Neon Roadside Billboard (52x56)
 */
function buildBillboard(label: string, borderColor: string, fillBg: string, accent: string): SpriteAsset {
  const w = 52;
  const h = 56;
  const [c, ctx] = makeCanvas(w, h);

  // Twin steel legs
  px(ctx, 10, 28, 4, 28, '#202438');
  px(ctx, 38, 28, 4, 28, '#202438');
  px(ctx, 12, 28, 1, 28, '#424b70');
  px(ctx, 40, 28, 1, 28, '#424b70');

  // Outer glow
  px(ctx, 1, 3, 50, 27, 'rgba(0,0,0,0.45)');
  // Neon frame
  px(ctx, 2, 4, 48, 25, borderColor);
  px(ctx, 4, 6, 44, 21, fillBg);
  // Diagonal retro accent stripe
  px(ctx, 4, 22, 44, 3, accent);
  px(ctx, 4, 8, 44, 1, 'rgba(255,255,255,0.22)');

  // Crisp pixel text
  ctx.fillStyle = '#ffffff';
  ctx.font = 'bold 9px monospace';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(label, 26, 15);

  return { canvas: c, w, h };
}

/**
 * Suspension Bridge Steel Tower (36x76)
 */
function buildBridgeTower(): SpriteAsset {
  const w = 36;
  const h = 76;
  const [c, ctx] = makeCanvas(w, h);

  // Twin vertical steel columns
  px(ctx, 5, 6, 6, 70, '#2a324d');
  px(ctx, 25, 6, 6, 70, '#2a324d');
  px(ctx, 9, 6, 2, 70, '#505e8a');
  px(ctx, 29, 6, 2, 70, '#505e8a');

  // Cross braces
  for (const y of [12, 28, 46, 62]) {
    px(ctx, 8, y, 20, 4, '#364062');
    px(ctx, 8, y, 20, 1, '#687ab0');
  }
  // Red aircraft warning beacon lights on top
  px(ctx, 6, 2, 4, 4, '#ff2442');
  px(ctx, 26, 2, 4, 4, '#ff2442');
  px(ctx, 4, 0, 8, 8, 'rgba(255,36,66,0.32)');
  px(ctx, 24, 0, 8, 8, 'rgba(255,36,66,0.32)');

  return { canvas: c, w, h };
}

/**
 * Coastal Rock (36x22)
 */
function buildRock(): SpriteAsset {
  const w = 36;
  const h = 22;
  const [c, ctx] = makeCanvas(w, h);
  px(ctx, 4, 12, 28, 10, '#281636');
  px(ctx, 8, 6, 20, 10, '#3a1f4c');
  px(ctx, 12, 3, 12, 6, '#562d68');
  px(ctx, 13, 3, 10, 2, '#92447a');
  return { canvas: c, w, h };
}

/**
 * Neon City Expressway Pillar (20x66)
 */
function buildCityPillar(): SpriteAsset {
  const w = 20;
  const h = 66;
  const [c, ctx] = makeCanvas(w, h);
  px(ctx, 3, 2, 14, 64, '#181c30');
  px(ctx, 5, 4, 10, 60, '#232944');
  // Vertical neon light strip
  px(ctx, 9, 6, 2, 52, '#32e8ff');
  px(ctx, 7, 6, 6, 52, 'rgba(50,232,255,0.2)');
  // Top magenta cap
  px(ctx, 2, 2, 16, 4, '#ff3c9e');
  return { canvas: c, w, h };
}

export type SpriteAtlas = Record<SpriteId, SpriteAsset>;

let cachedAtlas: SpriteAtlas | null = null;

export function getSpriteAtlas(): SpriteAtlas {
  if (cachedAtlas) return cachedAtlas;

  cachedAtlas = {
    player_hard_left: buildPlayerCar(-2),
    player_left: buildPlayerCar(-1),
    player_straight: buildPlayerCar(0),
    player_right: buildPlayerCar(1),
    player_hard_right: buildPlayerCar(2),

    sedan_cyan: buildSedan('#3498b8', '#22657c', '#74d6f4'),
    sedan_amber: buildSedan('#cc8234', '#8e551c', '#ffbe68'),
    sedan_white: buildSedan('#c4ccd8', '#8690a4', '#eef4ff'),
    sedan_crimson: buildSedan('#a2324c', '#6c1c30', '#de607c'),

    hatch_teal: buildHatch('#2e9688', '#1d645a', '#6ad4c6'),
    hatch_orange: buildHatch('#d6663a', '#964220', '#ff9e6e'),

    van_silver: buildVan('#a8b2c6', '#727c92', '#dde5f4', '#3c88d8'),
    van_blue: buildVan('#3e649c', '#26426e', '#7aa4de', '#f0c248'),

    truck_white: buildTruck('#d8dee8', '#98a2b8', '#d83848'),
    truck_dark: buildTruck('#566078', '#384054', '#f2a434'),

    oncoming_white: buildOncomingCar('#d6deec', '#949eb4', '#ffffff'),
    oncoming_red: buildOncomingCar('#cf344a', '#8c1c2c', '#ff7086'),

    rival_cyan: buildRivalCar('#00c8ff', '#007aa8', '#8cf0ff', '#ffffff'),
    rival_yellow: buildRivalCar('#ffd426', '#b88a08', '#fff494', '#161824'),
    rival_magenta: buildRivalCar('#ff2e9c', '#a81260', '#ff8ed0', '#3cf0ff'),
    rival_lime: buildRivalCar('#38e664', '#18963a', '#9effb4', '#161824'),
    rival_orange: buildRivalCar('#ff7418', '#b04206', '#ffba72', '#fff2d6'),
    rival_chrome: buildRivalCar('#d2dceb', '#7a88a4', '#ffffff', '#ff2e58'),

    palm_left: buildPalm(false),
    palm_right: buildPalm(true),
    lamp_left: buildLamp('left'),
    lamp_right: buildLamp('right'),
    billboard_turbo: buildBillboard('TURBO', '#ff3488', '#1c0c2e', '#32e8ff'),
    billboard_redline: buildBillboard('REDLINE', '#ff9c28', '#221018', '#ff3458'),
    billboard_coast: buildBillboard('COAST 89', '#34e8ff', '#0e1a36', '#ff54a8'),
    billboard_neon: buildBillboard('APEX GT', '#64ff78', '#0e241c', '#ffe442'),
    bridge_tower: buildBridgeTower(),
    rock_coast: buildRock(),
    city_pillar: buildCityPillar(),
  };

  return cachedAtlas;
}
