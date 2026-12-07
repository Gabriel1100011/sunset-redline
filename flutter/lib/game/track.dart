import 'dart:math' as math;
import 'types.dart';

double _easeIn(double a, double b, double t) => a + (b - a) * t * t;

double _easeInOut(double a, double b, double t) =>
    a + (b - a) * (0.5 - math.cos(t * math.pi) * 0.5);

const List<SpriteId> _billboards = [
  SpriteId.billboardTurbo,
  SpriteId.billboardRedline,
  SpriteId.billboardCoast,
  SpriteId.billboardNeon,
];

class TrackData {
  final GameMode mode;
  final List<RoadSegment> segments;
  double totalLength;
  final int finishSegment;
  final List<int> checkpointSegments;

  final double mapMinX;
  final double mapMaxX;
  final double mapMinY;
  final double mapMaxY;

  double endlessCursorHeading;
  double endlessCursorX;
  double endlessCursorY;
  int endlessChunkCount;
  int endlessNextCheckpoint;

  TrackData({
    required this.mode,
    required this.segments,
    required this.totalLength,
    required this.finishSegment,
    required this.checkpointSegments,
    required this.mapMinX,
    required this.mapMaxX,
    required this.mapMinY,
    required this.mapMaxY,
    required this.endlessCursorHeading,
    required this.endlessCursorX,
    required this.endlessCursorY,
    required this.endlessChunkCount,
    required this.endlessNextCheckpoint,
  });
}

class _BuilderState {
  final List<RoadSegment> segments;
  final List<int> checkpointSegments;
  double lastY;
  double heading;
  double mapX;
  double mapY;
  int rngSeed;

  _BuilderState({
    required this.segments,
    required this.checkpointSegments,
    required this.lastY,
    required this.heading,
    required this.mapX,
    required this.mapY,
    required this.rngSeed,
  });
}

double _nextRand(_BuilderState state) {
  state.rngSeed = (state.rngSeed * 1664525 + 1013904223) & 0xFFFFFFFF;
  return state.rngSeed / 4294967296.0;
}

RoadSegment _addSegment(
  _BuilderState state,
  double curve,
  double y,
  double zone,
  double tunnel,
  double bridge,
) {
  final int index = state.segments.length;
  final p1 = RoadPoint(worldZ: index * segmentLength, worldY: state.lastY);
  final p2 = RoadPoint(worldZ: (index + 1) * segmentLength, worldY: y);
  state.lastY = y;

  state.heading += curve * 0.0115;
  state.mapX += math.sin(state.heading);
  state.mapY -= math.cos(state.heading);

  final seg = RoadSegment(
    index: index,
    p1: p1,
    p2: p2,
    curve: curve,
    zone: zone,
    tunnel: tunnel,
    bridge: bridge,
    mapX: state.mapX,
    mapY: state.mapY,
    mapHeading: state.heading,
  );
  state.segments.add(seg);
  return seg;
}

void _addRoadSection(
  _BuilderState state,
  int enter,
  int hold,
  int leave,
  double curve,
  double hillY,
  double zoneStart,
  double zoneEnd, {
  double tunnelLevel = 0.0,
  double bridgeLevel = 0.0,
}) {
  final double startY = state.lastY;
  final double endY = startY + hillY * segmentLength;
  final int total = enter + hold + leave;
  if (total <= 0) return;

  for (int n = 0; n < enter; n++) {
    final double t = (n + 1) / total;
    final double zVal = zoneStart + (zoneEnd - zoneStart) * t;
    final double c = _easeIn(0, curve, n / math.max(1, enter));
    final double y = _easeInOut(startY, endY, t);
    final double tun = tunnelLevel > 0 ? _easeIn(0, tunnelLevel, n / math.max(1, enter)) : 0.0;
    final double br = bridgeLevel > 0 ? _easeIn(0, bridgeLevel, n / math.max(1, enter)) : 0.0;
    _addSegment(state, c, y, zVal, tun, br);
  }
  for (int n = 0; n < hold; n++) {
    final double t = (enter + n + 1) / total;
    final double zVal = zoneStart + (zoneEnd - zoneStart) * t;
    final double y = _easeInOut(startY, endY, t);
    _addSegment(state, curve, y, zVal, tunnelLevel, bridgeLevel);
  }
  for (int n = 0; n < leave; n++) {
    final double t = (enter + hold + n + 1) / total;
    final double zVal = zoneStart + (zoneEnd - zoneStart) * t;
    final double c = _easeInOut(curve, 0, n / math.max(1, leave));
    final double y = _easeInOut(startY, endY, t);
    final double tun = tunnelLevel > 0 ? _easeInOut(tunnelLevel, 0, n / math.max(1, leave)) : 0.0;
    final double br = bridgeLevel > 0 ? _easeInOut(bridgeLevel, 0, n / math.max(1, leave)) : 0.0;
    _addSegment(state, c, y, zVal, tun, br);
  }
}

