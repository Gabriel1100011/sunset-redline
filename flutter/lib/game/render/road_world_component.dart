import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle, TextDirection, TextAlign, FontWeight;

import '../palettes.dart';
import '../simulation.dart';
import '../sprites/pixel_atlas.dart';
import '../sunset_redline_game.dart';
import '../types.dart';
import 'quad_batch.dart';

class _Star {
  final double x;
  final double y;
  final double phase;
  final bool bright;
  const _Star(this.x, this.y, this.phase, this.bright);
}

class _Building {
  final double x;
  final double w;
  final double h;
  final ui.Color accent;
  final int windowSeed;
  const _Building(this.x, this.w, this.h, this.accent, this.windowSeed);
}

class RoadWorldComponent extends Component with HasGameReference<SunsetRedlineGame> {
  final QuadBatch _quadBatch = QuadBatch(maxQuads: 4096);
  final AtlasBatch _atlasBatch = AtlasBatch(maxSprites: 512);
  final List<_Star> _stars = [];
  final List<_Building> _buildings = [];
  final math.Random _shakeRng = math.Random();
  final ui.Paint _solidPaint = ui.Paint()..isAntiAlias = false;

  double _animTime = 0;

  RoadWorldComponent() : super(priority: 1) {
    _initBackdrop();
  }

  void _initBackdrop() {
    int seed = 424242;
    double rand() {
      seed = (seed * 1664525 + 1013904223) & 0xFFFFFFFF;
      return seed / 4294967296.0;
    }

    for (int i = 0; i < 65; i++) {
      _stars.add(_Star(rand(), rand() * 0.42, rand() * math.pi * 2, rand() > 0.72));
    }

    double bx = 0;
    const accents = [
      ui.Color(0xFF34E8FF),
      ui.Color(0xFFFF409C),
      ui.Color(0xFFFFC842),
      ui.Color(0xFF70FF88),
    ];
    while (bx < 512) {
      final double bw = 10.0 + (rand() * 18).floor();
      final double bh = 16.0 + (rand() * 44).floor();
      _buildings.add(_Building(
        bx,
        bw,
        bh,
        accents[(rand() * accents.length).floor()],
        (rand() * 9999).floor(),
      ));
      bx += bw + 1 + (rand() * 4).floor();
    }
  }

  @override
  void update(double dt) {
    _animTime += dt;
  }

  void _project(
    RoadPoint p,
    double cameraX,
    double cameraY,
    double cameraZ,
    double cameraDepthVal,
    double width,
    double height,
    double horizonY,
  ) {
    p.camX = p.worldX - cameraX;
    p.camY = p.worldY - cameraY;
    p.camZ = p.worldZ - cameraZ;
    final double dz = math.max(1.0, p.camZ);
    p.screenScale = cameraDepthVal / dz;
    p.screenX = (width * 0.5 + p.screenScale * p.camX * width * 0.5).roundToDouble();
    p.screenY = (horizonY - p.screenScale * p.camY * height * 0.5).roundToDouble();
    p.screenW = (p.screenScale * roadWidth * width * 0.5).roundToDouble();
  }

