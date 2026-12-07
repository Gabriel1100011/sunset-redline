import 'dart:ui' show Color;

class ZonePalette {
  final String name;
  final Color skyTop;
  final Color skyMid;
  final Color skyHorizon;
  final Color sunTop;
  final Color sunBottom;
  final double sunAlpha;
  final double starsAlpha;
  final Color mountainFar;
  final Color mountainNear;
  final Color cityGlow;
  final Color citySilhouette;
  final Color roadLight;
  final Color roadDark;
  final Color rumbleLight;
  final Color rumbleDark;
  final Color laneMarker;
  final Color terrainLight;
  final Color terrainDark;
  final Color fog;
  final double ambientDarkness;
  final double headlightStrength;

  const ZonePalette({
    required this.name,
    required this.skyTop,
    required this.skyMid,
    required this.skyHorizon,
    required this.sunTop,
    required this.sunBottom,
    required this.sunAlpha,
    required this.starsAlpha,
    required this.mountainFar,
    required this.mountainNear,
    required this.cityGlow,
    required this.citySilhouette,
    required this.roadLight,
    required this.roadDark,
    required this.rumbleLight,
    required this.rumbleDark,
    required this.laneMarker,
    required this.terrainLight,
    required this.terrainDark,
    required this.fog,
    required this.ambientDarkness,
    required this.headlightStrength,
  });
}

Color _rgb(int r, int g, int b) => Color.fromARGB(255, r, g, b);

double _lerpNum(double a, double b, double t) => a + (b - a) * t;

Color lerpOpaqueColor(Color a, Color b, double t) {
  final int ar = (a.r * 255.0).round();
  final int ag = (a.g * 255.0).round();
  final int ab = (a.b * 255.0).round();
  final int br = (b.r * 255.0).round();
  final int bg = (b.g * 255.0).round();
  final int bb = (b.b * 255.0).round();
  return Color.fromARGB(
    255,
    (ar + (br - ar) * t).round(),
    (ag + (bg - ag) * t).round(),
    (ab + (bb - ab) * t).round(),
  );
}

final List<ZonePalette> zonePalettes = [
  // Zone 0: SUNSET PALM COAST
  ZonePalette(
    name: 'SUNSET COAST',
    skyTop: _rgb(28, 16, 62),
    skyMid: _rgb(146, 42, 108),
    skyHorizon: _rgb(255, 134, 68),
    sunTop: _rgb(255, 232, 104),
    sunBottom: _rgb(255, 58, 118),
    sunAlpha: 1.0,
    starsAlpha: 0.18,
    mountainFar: _rgb(72, 26, 78),
    mountainNear: _rgb(42, 18, 56),
    cityGlow: _rgb(255, 128, 92),
    citySilhouette: _rgb(32, 14, 46),
    roadLight: _rgb(62, 54, 72),
    roadDark: _rgb(52, 44, 62),
    rumbleLight: _rgb(255, 92, 106),
    rumbleDark: _rgb(246, 232, 214),
    laneMarker: _rgb(255, 206, 124),
    terrainLight: _rgb(78, 38, 72),
    terrainDark: _rgb(62, 28, 58),
    fog: _rgb(198, 78, 104),
    ambientDarkness: 0.08,
    headlightStrength: 0.28,
  ),
  // Zone 1: TWILIGHT BAY BRIDGE
  ZonePalette(
    name: 'TWILIGHT BAY',
    skyTop: _rgb(14, 14, 42),
    skyMid: _rgb(58, 28, 86),
    skyHorizon: _rgb(208, 76, 124),
    sunTop: _rgb(255, 152, 92),
    sunBottom: _rgb(192, 34, 112),
    sunAlpha: 0.52,
    starsAlpha: 0.55,
    mountainFar: _rgb(34, 20, 62),
    mountainNear: _rgb(18, 24, 52),
    cityGlow: _rgb(255, 84, 154),
    citySilhouette: _rgb(18, 16, 40),
    roadLight: _rgb(46, 44, 62),
    roadDark: _rgb(38, 36, 52),
    rumbleLight: _rgb(255, 166, 52),
    rumbleDark: _rgb(42, 54, 74),
    laneMarker: _rgb(232, 240, 255),
    terrainLight: _rgb(22, 34, 64),
    terrainDark: _rgb(16, 26, 52),
    fog: _rgb(92, 36, 92),
    ambientDarkness: 0.22,
    headlightStrength: 0.58,
  ),
  // Zone 2: NEON TUNNEL & OVERPASS
  ZonePalette(
    name: 'NEON TUNNEL',
    skyTop: _rgb(8, 10, 24),
    skyMid: _rgb(16, 22, 46),
    skyHorizon: _rgb(44, 92, 138),
    sunTop: _rgb(64, 210, 255),
    sunBottom: _rgb(36, 98, 198),
    sunAlpha: 0.0,
    starsAlpha: 0.72,
    mountainFar: _rgb(14, 18, 36),
    mountainNear: _rgb(10, 14, 28),
    cityGlow: _rgb(56, 222, 255),
    citySilhouette: _rgb(12, 16, 30),
    roadLight: _rgb(38, 42, 56),
    roadDark: _rgb(30, 34, 46),
    rumbleLight: _rgb(44, 232, 255),
    rumbleDark: _rgb(28, 36, 52),
    laneMarker: _rgb(255, 194, 68),
    terrainLight: _rgb(18, 22, 34),
    terrainDark: _rgb(14, 18, 28),
    fog: _rgb(18, 32, 58),
    ambientDarkness: 0.34,
    headlightStrength: 0.88,
  ),
  // Zone 3: MIDNIGHT METROPOLIS
  ZonePalette(
    name: 'MIDNIGHT CITY',
    skyTop: _rgb(6, 8, 20),
    skyMid: _rgb(18, 16, 44),
    skyHorizon: _rgb(84, 34, 102),
    sunTop: _rgb(220, 238, 255),
    sunBottom: _rgb(124, 186, 255),
    sunAlpha: 0.0,
    starsAlpha: 1.0,
    mountainFar: _rgb(16, 14, 38),
    mountainNear: _rgb(12, 12, 28),
    cityGlow: _rgb(255, 68, 164),
    citySilhouette: _rgb(10, 10, 24),
    roadLight: _rgb(36, 38, 52),
    roadDark: _rgb(28, 30, 42),
    rumbleLight: _rgb(255, 62, 148),
    rumbleDark: _rgb(66, 234, 255),
    laneMarker: _rgb(242, 248, 255),
    terrainLight: _rgb(16, 18, 34),
    terrainDark: _rgb(12, 14, 26),
    fog: _rgb(36, 20, 56),
    ambientDarkness: 0.40,
    headlightStrength: 1.0,
  ),
];