void _decorateRange(_BuilderState state, int startIdx, int endIdx) {
  final segs = state.segments;
  for (int i = startIdx; i < endIdx && i < segs.length; i++) {
    final seg = segs[i];
    final int zBand = (((seg.zone % 4) + 4) % 4).floor();
    final props = seg.sprites;

    if (seg.tunnel > 0.6) continue;

    if (seg.bridge > 0.5) {
      if (i % 34 == 0) {
        props.add(const RoadsideProp(sprite: SpriteId.bridgeTower, offset: -1.42, scale: 1.55));
        props.add(const RoadsideProp(sprite: SpriteId.bridgeTower, offset: 1.42, scale: 1.55));
      } else if (i % 10 == 0) {
        props.add(const RoadsideProp(sprite: SpriteId.lampLeft, offset: -1.16, scale: 1.05));
        props.add(const RoadsideProp(sprite: SpriteId.lampRight, offset: 1.16, scale: 1.05));
      }
      continue;
    }

    if (zBand == 0) {
      if (i % 7 == 0) {
        props.add(RoadsideProp(sprite: SpriteId.palmLeft, offset: -1.35 - (i % 3) * 0.22, scale: 1.25));
      }
      if (i % 7 == 3) {
        props.add(RoadsideProp(sprite: SpriteId.palmRight, offset: 1.35 + (i % 3) * 0.22, scale: 1.25));
      }
      if (i % 16 == 0) {
        props.add(const RoadsideProp(sprite: SpriteId.lampLeft, offset: -1.18, scale: 1.0));
        props.add(const RoadsideProp(sprite: SpriteId.lampRight, offset: 1.18, scale: 1.0));
      }
      if (i % 38 == 12) {
        final bb = _billboards[(i >> 3) % _billboards.length];
        props.add(RoadsideProp(sprite: bb, offset: i % 76 < 38 ? -1.58 : 1.58, scale: 1.15));
      }
      if (i % 19 == 6) {
        props.add(RoadsideProp(sprite: SpriteId.rockCoast, offset: _nextRand(state) > 0.5 ? -2.2 : 2.2, scale: 1.1));
      }
    } else if (zBand == 1) {
      if (i % 11 == 0) {
        props.add(const RoadsideProp(sprite: SpriteId.lampLeft, offset: -1.18, scale: 1.05));
        props.add(const RoadsideProp(sprite: SpriteId.lampRight, offset: 1.18, scale: 1.05));
      }
      if (i % 18 == 5) {
        props.add(const RoadsideProp(sprite: SpriteId.palmLeft, offset: -1.65, scale: 1.15));
        props.add(const RoadsideProp(sprite: SpriteId.palmRight, offset: 1.65, scale: 1.15));
      }
      if (i % 42 == 14) {
        final bb = _billboards[(i >> 2) % _billboards.length];
        props.add(RoadsideProp(sprite: bb, offset: i % 84 < 42 ? -1.6 : 1.6, scale: 1.15));
      }
    } else if (zBand == 2) {
      if (i % 9 == 0) {
        props.add(const RoadsideProp(sprite: SpriteId.lampLeft, offset: -1.16, scale: 1.05));
        props.add(const RoadsideProp(sprite: SpriteId.lampRight, offset: 1.16, scale: 1.05));
      }
      if (i % 22 == 4) {
        props.add(const RoadsideProp(sprite: SpriteId.cityPillar, offset: -1.52, scale: 1.25));
        props.add(const RoadsideProp(sprite: SpriteId.cityPillar, offset: 1.52, scale: 1.25));
      }
      if (i % 34 == 10) {
        final bb = _billboards[(i + 1) % _billboards.length];
        props.add(RoadsideProp(sprite: bb, offset: i % 68 < 34 ? -1.62 : 1.62, scale: 1.18));
      }
    } else {
      if (i % 8 == 0) {
        props.add(const RoadsideProp(sprite: SpriteId.lampLeft, offset: -1.16, scale: 1.05));
        props.add(const RoadsideProp(sprite: SpriteId.lampRight, offset: 1.16, scale: 1.05));
      }
      if (i % 16 == 4) {
        props.add(const RoadsideProp(sprite: SpriteId.cityPillar, offset: -1.48, scale: 1.3));
        props.add(const RoadsideProp(sprite: SpriteId.cityPillar, offset: 1.48, scale: 1.3));
      }
      if (i % 28 == 8) {
        final bb = _billboards[(i >> 1) % _billboards.length];
        props.add(RoadsideProp(sprite: bb, offset: i % 56 < 28 ? -1.65 : 1.65, scale: 1.2));
      }
    }
  }
}