  @override
  void render(ui.Canvas canvas) {
    final atlas = game.atlas;
    final sim = game.sim;
    final double W = game.size.x;
    final double H = game.size.y;
    if (atlas == null || W <= 0 || H <= 0) return;

    final track = sim.track;
    final segs = track.segments;
    if (segs.isEmpty) return;

    final double pxUnit = (W / 256.0).clamp(0.8, 3.0);
    final int baseIdx = sim.getPlayerSegmentIndex();
    final baseSeg = segs[baseIdx];
    final double basePercent = (sim.playerZ % segmentLength) / segmentLength;

    final double playerY = baseSeg.p1.worldY + (baseSeg.p2.worldY - baseSeg.p1.worldY) * basePercent;
    final nextSeg = segs[math.min(segs.length - 1, baseIdx + 1)];
    final double slope = (nextSeg.p2.worldY - baseSeg.p1.worldY) / segmentLength;

    final pal = samplePalette(baseSeg.zone);
    final double horizonY = (H * 0.45 - (slope * 16).clamp(-18.0, 18.0) * pxUnit).roundToDouble();
    final double fov = sim.isBoosting ? 0.76 : cameraDepth;

    double shakeX = 0;
    double shakeY = 0;
    if (sim.shakeTime > 0) {
      shakeX = ((_shakeRng.nextDouble() - 0.5) * 2 * sim.shakeMag * pxUnit).roundToDouble();
      shakeY = ((_shakeRng.nextDouble() - 0.5) * 2 * sim.shakeMag * pxUnit).roundToDouble();
    }

    canvas.save();
    canvas.clipRect(ui.Rect.fromLTWH(0, 0, W, H));
    if (shakeX != 0 || shakeY != 0) {
      canvas.translate(shakeX, shakeY);
    }

    // 1. Sky, Sunset, Stars, Ridge, Neon Skyline & Bay Water Reflections
    _drawSkyAndBackdrop(canvas, pal, W, H, horizonY, pxUnit, sim, baseSeg.bridge);

    // 2. Project & GPU-Batch Road Quads Front-to-Back
    double x = 0;
    double dx = -(baseSeg.curve * basePercent);
    double maxy = H;

    final double camX = sim.playerX * roadWidth;
    final double camY = playerY + cameraHeight;
    final double camZ = sim.playerZ;
    final int drawCount = math.min(drawDistance, segs.length - 1 - baseIdx);

    _quadBatch.reset();
    for (int n = 0; n < drawCount; n++) {
      final seg = segs[baseIdx + n];
      seg.clip = maxy;

      _project(seg.p1, camX - x, camY, camZ, fov, W, H, horizonY);
      _project(seg.p2, camX - x - dx, camY, camZ, fov, W, H, horizonY);

      x += dx;
      dx += seg.curve;

      if (seg.p1.camZ <= fov || seg.p2.screenY >= seg.p1.screenY || seg.p2.screenY >= maxy) {
        continue;
      }

      _batchRoadSegment(seg, pal, W, n);
      maxy = seg.p2.screenY;
    }
    _quadBatch.flush(canvas);

    // 3. Back-to-Front Painter's Algorithm: Tunnels, Props, Gantries, Vehicles
    _atlasBatch.reset();
    for (int n = drawCount - 1; n >= 0; n--) {
      final seg = segs[baseIdx + n];
      if (seg.p1.camZ <= fov) continue;

      final bool hasTunnel = seg.tunnel > 0.25;
      final bool hasArch = seg.checkpointIndex >= 0 || seg.isFinish;
      final bool hasCars = seg.cars.isNotEmpty;

      if (hasTunnel) {
        _atlasBatch.flush(canvas, atlas.image);
        _drawTunnelSegment(canvas, seg, W, n);
      }

      final double segHalfW = seg.p1.screenW;
      for (final prop in seg.sprites) {
        final src = atlas.rects[prop.sprite];
        if (src == null) continue;
        final double scale = seg.p1.screenScale;
        final double spriteX = seg.p1.screenX + scale * prop.offset * roadWidth * W * 0.5;
        final double spriteY = seg.p1.screenY;
        final double destW = (src.width / 60.0) * segHalfW * prop.scale;
        final double uniformScale = destW / src.width;
        final double destH = src.height * uniformScale;
        final double alignX = prop.offset < 0 ? -1.0 : 0.0;
        final double dxPos = spriteX + destW * alignX;
        final double dyPos = spriteY - destH;
        _submitClippedSprite(src, dxPos, dyPos, destH, uniformScale, seg.clip);
      }

      if (hasArch) {
        _atlasBatch.flush(canvas, atlas.image);
        _drawRoadArch(canvas, seg, seg.isFinish ? 'FINISH' : 'CHECKPOINT', seg.isFinish, pxUnit);
      }

      if (hasCars) {
        for (final car in seg.cars) {
          if (car.z - sim.playerZ <= 80.0) continue;
          final src = atlas.rects[car.sprite];
          if (src == null) continue;
          final double carPct = (car.z % segmentLength) / segmentLength;
          final double scale = seg.p1.screenScale + (seg.p2.screenScale - seg.p1.screenScale) * carPct;
          final double roadHalfW = seg.p1.screenW + (seg.p2.screenW - seg.p1.screenW) * carPct;
          final double screenX =
              seg.p1.screenX +
              (seg.p2.screenX - seg.p1.screenX) * carPct +
              scale * car.offset * roadWidth * W * 0.5;
          final double screenY = seg.p1.screenY + (seg.p2.screenY - seg.p1.screenY) * carPct;

          final double laneWidthFactor = switch (car.kind) {
            VehicleKind.truck => 0.46,
            VehicleKind.van => 0.41,
            VehicleKind.rival => 0.41,
            VehicleKind.hatch => 0.35,
            _ => 0.38,
          };
          final double destW = roadHalfW * laneWidthFactor;
          final double uniformScale = destW / src.width;
          final double destH = src.height * uniformScale;
          final double dxPos = screenX - destW * 0.5;
          final double dyPos = screenY - destH;

          _submitClippedSprite(src, dxPos, dyPos, destH, uniformScale, seg.clip);
        }

        // Flush batch for this segment so vehicle lights & rival distance badges sit cleanly in front!
        _atlasBatch.flush(canvas, atlas.image);

        for (final car in seg.cars) {
          if (car.z - sim.playerZ <= 80.0) continue;
          final src = atlas.rects[car.sprite];
          if (src == null) continue;
          final double carPct = (car.z % segmentLength) / segmentLength;
          final double scale = seg.p1.screenScale + (seg.p2.screenScale - seg.p1.screenScale) * carPct;
          final double roadHalfW = seg.p1.screenW + (seg.p2.screenW - seg.p1.screenW) * carPct;
          final double screenX =
              seg.p1.screenX +
              (seg.p2.screenX - seg.p1.screenX) * carPct +
              scale * car.offset * roadWidth * W * 0.5;
          final double screenY = seg.p1.screenY + (seg.p2.screenY - seg.p1.screenY) * carPct;
          final double laneWidthFactor = switch (car.kind) {
            VehicleKind.truck => 0.46,
            VehicleKind.van => 0.41,
            VehicleKind.rival => 0.41,
            VehicleKind.hatch => 0.35,
            _ => 0.38,
          };
          final double destW = roadHalfW * laneWidthFactor;
          final double destH = destW * (src.height / src.width);
          final double dxPos = screenX - destW * 0.5;
          final double dyPos = screenY - destH;

          if (screenY - destH * 0.3 < seg.clip && destW >= 7 * pxUnit) {
            if (car.kind != VehicleKind.oncoming && (pal.headlightStrength > 0.25 || seg.tunnel > 0.3)) {
              final double glowA = math.min(0.62, (pal.headlightStrength + seg.tunnel * 0.4) * 0.48);
              _solidPaint.color = ui.Color.fromRGBO(255, 32, 68, glowA);
              final double gw = math.max(2.0, destW * 0.22);
              final double gh = math.max(2.0, destH * 0.16);
              canvas.drawRect(
                ui.Rect.fromLTWH((dxPos + destW * 0.1).roundToDouble(), (dyPos + destH * 0.52).roundToDouble(), gw.roundToDouble(), gh.roundToDouble()),
                _solidPaint,
              );
              canvas.drawRect(
                ui.Rect.fromLTWH((dxPos + destW * 0.68).roundToDouble(), (dyPos + destH * 0.52).roundToDouble(), gw.roundToDouble(), gh.roundToDouble()),
                _solidPaint,
              );
            }

            if (car.kind == VehicleKind.oncoming) {
              _solidPaint.color = const ui.Color(0xA6FFFABE);
              final double r = math.max(2.0, destW * 0.2);
              canvas.drawRect(
                ui.Rect.fromLTWH((dxPos + destW * 0.08).roundToDouble(), (dyPos + destH * 0.46).roundToDouble(), r.roundToDouble(), r.roundToDouble()),
                _solidPaint,
              );
              canvas.drawRect(
                ui.Rect.fromLTWH((dxPos + destW * 0.72).roundToDouble(), (dyPos + destH * 0.46).roundToDouble(), r.roundToDouble(), r.roundToDouble()),
                _solidPaint,
              );
            }

            if (car.turnSignal != 0 && ((_animTime * 9).floor() % 2 == 0)) {
              _solidPaint.color = const ui.Color(0xFFFFBC22);
              final double bx = car.turnSignal < 0 ? dxPos + destW * 0.06 : dxPos + destW * 0.82;
              canvas.drawRect(
                ui.Rect.fromLTWH(bx.roundToDouble(), (dyPos + destH * 0.5).roundToDouble(), math.max(2.0, destW * 0.14), math.max(2.0, destH * 0.14)),
                _solidPaint,
              );
            }

            if (car.isRival && destW >= 10 * pxUnit) {
              final double dz = car.z - sim.playerZ;
              final int? distM = (dz > 0 && dz < 38 * segmentLength) ? math.max(1, (dz / 50.0).round()) : null;
              _drawRivalMarker(
                canvas,
                screenX,
                dyPos - 4 * pxUnit,
                car.rivalColor ?? const ui.Color(0xFF2AE8FF),
                car.rivalNumber,
                distM,
                pxUnit,
              );
            }
          }
        }
      }
    }
    _atlasBatch.flush(canvas, atlas.image);

    // 4. Player Headlight Beam Cone
    if (pal.headlightStrength > 0.35 || baseSeg.tunnel > 0.3) {
      final double beamAlpha = math.min(0.24, (pal.headlightStrength + baseSeg.tunnel * 0.35) * 0.18);
      final beamPaint = ui.Paint()
        ..shader = ui.Gradient.linear(
          ui.Offset(W * 0.5, H * 0.82),
          ui.Offset(W * 0.5, horizonY + 14 * pxUnit),
          [
            ui.Color.fromRGBO(220, 242, 255, beamAlpha),
            const ui.Color.fromRGBO(220, 242, 255, 0),
          ],
        );
      final path = ui.Path()
        ..moveTo(W * 0.4, H * 0.83)
        ..lineTo(W * 0.6, H * 0.83)
        ..lineTo(W * 0.74, horizonY + 18 * pxUnit)
        ..lineTo(W * 0.26, horizonY + 18 * pxUnit)
        ..close();
      canvas.drawPath(path, beamPaint);
    }

    // 5. Player Supercar
    _drawPlayerCar(canvas, atlas, sim, W, H, pxUnit);

    // 6. Slipstream Streaks & Nitro Speed Lines
    _drawEffects(canvas, sim, W, H, pxUnit);

    // 7. Viewport Arcade HUD Chips, Rearview Threat Radar, Countdown & Popups
    _drawViewportOverlays(canvas, sim, W, H, pxUnit);

    canvas.restore();
  }

