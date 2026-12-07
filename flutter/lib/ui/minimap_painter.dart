import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import '../game/simulation.dart';
import '../game/types.dart';

class TrackMinimap extends StatelessWidget {
  final GameSimulation sim;
  final ValueNotifier<int> tick;

  const TrackMinimap({super.key, required this.sim, required this.tick});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _MinimapPainter(sim: sim, tick: tick),
        size: Size.infinite,
      ),
    );
  }
}

class _MinimapPainter extends CustomPainter {
  final GameSimulation sim;
  final Paint _paint = Paint()..isAntiAlias = false;

  _MinimapPainter({required this.sim, required ValueNotifier<int> tick}) : super(repaint: tick);

  @override
  void paint(Canvas canvas, Size size) {
    final double W = size.width;
    final double H = size.height;
    if (W <= 0 || H <= 0) return;

    final track = sim.track;
    final segs = track.segments;
    if (segs.isEmpty) return;

    // Dark LCD radar background
    _paint
      ..style = PaintingStyle.fill
      ..color = const Color(0xFF09101A);
    canvas.drawRect(Offset.zero & size, _paint);

    // Grid lines
    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0x1A30E0FF);
    for (double gx = 16; gx < W; gx += 16) {
      canvas.drawLine(Offset(gx + 0.5, 0), Offset(gx + 0.5, H), _paint);
    }
    for (double gy = 14; gy < H; gy += 14) {
      canvas.drawLine(Offset(0, gy + 0.5), Offset(W, gy + 0.5), _paint);
    }

    final int playerIdx = sim.getPlayerSegmentIndex();
    final int blinkPhase = (DateTime.now().millisecondsSinceEpoch ~/ 150);

    if (sim.mode == GameMode.race) {
      _paintRaceRoute(canvas, playerIdx, W, H, blinkPhase);
    } else {
      _paintEndlessRadar(canvas, playerIdx, W, H);
    }