TrackData buildRaceTrack() {
  final state = _BuilderState(
    segments: [],
    checkpointSegments: [],
    lastY: 0,
    heading: 0,
    mapX: 0,
    mapY: 0,
    rngSeed: 19860812,
  );

  // Zone 0: Sunset Palm Coast
  _addRoadSection(state, 10, 38, 10, 0, 0, 0.0, 0.15);
  _addRoadSection(state, 18, 42, 18, 2.2, 22, 0.15, 0.38);
  _addRoadSection(state, 16, 36, 16, -2.8, -18, 0.38, 0.62);
  _addRoadSection(state, 14, 24, 14, 3.2, 12, 0.62, 0.80);
  _addRoadSection(state, 14, 28, 14, -2.4, -10, 0.80, 0.96);
  _addRoadSection(state, 8, 20, 8, 0, 6, 0.96, 1.05);

  final int cp1 = state.segments.length - 12;
  state.segments[cp1].checkpointIndex = 0;
  state.checkpointSegments.add(cp1);

  // Zone 1: Twilight Bay Bridge
  _addRoadSection(state, 16, 36, 16, 1.6, 36, 1.05, 1.28, bridgeLevel: 0.75);
  _addRoadSection(state, 20, 50, 20, 2.5, 10, 1.28, 1.56, bridgeLevel: 1.0);
  _addRoadSection(state, 18, 46, 18, -3.1, -24, 1.56, 1.82, bridgeLevel: 1.0);
  _addRoadSection(state, 16, 40, 16, 1.8, -22, 1.82, 2.02, bridgeLevel: 0.85);

  final int cp2 = state.segments.length - 14;
  state.segments[cp2].checkpointIndex = 1;
  state.checkpointSegments.add(cp2);

  // Zone 2: Neon Tunnel & Overpass
  _addRoadSection(state, 14, 28, 14, 0.8, -14, 2.02, 2.22, tunnelLevel: 0.9);
  _addRoadSection(state, 18, 46, 18, -3.3, 6, 2.22, 2.50, tunnelLevel: 1.0);
  _addRoadSection(state, 18, 44, 18, 3.4, 20, 2.50, 2.78, tunnelLevel: 1.0);
  _addRoadSection(state, 16, 36, 16, -2.2, -12, 2.78, 3.02);

  final int cp3 = state.segments.length - 14;
  state.segments[cp3].checkpointIndex = 2;
  state.checkpointSegments.add(cp3);

  // Zone 3: Midnight Metropolis
  _addRoadSection(state, 14, 34, 14, 2.9, 14, 3.02, 3.24);
  _addRoadSection(state, 16, 34, 16, -3.6, -20, 3.24, 3.48);
  _addRoadSection(state, 16, 36, 16, 3.5, 18, 3.48, 3.72);
  _addRoadSection(state, 14, 30, 14, -2.8, -14, 3.72, 3.92);
  _addRoadSection(state, 12, 52, 12, 0.4, 0, 3.92, 3.98);

  final int finishIdx = state.segments.length - 36;
  state.segments[finishIdx].isFinish = true;

  // Runoff segments after finish line
  _addRoadSection(state, 10, 60, 10, 0, 0, 3.98, 3.99);

  _decorateRange(state, 0, state.segments.length);

  double minX = double.infinity;
  double maxX = double.negativeInfinity;
  double minY = double.infinity;
  double maxY = double.negativeInfinity;
  for (final s in state.segments) {
    if (s.mapX < minX) minX = s.mapX;
    if (s.mapX > maxX) maxX = s.mapX;
    if (s.mapY < minY) minY = s.mapY;
    if (s.mapY > maxY) maxY = s.mapY;
  }

  return TrackData(
    mode: GameMode.race,
    segments: state.segments,
    totalLength: state.segments.length * segmentLength,
    finishSegment: finishIdx,
    checkpointSegments: state.checkpointSegments,
    mapMinX: minX,
    mapMaxX: maxX,
    mapMinY: minY,
    mapMaxY: maxY,
    endlessCursorHeading: state.heading,
    endlessCursorX: state.mapX,
    endlessCursorY: state.mapY,
    endlessChunkCount: 0,
    endlessNextCheckpoint: 0,
  );
}