  void _submitClippedSprite(
    ui.Rect src,
    double destX,
    double destY,
    double destH,
    double uniformScale,
    double clipY,
  ) {
    if (uniformScale <= 0 || destH < 1.0) return;
    final double clipH = math.max(0.0, destY + destH - clipY);
    if (clipH >= destH) return;
    final double visibleH = destH - clipH;
    final double visibleSrcH = visibleH / uniformScale;
    _atlasBatch.addSprite(
      srcRect: src,
      destX: destX.roundToDouble(),
      destY: destY.roundToDouble(),
      uniformScale: uniformScale,
      visibleSrcHeight: visibleSrcH,
    );
  }

  void _drawSkyAndBackdrop(
    ui.Canvas canvas,
    ZonePalette pal,
    double W,
    double H,
    double horizonY,
    double pxUnit,
    GameSimulation sim,
    double bridgeAmount,
  ) {
    _quadBatch.reset();

    // Banded retro 16-bit sky gradient
    const int bands = 14;
    final double bandH = ((horizonY + 4) / bands).ceilToDouble();
    for (int i = 0; i < bands; i++) {
      final double t = i / (bands - 1);
      final ui.Color c = t < 0.55
          ? lerpOpaqueColor(pal.skyTop, pal.skyMid, t / 0.55)
          : lerpOpaqueColor(pal.skyMid, pal.skyHorizon, (t - 0.55) / 0.45);
      _quadBatch.addRect(0, i * bandH, W, bandH + 1, c);
    }

    // Ground fallback
    _quadBatch.addRect(0, horizonY, W, H - horizonY, pal.terrainDark);

    // Twinkling pixel stars
    if (pal.starsAlpha > 0.05) {
      for (final s in _stars) {
        final double twinkle = 0.55 + 0.45 * math.sin(_animTime * 3.2 + s.phase);
        final double sx = (((s.x * 256.0 - sim.skyOffset * 0.25) % 256.0 + 256.0) % 256.0) * pxUnit;
        final double sy = s.y * horizonY * 1.9;
        if (sy < horizonY - 12 * pxUnit) {
          _quadBatch.addRect(
            sx.roundToDouble(),
            sy.roundToDouble(),
            (s.bright ? 2.0 : 1.0) * pxUnit,
            1.0 * pxUnit,
            const ui.Color(0xFFEBF4FF).withValues(alpha: (pal.starsAlpha * twinkle).clamp(0.0, 1.0)),
          );
        }
      }
    }
    _quadBatch.flush(canvas);

    // Striped Synthwave Sun
    if (pal.sunAlpha > 0.04) {
      final double sunRadius = 28.0 * pxUnit;
      final double sunX = (W * 0.5 - ((sim.skyOffset * 0.35) % 80.0) * pxUnit).roundToDouble();
      final double sunY = (horizonY - sunRadius * 0.58).roundToDouble();

      final glowRect = ui.Rect.fromLTWH(0, math.max(0.0, sunY - sunRadius * 2), W, horizonY - math.max(0.0, sunY - sunRadius * 2));
      final glowPaint = ui.Paint()
        ..shader = ui.Gradient.radial(
          ui.Offset(sunX, sunY),
          sunRadius * 1.9,
          [
            pal.skyHorizon.withValues(alpha: 0.42 * pal.sunAlpha),
            pal.skyHorizon.withValues(alpha: 0.0),
          ],
        );
      canvas.drawRect(glowRect, glowPaint);

      _quadBatch.reset();
      final int rPx = (28).round();
      for (int dy = -rPx; dy <= rPx; dy++) {
        final double py = sunY + dy * pxUnit;
        if (py >= horizonY) break;
        if (dy > 3 && (dy % 5 == 0 || (dy > 14 && dy % 5 == 1))) continue;
        final double span = math.sqrt(rPx * rPx - dy * dy) * pxUnit;
        final double t = (dy + rPx) / (rPx * 2.0);
        final ui.Color c = lerpOpaqueColor(pal.sunTop, pal.sunBottom, t).withValues(alpha: pal.sunAlpha);
        _quadBatch.addRect(sunX - span, py, span * 2, pxUnit + 0.5, c);
      }
      _quadBatch.flush(canvas);
    }

    // Coastal Mountain Ridge
    final double mShift = ((sim.skyOffset * 0.7) % 256.0 + 256.0) % 256.0;
    _solidPaint.color = pal.mountainFar;
    final ridgePath = ui.Path()..moveTo(0, horizonY);
    for (double px = 0; px <= 272; px += 12) {
      final double worldX = px + mShift;
      final double mh = 9 + math.sin(worldX * 0.025) * 7 + math.cos(worldX * 0.062) * 4 + math.sin(worldX * 0.012) * 5;
      ridgePath.lineTo(px * pxUnit, (horizonY - math.max(3.0, mh) * pxUnit).roundToDouble());
    }
    ridgePath.lineTo(W, horizonY);
    ridgePath.close();
    canvas.drawPath(ridgePath, _solidPaint);

    // Glowing Neon City Skyline
    _quadBatch.reset();
    final double cityShift = ((sim.cityOffset) % 512.0 + 512.0) % 512.0;
    final double cityHeightScale = 0.42 + pal.headlightStrength * 0.72;
    final double windowLit = math.max(0.28, pal.headlightStrength);

    for (int tile = -1; tile <= 1; tile++) {
      final double baseOff = tile * 512.0 - cityShift;
      for (final b in _buildings) {
        final double bx = (baseOff + b.x) * pxUnit;
        final double bw = b.w * pxUnit;
        if (bx + bw < 0 || bx > W) continue;
        final double centerDist = (bx + bw * 0.5 - W * 0.5).abs() / pxUnit;
        final double bayGap = (pal.sunAlpha > 0.5 && centerDist < 42) ? 0.35 : 1.0;
        final double bh = math.max(6.0, (b.h * cityHeightScale * bayGap).roundToDouble()) * pxUnit;
        final double by = horizonY - bh;

        _quadBatch.addRect(bx, by, bw, bh, pal.citySilhouette);
        _quadBatch.addRect(bx + pxUnit, by, math.max(1.0, bw - 2 * pxUnit), pxUnit, b.accent.withValues(alpha: (0.35 + windowLit * 0.55).clamp(0.0, 1.0)));

        final ui.Color winCol = (b.windowSeed % 3 == 0 ? const ui.Color(0xFFFFD875) : b.accent)
            .withValues(alpha: (windowLit * 0.75).clamp(0.0, 1.0));
        for (double wy = by + 4 * pxUnit; wy < horizonY - 3 * pxUnit; wy += 4 * pxUnit) {
          for (double wx = bx + 2 * pxUnit; wx < bx + bw - 2 * pxUnit; wx += 4 * pxUnit) {
            final int hash = ((wx / pxUnit).round() * 13 + (wy / pxUnit).round() * 7 + b.windowSeed) & 3;
            if (hash != 0) {
              _quadBatch.addRect(wx, wy, 2 * pxUnit, 2 * pxUnit, winCol);
            }
          }
        }
      }
    }

    // Horizon neon haze
    _quadBatch.addRect(0, horizonY - 3 * pxUnit, W, 4 * pxUnit, pal.cityGlow.withValues(alpha: 0.22));

    // Bay water reflection when on Twilight Bay Bridge
    if (bridgeAmount > 0.3) {
      _quadBatch.addRect(0, horizonY, W, 16 * pxUnit, const ui.Color(0xA6162A58));
      final reflCol = pal.cityGlow.withValues(alpha: 0.42);
      for (int i = 0; i < 9; i++) {
        final double ry = horizonY + (2 + i * 2) * pxUnit;
        final double rw = (18 + ((i * 19 + (_animTime * 12).floor()) % 28)) * pxUnit;
        final double rx = W * 0.5 - rw * 0.5 + math.sin(_animTime * 2 + i) * 14 * pxUnit;
        _quadBatch.addRect(rx, ry, rw, pxUnit, reflCol);
      }
    }

    _quadBatch.flush(canvas);
  }