ZonePalette samplePalette(double zoneValue) {
  final int count = zonePalettes.length;
  final double wrapped = ((zoneValue % count) + count) % count;
  final int idxA = wrapped.floor();
  final int idxB = (idxA + 1) % count;
  final double frac = wrapped - idxA;
  final double t = frac <= 0.7 ? 0.0 : (frac - 0.7) / 0.3;
  final a = zonePalettes[idxA];
  if (t <= 0.001) return a;
  final b = zonePalettes[idxB];

  return ZonePalette(
    name: t < 0.5 ? a.name : b.name,
    skyTop: lerpOpaqueColor(a.skyTop, b.skyTop, t),
    skyMid: lerpOpaqueColor(a.skyMid, b.skyMid, t),
    skyHorizon: lerpOpaqueColor(a.skyHorizon, b.skyHorizon, t),
    sunTop: lerpOpaqueColor(a.sunTop, b.sunTop, t),
    sunBottom: lerpOpaqueColor(a.sunBottom, b.sunBottom, t),
    sunAlpha: _lerpNum(a.sunAlpha, b.sunAlpha, t),
    starsAlpha: _lerpNum(a.starsAlpha, b.starsAlpha, t),
    mountainFar: lerpOpaqueColor(a.mountainFar, b.mountainFar, t),
    mountainNear: lerpOpaqueColor(a.mountainNear, b.mountainNear, t),
    cityGlow: lerpOpaqueColor(a.cityGlow, b.cityGlow, t),
    citySilhouette: lerpOpaqueColor(a.citySilhouette, b.citySilhouette, t),
    roadLight: lerpOpaqueColor(a.roadLight, b.roadLight, t),
    roadDark: lerpOpaqueColor(a.roadDark, b.roadDark, t),
    rumbleLight: lerpOpaqueColor(a.rumbleLight, b.rumbleLight, t),
    rumbleDark: lerpOpaqueColor(a.rumbleDark, b.rumbleDark, t),
    laneMarker: lerpOpaqueColor(a.laneMarker, b.laneMarker, t),
    terrainLight: lerpOpaqueColor(a.terrainLight, b.terrainLight, t),
    terrainDark: lerpOpaqueColor(a.terrainDark, b.terrainDark, t),
    fog: lerpOpaqueColor(a.fog, b.fog, t),
    ambientDarkness: _lerpNum(a.ambientDarkness, b.ambientDarkness, t),
    headlightStrength: _lerpNum(a.headlightStrength, b.headlightStrength, t),
  );
}