    // Upcoming turn indicator chevron
    if (sim.phase == GamePhase.playing && sim.upcomingTurn != 0) {
      final bool blink = blinkPhase.isEven;
      final bool sharp = sim.upcomingTurn.abs() == 2;
      final Color col = sharp
          ? (blink ? const Color(0xFFFF406E) : const Color(0xFFFFB838))
          : const Color(0xFF3EF0FF);
      final String arrow = switch (sim.upcomingTurn) {
        -2 => '◄◄',
        -1 => '◄',
        1 => '►',
        _ => '►►',
      };
      _drawLabel(canvas, arrow, Offset(W - 4, 3), col, alignRight: true);
    }
  }

  void _paintRaceRoute(Canvas canvas, int playerIdx, double W, double H, int blinkPhase) {
    final track = sim.track;
    final segs = track.segments;
    final int finishIdx = math.min(segs.length - 1, track.finishSegment);

    const double pad = 9.0;
    final double spanX = math.max(1.0, track.mapMaxX - track.mapMinX);
    final double spanY = math.max(1.0, track.mapMaxY - track.mapMinY);
    final double scale = math.min((W - pad * 2) / spanX, (H - pad * 2) / spanY);
    final double offX = (W - spanX * scale) * 0.5 - track.mapMinX * scale;
    final double offY = (H - spanY * scale) * 0.5 - track.mapMinY * scale;

    Offset toScreen(int idx) {
      final s = segs[idx.clamp(0, finishIdx)];
      return Offset(s.mapX * scale + offX, s.mapY * scale + offY);
    }

    // Full route outline
    final routePath = ui.Path();
    for (int i = 0; i <= finishIdx; i += 6) {
      final pt = toScreen(i);
      if (i == 0) {
        routePath.moveTo(pt.dx, pt.dy);
      } else {
        routePath.lineTo(pt.dx, pt.dy);
      }
    }
    final finishPt = toScreen(finishIdx);
    routePath.lineTo(finishPt.dx, finishPt.dy);

    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = const Color(0x5782AAD7);
    canvas.drawPath(routePath, _paint);

    // Completed trail
    final trailPath = ui.Path();
    final int clampedP = math.min(finishIdx, playerIdx);
    for (int i = 0; i <= clampedP; i += 6) {
      final pt = toScreen(i);
      if (i == 0) {
        trailPath.moveTo(pt.dx, pt.dy);
      } else {
        trailPath.lineTo(pt.dx, pt.dy);
      }
    }
    final playerPt = toScreen(clampedP);
    trailPath.lineTo(playerPt.dx, playerPt.dy);
    _paint
      ..strokeWidth = 2.0
      ..color = const Color(0xFF2AD8FF);
    canvas.drawPath(trailPath, _paint);

    // Checkpoints
    _paint.style = PaintingStyle.fill;
    for (final cp in track.checkpointSegments) {
      final pt = toScreen(cp);
      _paint.color = playerIdx >= cp ? const Color(0xFF4EFF9C) : const Color(0xFFFFBE32);
      canvas.drawRect(Rect.fromCenter(center: pt, width: 4, height: 4), _paint);
    }

    // Finish marker
    _paint.color = const Color(0xFFFFFFFF);
    canvas.drawRect(Rect.fromCenter(center: finishPt, width: 6, height: 6), _paint);
    _paint.color = const Color(0xFFFF3868);
    canvas.drawRect(Rect.fromLTWH(finishPt.dx - 2, finishPt.dy - 2, 2, 2), _paint);
    canvas.drawRect(Rect.fromLTWH(finishPt.dx, finishPt.dy, 2, 2), _paint);

    // Rival blips
    for (final car in sim.cars) {
      if (!car.isRival) continue;
      final int rIdx = (car.z / segmentLength).floor();
      final rPt = toScreen(rIdx);
      _paint.color = car.rivalColor ?? const Color(0xFFFFE048);
      canvas.drawRect(Rect.fromCenter(center: rPt, width: 3, height: 3), _paint);
    }

    // Pulsing player dot
    _paint.color = const Color(0x73FF3A6C);
    canvas.drawRect(Rect.fromCenter(center: playerPt, width: 8, height: 8), _paint);
    _paint.color = blinkPhase.isEven ? const Color(0xFFFFFFFF) : const Color(0xFFFF3A66);
    canvas.drawRect(Rect.fromCenter(center: playerPt, width: 4, height: 4), _paint);
  }

  void _paintEndlessRadar(Canvas canvas, int playerIdx, double W, double H) {
    final segs = sim.track.segments;
    final anchor = segs[playerIdx];

    final double cosH = math.cos(-anchor.mapHeading);
    final double sinH = math.sin(-anchor.mapHeading);
    const double scale = 0.56;
    final double originX = W * 0.5;
    final double originY = H * 0.82;

    Offset projectLocal(int idx) {
      final s = segs[idx.clamp(0, segs.length - 1)];
      final double dx = s.mapX - anchor.mapX;
      final double dy = s.mapY - anchor.mapY;
      final double rx = dx * cosH - dy * sinH;
      final double ry = dx * sinH + dy * cosH;
      return Offset(originX + rx * scale, originY + ry * scale);
    }

    final int lookBack = math.max(0, playerIdx - 22);
    final int lookAhead = math.min(segs.length - 1, playerIdx + 145);

    final roadPath = ui.Path();
    for (int i = lookBack; i <= lookAhead; i += 3) {
      final pt = projectLocal(i);
      if (i == lookBack) {
        roadPath.moveTo(pt.dx, pt.dy);
      } else {
        roadPath.lineTo(pt.dx, pt.dy);
      }
    }

    _paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xB834E8FF);
    canvas.drawPath(roadPath, _paint);

    _paint.style = PaintingStyle.fill;
    for (final cpIdx in sim.track.checkpointSegments) {
      if (cpIdx >= lookBack && cpIdx <= lookAhead) {
        final pt = projectLocal(cpIdx);
        _paint.color = const Color(0xFFFFBE32);
        canvas.drawRect(Rect.fromCenter(center: pt, width: 6, height: 6), _paint);
      }
    }

    for (final car in sim.cars) {
      if (!car.isRival) continue;
      final int rIdx = (car.z / segmentLength).floor();
      if (rIdx >= lookBack && rIdx <= lookAhead) {
        final pt = projectLocal(rIdx);
        _paint.color = car.rivalColor ?? const Color(0xFFFFE048);
        canvas.drawRect(Rect.fromCenter(center: pt, width: 4, height: 4), _paint);
      }
    }

    // Player triangle chevron
    final tri = ui.Path()
      ..moveTo(originX, originY - 5)
      ..lineTo(originX + 4, originY + 3)
      ..lineTo(originX - 4, originY + 3)
      ..close();
    _paint.color = const Color(0xFFFF3866);
    canvas.drawPath(tri, _paint);
    _paint.color = const Color(0xFFFFFFFF);
    canvas.drawRect(Rect.fromLTWH(originX - 1, originY - 2, 2, 2), _paint);

    _drawLabel(canvas, 'INF', Offset(3, H - 10), const Color(0x8C3EF0FF));
  }

  void _drawLabel(Canvas canvas, String text, Offset pos, Color color, {bool alignRight = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 8.5,
          fontWeight: FontWeight.w800,
          color: color,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final double x = alignRight ? pos.dx - tp.width : pos.dx;
    tp.paint(canvas, Offset(x, pos.dy));
  }

  @override
  bool shouldRepaint(covariant _MinimapPainter oldDelegate) => oldDelegate.sim != sim;
}