  void _batchRoadSegment(RoadSegment seg, ZonePalette pal, double W, int distIdx) {
    final p1 = seg.p1;
    final p2 = seg.p2;
    final bool isLight = (seg.index ~/ rumbleLength) % 2 == 0;

    // 1. Off-road terrain / water
    final ui.Color terrainCol = seg.bridge > 0.5
        ? (isLight ? const ui.Color(0xFF152546) : const ui.Color(0xFF101D3A))
        : (isLight ? pal.terrainLight : pal.terrainDark);
    _quadBatch.addRect(0, p2.screenY, W, p1.screenY - p2.screenY + 1, terrainCol);

    // 2. Shoulder / rumble curb
    final double r1 = p1.screenW * 1.16;
    final double r2 = p2.screenW * 1.16;
    _quadBatch.addQuad(
      p1.screenX,
      p1.screenY,
      r1,
      p2.screenX,
      p2.screenY,
      r2,
      isLight ? pal.rumbleLight : pal.rumbleDark,
    );

    // 3. Asphalt 4-lane surface
    _quadBatch.addQuad(
      p1.screenX,
      p1.screenY,
      p1.screenW,
      p2.screenX,
      p2.screenY,
      p2.screenW,
      isLight ? pal.roadLight : pal.roadDark,
    );

    // 4. Bridge steel guardrails
    if (seg.bridge > 0.5) {
      final ui.Color railCol = isLight ? const ui.Color(0xFF5A6B98) : const ui.Color(0xFF3D4A6E);
      final double railW1 = math.max(1.0, p1.screenW * 0.04);
      final double railW2 = math.max(1.0, p2.screenW * 0.04);
      _quadBatch.addQuad(p1.screenX - r1, p1.screenY, railW1, p2.screenX - r2, p2.screenY, railW2, railCol);
      _quadBatch.addQuad(p1.screenX + r1, p1.screenY, railW1, p2.screenX + r2, p2.screenY, railW2, railCol);
    }

    // 5. Center double divider
    final double cW1 = math.max(1.0, p1.screenW * 0.018);
    final double cW2 = math.max(1.0, p2.screenW * 0.018);
    _quadBatch.addQuad(p1.screenX, p1.screenY, cW1, p2.screenX, p2.screenY, cW2, pal.laneMarker.withValues(alpha: 0.85));

    // Outer dashed white lanes
    if (isLight) {
      final double dW1 = math.max(1.0, p1.screenW * 0.015);
      final double dW2 = math.max(1.0, p2.screenW * 0.015);
      final ui.Color dCol = pal.laneMarker.withValues(alpha: 0.72);
      _quadBatch.addQuad(p1.screenX - p1.screenW * 0.5, p1.screenY, dW1, p2.screenX - p2.screenW * 0.5, p2.screenY, dW2, dCol);
      _quadBatch.addQuad(p1.screenX + p1.screenW * 0.5, p1.screenY, dW1, p2.screenX + p2.screenW * 0.5, p2.screenY, dW2, dCol);
    }

    // Checkered road strip on Finish / Checkpoint
    if (seg.isFinish || seg.checkpointIndex >= 0) {
      const int cells = 10;
      final double cw1 = (p1.screenW * 2) / cells;
      final double cw2 = (p2.screenW * 2) / cells;
      for (int c = 0; c < cells; c++) {
        final double cx1 = p1.screenX - p1.screenW + (c + 0.5) * cw1;
        final double cx2 = p2.screenX - p2.screenW + (c + 0.5) * cw2;
        final ui.Color col = seg.isFinish
            ? (c.isEven ? const ui.Color(0xFFFFFFFF) : const ui.Color(0xFF141620))
            : (c.isEven ? const ui.Color(0xFF38F4FF) : const ui.Color(0xFFFF3CA8));
        _quadBatch.addQuad(cx1, p1.screenY, cw1 * 0.52, cx2, p2.screenY, cw2 * 0.52, col);
      }
    }

    // Distance atmospheric horizon fog
    if (distIdx > drawDistance * 0.62) {
      final double fogT = math.min(0.75, ((distIdx - drawDistance * 0.62) / (drawDistance * 0.38)) * 0.75);
      _quadBatch.addRect(0, p2.screenY, W, p1.screenY - p2.screenY + 1, pal.fog.withValues(alpha: fogT));
    }
  }