TrackData buildEndlessTrack() {
  final track = TrackData(
    mode: GameMode.endless,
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
  );

  final state = _BuilderState(
    segments: track.segments,
    checkpointSegments: track.checkpointSegments,
    lastY: 0,
    heading: 0,
    mapX: 0,
    mapY: 0,
    rngSeed: 8675309,
  );
  _addRoadSection(state, 8, 36, 8, 0, 0, 0, 0.12);
  _decorateRange(state, 0, state.segments.length);

  track.endlessCursorHeading = state.heading;
  track.endlessCursorX = state.mapX;
  track.endlessCursorY = state.mapY;
  track.totalLength = track.segments.length * segmentLength;

  appendEndlessChunk(track);
  appendEndlessChunk(track);
  appendEndlessChunk(track);

  return track;
}

void appendEndlessChunk(TrackData track) {
  final int startIdx = track.segments.length;
  final RoadSegment? lastSeg = startIdx > 0 ? track.segments[startIdx - 1] : null;
  final state = _BuilderState(
    segments: track.segments,
    checkpointSegments: track.checkpointSegments,
    lastY: lastSeg?.p2.worldY ?? 0.0,
    heading: track.endlessCursorHeading,
    mapX: track.endlessCursorX,
    mapY: track.endlessCursorY,
    rngSeed: 1337 + track.endlessChunkCount * 7919,
  );

  final int chunkIdx = track.endlessChunkCount;
  final double zoneStart = (chunkIdx * 0.52) % 4.0;
  final double zoneEnd = zoneStart + 0.52;
  final int zBand = zoneStart.floor() % 4;
  final double isBridge = (zBand == 1 && chunkIdx.isOdd) ? 1.0 : 0.0;
  final double isTunnel = (zBand == 2 && chunkIdx.isOdd) ? 1.0 : 0.0;

  final double intensity = math.min(4.0, 2.2 + chunkIdx * 0.14);
  for (int p = 0; p < 3; p++) {
    final double zA = zoneStart + (zoneEnd - zoneStart) * (p / 3.0);
    final double zB = zoneStart + (zoneEnd - zoneStart) * ((p + 1) / 3.0);
    final int dir = (chunkIdx + p).isEven ? 1 : -1;
    final double curve = dir * (0.9 + _nextRand(state) * intensity);
    final double hill = ((_nextRand(state) - 0.48) * 34).roundToDouble();
    final int hold = 24 + (_nextRand(state) * 24).floor();
    _addRoadSection(
      state,
      14,
      hold,
      14,
      curve,
      hill,
      zA,
      zB,
      tunnelLevel: isTunnel,
      bridgeLevel: isBridge,
    );
  }

  while (track.endlessNextCheckpoint < track.segments.length) {
    final int cpIdx = track.endlessNextCheckpoint;
    track.segments[cpIdx].checkpointIndex = track.checkpointSegments.length;
    track.checkpointSegments.add(cpIdx);
    track.endlessNextCheckpoint += 235;
  }

  _decorateRange(state, startIdx, track.segments.length);

  track.endlessCursorHeading = state.heading;
  track.endlessCursorX = state.mapX;
  track.endlessCursorY = state.mapY;
  track.endlessChunkCount += 1;
  track.totalLength = track.segments.length * segmentLength;
}
