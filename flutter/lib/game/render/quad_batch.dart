import 'dart:typed_data';
import 'dart:ui' as ui;

/// Zero-GC pre-allocated GPU vertex batch for road quads, stripes, and sky bands.
/// Uses 2 triangles (6 vertices) per quad in `VertexMode.triangles`.
class QuadBatch {
  final int maxQuads;
  final Float32List _positions;
  final Int32List _colors;
  final ui.Paint _paint = ui.Paint()..isAntiAlias = false;

  int _quadCount = 0;

  QuadBatch({this.maxQuads = 2048})
      : _positions = Float32List(maxQuads * 12),
        _colors = Int32List(maxQuads * 6);

  void reset() {
    _quadCount = 0;
  }

  void addQuad(
    double x1,
    double y1,
    double w1,
    double x2,
    double y2,
    double w2,
    ui.Color color,
  ) {
    if (_quadCount >= maxQuads) return;
    final double lx1 = x1 - w1;
    final double rx1 = x1 + w1;
    final double lx2 = x2 - w2;
    final double rx2 = x2 + w2;

    final int p = _quadCount * 12;
    // Tri 1: (lx1, y1), (lx2, y2), (rx2, y2)
    _positions[p] = lx1;
    _positions[p + 1] = y1;
    _positions[p + 2] = lx2;
    _positions[p + 3] = y2;
    _positions[p + 4] = rx2;
    _positions[p + 5] = y2;
    // Tri 2: (lx1, y1), (rx2, y2), (rx1, y1)
    _positions[p + 6] = lx1;
    _positions[p + 7] = y1;
    _positions[p + 8] = rx2;
    _positions[p + 9] = y2;
    _positions[p + 10] = rx1;
    _positions[p + 11] = y1;

    final int argb = color.toARGB32();
    final int c = _quadCount * 6;
    _colors[c] = argb;
    _colors[c + 1] = argb;
    _colors[c + 2] = argb;
    _colors[c + 3] = argb;
    _colors[c + 4] = argb;
    _colors[c + 5] = argb;

    _quadCount++;
  }

  void addRect(double x, double y, double w, double h, ui.Color color) {
    if (_quadCount >= maxQuads) return;
    final double x2 = x + w;
    final double y2 = y + h;

    final int p = _quadCount * 12;
    _positions[p] = x;
    _positions[p + 1] = y;
    _positions[p + 2] = x;
    _positions[p + 3] = y2;
    _positions[p + 4] = x2;
    _positions[p + 5] = y2;
    _positions[p + 6] = x;
    _positions[p + 7] = y;
    _positions[p + 8] = x2;
    _positions[p + 9] = y2;
    _positions[p + 10] = x2;
    _positions[p + 11] = y;

    final int argb = color.toARGB32();
    final int c = _quadCount * 6;
    _colors[c] = argb;
    _colors[c + 1] = argb;
    _colors[c + 2] = argb;
    _colors[c + 3] = argb;
    _colors[c + 4] = argb;
    _colors[c + 5] = argb;

    _quadCount++;
  }

  void flush(ui.Canvas canvas) {
    if (_quadCount == 0) return;
    final posView = Float32List.sublistView(_positions, 0, _quadCount * 12);
    final colView = Int32List.sublistView(_colors, 0, _quadCount * 6);
    final verts = ui.Vertices.raw(
      ui.VertexMode.triangles,
      posView,
      colors: colView,
    );
    canvas.drawVertices(verts, ui.BlendMode.srcOver, _paint);
    _quadCount = 0;
  }
}

/// Zero-GC pre-allocated GPU sprite batch using `Canvas.drawRawAtlas`.
class AtlasBatch {
  final int maxSprites;
  final Float32List _transforms;
  final Float32List _rects;
  final ui.Paint _pixelPaint = ui.Paint()
    ..filterQuality = ui.FilterQuality.none
    ..isAntiAlias = false;

  int _count = 0;

  AtlasBatch({this.maxSprites = 512})
      : _transforms = Float32List(maxSprites * 4),
        _rects = Float32List(maxSprites * 4);

  void reset() {
    _count = 0;
  }

  void addSprite({
    required ui.Rect srcRect,
    required double destX,
    required double destY,
    required double uniformScale,
    required double visibleSrcHeight,
  }) {
    if (_count >= maxSprites || uniformScale <= 0 || visibleSrcHeight <= 0) return;

    final int i = _count * 4;
    _transforms[i] = uniformScale;
    _transforms[i + 1] = 0.0;
    _transforms[i + 2] = destX;
    _transforms[i + 3] = destY;

    _rects[i] = srcRect.left;
    _rects[i + 1] = srcRect.top;
    _rects[i + 2] = srcRect.right;
    _rects[i + 3] = srcRect.top + visibleSrcHeight;

    _count++;
  }

  void flush(ui.Canvas canvas, ui.Image image) {
    if (_count == 0) return;
    final tView = Float32List.sublistView(_transforms, 0, _count * 4);
    final rView = Float32List.sublistView(_rects, 0, _count * 4);
    canvas.drawRawAtlas(
      image,
      tView,
      rView,
      null,
      null,
      null,
      _pixelPaint,
    );
    _count = 0;
  }
}