  void _drawTunnelSegment(ui.Canvas canvas, RoadSegment seg, double W, int distIdx) {
    final p1 = seg.p1;
    final p2 = seg.p2;
    if (p2.screenY >= p1.screenY) return;

    final double wallH1 = p1.screenW * 0.92;
    final double wallH2 = p2.screenW * 0.92;
    final double roofY1 = p1.screenY - wallH1;
    final double roofY2 = p2.screenY - wallH2;
    final bool isRib = seg.index % 6 == 0;
    final double alpha = math.min(0.95, seg.tunnel * 0.94);

    _solidPaint.color = (isRib ? const ui.Color(0xFF1E253B) : const ui.Color(0xFF101424)).withValues(alpha: alpha);

    // Left wall
    final leftWall = ui.Path()
      ..moveTo(0, p1.screenY)
      ..lineTo(p1.screenX - p1.screenW * 1.16, p1.screenY)
      ..lineTo(p2.screenX - p2.screenW * 1.16, p2.screenY)
      ..lineTo(0, p2.screenY)
      ..close();
    canvas.drawPath(leftWall, _solidPaint);

    // Right wall
    final rightWall = ui.Path()
      ..moveTo(W, p1.screenY)
      ..lineTo(p1.screenX + p1.screenW * 1.16, p1.screenY)
      ..lineTo(p2.screenX + p2.screenW * 1.16, p2.screenY)
      ..lineTo(W, p2.screenY)
      ..close();
    canvas.drawPath(rightWall, _solidPaint);

    // Ceiling slab
    _solidPaint.color = (isRib ? const ui.Color(0xFF232C46) : const ui.Color(0xFF0D1120)).withValues(alpha: alpha);
    final ceiling = ui.Path()
      ..moveTo(0, math.max(0.0, roofY1))
      ..lineTo(W, math.max(0.0, roofY1))
      ..lineTo(W, math.max(0.0, roofY2))
      ..lineTo(0, math.max(0.0, roofY2))
      ..close();
    canvas.drawPath(ceiling, _solidPaint);

    if (isRib && distIdx < 90 && roofY1 > 0 && roofY1 < seg.clip) {
      final double stripW = math.max(4.0, p1.screenW * 0.55);
      final double stripH = math.max(2.0, (p1.screenW * 0.045).roundToDouble());
      final ui.Color neonCol = (seg.index % 12 == 0 ? const ui.Color(0xFF3EF0FF) : const ui.Color(0xFFFFAE38)).withValues(alpha: alpha);
      _solidPaint.color = neonCol;
      canvas.drawRect(ui.Rect.fromLTWH(p1.screenX - stripW, roofY1, stripW * 2, stripH), _solidPaint);

      _solidPaint.color = const ui.Color(0xFFFF4488).withValues(alpha: alpha);
      canvas.drawRect(ui.Rect.fromLTWH(p1.screenX - p1.screenW * 1.12, p1.screenY - wallH1 * 0.35, math.max(2.0, stripH), stripH), _solidPaint);
      canvas.drawRect(ui.Rect.fromLTWH(p1.screenX + p1.screenW * 1.1, p1.screenY - wallH1 * 0.35, math.max(2.0, stripH), stripH), _solidPaint);
    }
  }

  void _drawRoadArch(ui.Canvas canvas, RoadSegment seg, String label, bool isFinish, double pxUnit) {
    final p = seg.p1;
    if (p.screenW < 12 * pxUnit || p.screenY > seg.clip + 20) return;

    final double archH = (p.screenW * 0.85).roundToDouble();
    final double leftX = (p.screenX - p.screenW * 1.18).roundToDouble();
    final double rightX = (p.screenX + p.screenW * 1.18).roundToDouble();
    final double topY = (p.screenY - archH).roundToDouble();
    final double pillarW = math.max(2.0, (p.screenW * 0.08).roundToDouble());
    final double bannerH = math.max(5.0, (p.screenW * 0.19).roundToDouble());
    if (topY > seg.clip) return;

    _solidPaint.color = const ui.Color(0xFF252C44);
    final double legH = math.min(archH, seg.clip - topY);
    canvas.drawRect(ui.Rect.fromLTWH(leftX - pillarW, topY, pillarW, legH), _solidPaint);
    canvas.drawRect(ui.Rect.fromLTWH(rightX, topY, pillarW, legH), _solidPaint);

    final double spanW = rightX - leftX + pillarW * 2;
    _solidPaint.color = isFinish ? const ui.Color(0xFF141622) : const ui.Color(0xFF141C34);
    canvas.drawRect(ui.Rect.fromLTWH(leftX - pillarW, topY, spanW, bannerH), _solidPaint);

    final double trimH = math.max(1.0, (bannerH * 0.18).roundToDouble());
    _solidPaint.color = isFinish ? const ui.Color(0xFFFFD93B) : const ui.Color(0xFF36F0FF);
    canvas.drawRect(ui.Rect.fromLTWH(leftX - pillarW, topY, spanW, trimH), _solidPaint);
    _solidPaint.color = isFinish ? const ui.Color(0xFFFF3A66) : const ui.Color(0xFFFF3DA6);
    canvas.drawRect(ui.Rect.fromLTWH(leftX - pillarW, topY + bannerH - trimH, spanW, trimH), _solidPaint);

    if (p.screenW > 34 * pxUnit) {
      _drawText(
        canvas,
        label,
        p.screenX,
        topY + bannerH * 0.52,
        fontSize: (bannerH * 0.65).clamp(7.0, 22.0),
        color: const ui.Color(0xFFFFFFFF),
      );
    }
  }

  void _drawRivalMarker(
    ui.Canvas canvas,
    double cx,
    double y,
    ui.Color color,
    int? num,
    int? distMeters,
    double pxUnit,
  ) {
    final String label = distMeters != null
        ? '#${num ?? 1} ${distMeters}m'
        : '#${num ?? 1}';
    final double fontSize = 6.2 * pxUnit;
    final double pillW = (distMeters != null ? 30.0 : 14.0) * pxUnit;
    final double pillH = 8.5 * pxUnit;

    _solidPaint.color = const ui.Color(0xD80A0C16);
    canvas.drawRect(ui.Rect.fromLTWH(cx - pillW * 0.5, y - pillH, pillW, pillH), _solidPaint);
    _solidPaint.color = color;
    canvas.drawRect(ui.Rect.fromLTWH(cx - pillW * 0.5, y - pillH, pillW, 1.5 * pxUnit), _solidPaint);
    // Down pointer tick
    canvas.drawRect(ui.Rect.fromLTWH(cx - 2 * pxUnit, y, 4 * pxUnit, 1.5 * pxUnit), _solidPaint);
    canvas.drawRect(ui.Rect.fromLTWH(cx - 1 * pxUnit, y + 1.5 * pxUnit, 2 * pxUnit, 1.5 * pxUnit), _solidPaint);

    _drawText(
      canvas,
      label,
      cx,
      y - pillH * 0.44,
      fontSize: fontSize,
      color: color,
    );
  }

  void _drawPlayerCar(
    ui.Canvas canvas,
    PixelAtlas atlas,
    GameSimulation sim,
    double W,
    double H,
    double pxUnit,
  ) {
    final bool isRecoveryBlink = sim.invulnTimer > 0 && ((_animTime * 18).floor() % 2 == 0);

    SpriteId spriteId = SpriteId.playerStraight;
    if (sim.isDrifting) {
      spriteId = sim.driftDir < 0 ? SpriteId.playerDriftLeft : SpriteId.playerDriftRight;
    } else if (sim.steerVisual < -0.58) {
      spriteId = SpriteId.playerHardLeft;
    } else if (sim.steerVisual < -0.16) {
      spriteId = SpriteId.playerLeft;
    } else if (sim.steerVisual > 0.58) {
      spriteId = SpriteId.playerHardRight;
    } else if (sim.steerVisual > 0.16) {
      spriteId = SpriteId.playerRight;
    }

    final src = atlas.rects[spriteId]!;
    final double scale = 1.48 * pxUnit;
    final double destW = (src.width * scale).roundToDouble();
    final double destH = (src.height * scale).roundToDouble();

    final bool offRoad = sim.playerX.abs() > 1.04;
    final double speedPct = sim.speed / maxNormalSpeed;
    final double bounceAmp = speedPct > 0.05
        ? (offRoad ? 2.5 : sim.isBoosting ? 1.5 : sim.isDrifting ? 1.2 : 0.8)
        : 0.0;
    final double bounceY = (math.sin(_animTime * (offRoad ? 45 : 28)) * bounceAmp * pxUnit).roundToDouble();

    final double drawX = (W * 0.5 - destW * 0.5 + sim.steerVisual * 4 * pxUnit).roundToDouble();
    final double drawY = (H - destH - 7 * pxUnit + bounceY).roundToDouble();

    // Neon underglow
    _solidPaint.color = sim.isBoosting
        ? const ui.Color(0x5736EEFF)
        : sim.isDrifting
            ? const ui.Color(0x47FFAE38)
            : const ui.Color(0x2EFF2C68);
    canvas.drawRect(
      ui.Rect.fromLTWH(drawX + 8 * pxUnit, drawY + destH - 5 * pxUnit, destW - 16 * pxUnit, 4 * pxUnit),
      _solidPaint,
    );

    final carPaint = ui.Paint()
      ..filterQuality = ui.FilterQuality.none
      ..isAntiAlias = false;
    if (isRecoveryBlink) {
      carPaint.color = const ui.Color(0x73FFFFFF);
    }

    canvas.drawImageRect(
      atlas.image,
      src,
      ui.Rect.fromLTWH(drawX, drawY, destW, destH),
      carPaint,
    );

    // Braking taillight flare
    if (sim.isBraking && sim.phase == GamePhase.playing) {
      _solidPaint.color = const ui.Color(0xBFFF223E);
      canvas.drawRect(ui.Rect.fromLTWH(drawX + 11 * pxUnit, drawY + destH * 0.54, 19 * pxUnit, 6 * pxUnit), _solidPaint);
      canvas.drawRect(ui.Rect.fromLTWH(drawX + destW - 30 * pxUnit, drawY + destH * 0.54, 19 * pxUnit, 6 * pxUnit), _solidPaint);
      _solidPaint.color = const ui.Color(0xFFFFE0E0);
      canvas.drawRect(ui.Rect.fromLTWH(drawX + 15 * pxUnit, drawY + destH * 0.57, 11 * pxUnit, 2 * pxUnit), _solidPaint);
      canvas.drawRect(ui.Rect.fromLTWH(drawX + destW - 26 * pxUnit, drawY + destH * 0.57, 11 * pxUnit, 2 * pxUnit), _solidPaint);
    }

    // Twin pulsing Nitro exhaust flames
    if (sim.isBoosting) {
      final int flicker = (_animTime * 40).floor() % 3;
      final double flameH = (9 + flicker * 4) * pxUnit;
      final double leftEx = drawX + 24 * pxUnit;
      final double rightEx = drawX + destW - 30 * pxUnit;
      final double ey = drawY + destH - 8 * pxUnit;

      for (final ex in [leftEx, rightEx]) {
        _solidPaint.color = const ui.Color(0xFFFF2EA6);
        canvas.drawRect(ui.Rect.fromLTWH(ex - 2 * pxUnit, ey, 8 * pxUnit, flameH), _solidPaint);
        _solidPaint.color = const ui.Color(0xFF38F4FF);
        canvas.drawRect(ui.Rect.fromLTWH(ex, ey, 4 * pxUnit, math.max(4 * pxUnit, flameH - 3 * pxUnit)), _solidPaint);
        _solidPaint.color = const ui.Color(0xFFFFFFFF);
        canvas.drawRect(ui.Rect.fromLTWH(ex + pxUnit, ey, 2 * pxUnit, math.max(2 * pxUnit, flameH - 6 * pxUnit)), _solidPaint);
      }
    }
  }

  void _drawEffects(ui.Canvas canvas, GameSimulation sim, double W, double H, double pxUnit) {
    if (sim.isDrafting && sim.phase == GamePhase.playing) {
      _solidPaint.color = const ui.Color(0x8C48F2FF);
      for (int i = 0; i < 6; i++) {
        final double t = (_animTime * 4.5 + i * 0.17) % 1.0;
        final double side = i.isEven ? -1.0 : 1.0;
        final double sx = W * 0.5 + side * (22 + t * 24) * pxUnit;
        final double sy = H * 0.58 + t * H * 0.34;
        canvas.drawRect(ui.Rect.fromLTWH(sx, sy, 2 * pxUnit, (10 + t * 10) * pxUnit), _solidPaint);
      }
    }

    if (sim.isBoosting) {
      final linePaint = ui.Paint()
        ..color = const ui.Color(0x7A46F4FF)
        ..strokeWidth = 1.2 * pxUnit;
      for (int i = 0; i < 12; i++) {
        final double angle = (i / 12.0) * math.pi * 2 + ((_animTime * 22).floor()) * 0.23;
        final double r1 = (76 + ((i * 19 + (_animTime * 60).floor()) % 24)) * pxUnit;
        final double r2 = 165 * pxUnit;
        canvas.drawLine(
          ui.Offset(W * 0.5 + math.cos(angle) * r1, H * 0.5 + math.sin(angle) * r1),
          ui.Offset(W * 0.5 + math.cos(angle) * r2, H * 0.5 + math.sin(angle) * r2),
          linePaint,
        );
      }
    }

    if (sim.boostFlash > 0) {
      _solidPaint.color = const ui.Color(0xFF50F5FF).withValues(alpha: (sim.boostFlash * 0.55).clamp(0.0, 1.0));
      canvas.drawRect(ui.Rect.fromLTWH(0, 0, W, H), _solidPaint);
    }
  }

  void _drawViewportOverlays(ui.Canvas canvas, GameSimulation sim, double W, double H, double pxUnit) {
    if (sim.phase == GamePhase.playing) {
      final seg = sim.track.segments[sim.getPlayerSegmentIndex()];
      final String zoneName = samplePalette(seg.zone).name;

      // Zone name pill top-left
      _solidPaint.color = const ui.Color(0x9E0A0C18);
      canvas.drawRect(ui.Rect.fromLTWH(6 * pxUnit, 6 * pxUnit, 86 * pxUnit, 13 * pxUnit), _solidPaint);
      _solidPaint.color = const ui.Color(0xFF3EF0FF);
      canvas.drawRect(ui.Rect.fromLTWH(6 * pxUnit, 6 * pxUnit, 2 * pxUnit, 13 * pxUnit), _solidPaint);
      _drawText(
        canvas,
        zoneName,
        11 * pxUnit,
        12.5 * pxUnit,
        fontSize: 7.2 * pxUnit,
        color: const ui.Color(0xFFE8F4FF),
        align: TextAlign.left,
      );

      // Score / Combo pill top-right
      _solidPaint.color = const ui.Color(0x9E0A0C18);
      canvas.drawRect(ui.Rect.fromLTWH(W - 86 * pxUnit, 6 * pxUnit, 80 * pxUnit, 13 * pxUnit), _solidPaint);
      _solidPaint.color = sim.combo > 1 ? const ui.Color(0xFFFF46A6) : const ui.Color(0xFFFFD84C);
      canvas.drawRect(ui.Rect.fromLTWH(W - 8 * pxUnit, 6 * pxUnit, 2 * pxUnit, 13 * pxUnit), _solidPaint);
      final String rightText = sim.combo > 1 ? 'COMBO x${sim.combo}' : _formatInt(sim.score);
      _drawText(
        canvas,
        rightText,
        W - 11 * pxUnit,
        12.5 * pxUnit,
        fontSize: 7.2 * pxUnit,
        color: const ui.Color(0xFFFFFFFF),
        align: TextAlign.right,
      );

      // Center top badge: DRIFT +N2O or DRAFT +N2O
      if (sim.isDrifting) {
        _solidPaint.color = const ui.Color(0xC8140F08);
        canvas.drawRect(ui.Rect.fromLTWH(W * 0.5 - 35 * pxUnit, 6 * pxUnit, 70 * pxUnit, 13 * pxUnit), _solidPaint);
        final ui.Color dCol = sim.driftCharge >= 1.0 ? const ui.Color(0xFF36EEFF) : const ui.Color(0xFFFFB838);
        _solidPaint.color = dCol;
        canvas.drawRect(ui.Rect.fromLTWH(W * 0.5 - 35 * pxUnit, 17 * pxUnit, 70 * pxUnit * sim.driftCharge, 2 * pxUnit), _solidPaint);
        _drawText(canvas, 'DRIFT +N2O', W * 0.5, 12 * pxUnit, fontSize: 7 * pxUnit, color: dCol);
      } else if (sim.isDrafting) {
        _solidPaint.color = const ui.Color(0xBF0A1426);
        canvas.drawRect(ui.Rect.fromLTWH(W * 0.5 - 32 * pxUnit, 6 * pxUnit, 64 * pxUnit, 13 * pxUnit), _solidPaint);
        _drawText(canvas, 'DRAFT +N2O', W * 0.5, 12.5 * pxUnit, fontSize: 7 * pxUnit, color: const ui.Color(0xFF42F5FF));
      }

      // Oncoming hazard warning
      if (sim.oncomingWarningLane != null && ((_animTime * 12).floor() % 2 == 0)) {
        final double warnX = W * 0.24;
        _solidPaint.color = const ui.Color(0xE0FF224A);
        canvas.drawRect(ui.Rect.fromLTWH(warnX - 28 * pxUnit, 24 * pxUnit, 56 * pxUnit, 14 * pxUnit), _solidPaint);
        _drawText(canvas, '! ONCOMING', warnX, 31 * pxUnit, fontSize: 7.5 * pxUnit, color: const ui.Color(0xFFFFFFFF));
      }

      // Rearview Rival Proximity Radar Indicator!
      final rear = sim.closestRearRival;
      if (rear != null) {
        final bool blink = ((_animTime * 8).floor() % 2 == 0) || rear.distanceMeters > 22;
        if (blink) {
          final double rx = (W * 0.5 + rear.laneOffset * W * 0.28).clamp(36 * pxUnit, W - 36 * pxUnit);
          final double ry = H - 14 * pxUnit;
          final double rw = 52 * pxUnit;
          final double rh = 11 * pxUnit;
          _solidPaint.color = const ui.Color(0xD8090C18);
          canvas.drawRect(ui.Rect.fromLTWH(rx - rw * 0.5, ry, rw, rh), _solidPaint);
          _solidPaint.color = rear.color;
          canvas.drawRect(ui.Rect.fromLTWH(rx - rw * 0.5, ry, rw, 1.5 * pxUnit), _solidPaint);
          _drawText(
            canvas,
            '▲ #${rear.rivalNumber} ${rear.distanceMeters}m',
            rx,
            ry + rh * 0.56,
            fontSize: 6.5 * pxUnit,
            color: rear.color,
          );
        }
      }
    }

    // Countdown 3..2..1 banner
    if (sim.phase == GamePhase.countdown) {
      final int val = math.max(1, sim.countdownTimer.ceil());
      final double boxW = 54 * pxUnit;
      final double boxH = 44 * pxUnit;
      final ui.Rect r = ui.Rect.fromLTWH(W * 0.5 - boxW * 0.5, H * 0.34 - boxH * 0.5, boxW, boxH);
      _solidPaint.color = const ui.Color(0xCC0A0C1A);
      canvas.drawRect(r, _solidPaint);
      final ui.Color cCol = val == 1 ? const ui.Color(0xFF4EFF8A) : const ui.Color(0xFFFFD84C);
      final borderPaint = ui.Paint()
        ..color = cCol
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = 2 * pxUnit;
      canvas.drawRect(r, borderPaint);
      _drawText(canvas, '$val', W * 0.5, H * 0.34 + pxUnit, fontSize: 24 * pxUnit, color: cCol);
    }

    // Floating popups
    for (int i = 0; i < sim.popups.length; i++) {
      final pop = sim.popups[i];
      final double alpha = ((pop.life / pop.maxLife) * 2.2).clamp(0.0, 1.0);
      final double py = (H * 0.27 + (pop.yOffset - i * 21) * pxUnit).roundToDouble();
      final double fontSize = 9.5 * pop.scale * pxUnit;
      final double textW = math.max((pop.text.length * 6.2 + 14) * pxUnit, 78 * pxUnit);
      final double boxH = (pop.subtext != null ? 22 : 14) * pxUnit;

      _solidPaint.color = const ui.Color(0xFF080A16).withValues(alpha: 0.82 * alpha);
      canvas.drawRect(ui.Rect.fromLTWH(W * 0.5 - textW * 0.5, py - 7 * pxUnit, textW, boxH), _solidPaint);
      _solidPaint.color = pop.color.withValues(alpha: alpha);
      canvas.drawRect(ui.Rect.fromLTWH(W * 0.5 - textW * 0.5, py - 7 * pxUnit, 2 * pxUnit, boxH), _solidPaint);
      canvas.drawRect(ui.Rect.fromLTWH(W * 0.5 + textW * 0.5 - 2 * pxUnit, py - 7 * pxUnit, 2 * pxUnit, boxH), _solidPaint);

      _drawText(canvas, pop.text, W * 0.5, py, fontSize: fontSize, color: pop.color.withValues(alpha: alpha));
      if (pop.subtext != null) {
        _drawText(
          canvas,
          pop.subtext!,
          W * 0.5,
          py + 10 * pxUnit,
          fontSize: 7 * pxUnit,
          color: const ui.Color(0xFFEDF4FF).withValues(alpha: alpha),
        );
      }
    }
  }

  void _drawText(
    ui.Canvas canvas,
    String text,
    double x,
    double y, {
    required double fontSize,
    required ui.Color color,
    TextAlign align = TextAlign.center,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          color: color,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout();

    final double drawX = switch (align) {
      TextAlign.left => x,
      TextAlign.right => x - tp.width,
      _ => x - tp.width * 0.5,
    };
    tp.paint(canvas, ui.Offset(drawX, y - tp.height * 0.5));
  }

  String _formatInt(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}
