import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import '../types.dart';

class PixelAtlas {
  static const int width = 512;
  static const int height = 256;

  final ui.Image image;
  final Map<SpriteId, ui.Rect> rects;

  const PixelAtlas({required this.image, required this.rects});

  static Future<PixelAtlas> build() async {
    final buf = _PixelBuffer(width, height);
    final rects = <SpriteId, ui.Rect>{};

    void register(SpriteId id, int x, int y, int w, int h, void Function(_SpriteWriter w) draw) {
      draw(_SpriteWriter(buf, x, y, w, h));
      rects[id] = ui.Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble());
    }

    // Row 0: Player widebody supercar frames (54x32)
    register(SpriteId.playerDriftLeft, 2, 2, 54, 32, (s) => _drawPlayerCar(s, -3));
    register(SpriteId.playerHardLeft, 58, 2, 54, 32, (s) => _drawPlayerCar(s, -2));
    register(SpriteId.playerLeft, 114, 2, 54, 32, (s) => _drawPlayerCar(s, -1));
    register(SpriteId.playerStraight, 170, 2, 54, 32, (s) => _drawPlayerCar(s, 0));
    register(SpriteId.playerRight, 226, 2, 54, 32, (s) => _drawPlayerCar(s, 1));
    register(SpriteId.playerHardRight, 282, 2, 54, 32, (s) => _drawPlayerCar(s, 2));
    register(SpriteId.playerDriftRight, 338, 2, 54, 32, (s) => _drawPlayerCar(s, 3));

    // Row 1: Rivals (46x28) + Coastal Rock (36x22)
    register(SpriteId.rivalCyan, 2, 38, 46, 28, (s) => _drawRivalCar(s, 0xFF00C8FF, 0xFF007AA8, 0xFF8CF0FF, 0xFFFFFFFF));
    register(SpriteId.rivalYellow, 50, 38, 46, 28, (s) => _drawRivalCar(s, 0xFFFFD426, 0xFFB88A08, 0xFFFFF494, 0xFF161824));
    register(SpriteId.rivalMagenta, 98, 38, 46, 28, (s) => _drawRivalCar(s, 0xFFFF2E9C, 0xFFA81260, 0xFFFF8ED0, 0xFF3CF0FF));
    register(SpriteId.rivalLime, 146, 38, 46, 28, (s) => _drawRivalCar(s, 0xFF38E664, 0xFF18963A, 0xFF9EFFB4, 0xFF161824));
    register(SpriteId.rivalOrange, 194, 38, 46, 28, (s) => _drawRivalCar(s, 0xFFFF7418, 0xFFB04206, 0xFFFFBA72, 0xFFFFF2D6));
    register(SpriteId.rivalChrome, 242, 38, 46, 28, (s) => _drawRivalCar(s, 0xFFD2DCEB, 0xFF7A88A4, 0xFFFFFFFF, 0xFFFF2E58));
    register(SpriteId.rockCoast, 292, 38, 36, 22, _drawRock);

    // Row 2: Sedans (42x26), Oncoming (42x26), Hatches (38x25)
    register(SpriteId.sedanCyan, 2, 70, 42, 26, (s) => _drawSedan(s, 0xFF3498B8, 0xFF22657C, 0xFF74D6F4));
    register(SpriteId.sedanAmber, 46, 70, 42, 26, (s) => _drawSedan(s, 0xFFCC8234, 0xFF8E551C, 0xFFFFBE68));
    register(SpriteId.sedanWhite, 90, 70, 42, 26, (s) => _drawSedan(s, 0xFFC4CCD8, 0xFF8690A4, 0xFFEEF4FF));
    register(SpriteId.sedanCrimson, 134, 70, 42, 26, (s) => _drawSedan(s, 0xFFA2324C, 0xFF6C1C30, 0xFFDE607C));
    register(SpriteId.oncomingWhite, 178, 70, 42, 26, (s) => _drawOncoming(s, 0xFFD6DEEC, 0xFF949EB4, 0xFFFFFFFF));
    register(SpriteId.oncomingRed, 222, 70, 42, 26, (s) => _drawOncoming(s, 0xFFCF344A, 0xFF8C1C2C, 0xFFFF7086));
    register(SpriteId.hatchTeal, 266, 70, 38, 25, (s) => _drawHatch(s, 0xFF2E9688, 0xFF1D645A, 0xFF6AD4C6));
    register(SpriteId.hatchOrange, 306, 70, 38, 25, (s) => _drawHatch(s, 0xFFD6663A, 0xFF964220, 0xFFFF9E6E));

    // Row 3: Vans (42x34) & Trucks (52x48)
    register(SpriteId.vanSilver, 2, 100, 42, 34, (s) => _drawVan(s, 0xFFA8B2C6, 0xFF727C92, 0xFFDDE5F4, 0xFF3C88D8));
    register(SpriteId.vanBlue, 46, 100, 42, 34, (s) => _drawVan(s, 0xFF3E649C, 0xFF26426E, 0xFF7AA4DE, 0xFFF0C248));
    register(SpriteId.truckWhite, 90, 100, 52, 48, (s) => _drawTruck(s, 0xFFD8DEE8, 0xFF98A2B8, 0xFFD83848));
    register(SpriteId.truckDark, 144, 100, 52, 48, (s) => _drawTruck(s, 0xFF566078, 0xFF384054, 0xFFF2A434));

    // Row 4: Roadside Props & Billboards
    register(SpriteId.palmLeft, 2, 152, 40, 68, (s) => _drawPalm(s, false));
    register(SpriteId.palmRight, 44, 152, 40, 68, (s) => _drawPalm(s, true));
    register(SpriteId.lampLeft, 86, 152, 22, 64, (s) => _drawLamp(s, false));
    register(SpriteId.lampRight, 110, 152, 22, 64, (s) => _drawLamp(s, true));
    register(SpriteId.billboardTurbo, 134, 152, 52, 56, (s) => _drawBillboard(s, 'TURBO', 0xFFFF3488, 0xFF1C0C2E, 0xFF32E8FF));
    register(SpriteId.billboardRedline, 188, 152, 52, 56, (s) => _drawBillboard(s, 'REDLINE', 0xFFFF9C28, 0xFF221018, 0xFFFF3458));
    register(SpriteId.billboardCoast, 242, 152, 52, 56, (s) => _drawBillboard(s, 'COAST 89', 0xFF34E8FF, 0xFF0E1A36, 0xFFFF54A8));
    register(SpriteId.billboardNeon, 296, 152, 52, 56, (s) => _drawBillboard(s, 'APEX GT', 0xFF64FF78, 0xFF0E241C, 0xFFFFE442));
    register(SpriteId.bridgeTower, 350, 152, 36, 76, _drawBridgeTower);
    register(SpriteId.cityPillar, 388, 152, 20, 66, _drawCityPillar);

    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      buf.bytes,
      width,
      height,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    final img = await completer.future;
    return PixelAtlas(image: img, rects: rects);
  }
}

class _PixelBuffer {
  final int width;
  final int height;
  final Uint8List bytes;

  _PixelBuffer(this.width, this.height) : bytes = Uint8List(width * height * 4);

  void fillRect(int x, int y, int w, int h, int argb) {
    final int a = (argb >> 24) & 0xFF;
    final int r = (argb >> 16) & 0xFF;
    final int g = (argb >> 8) & 0xFF;
    final int b = argb & 0xFF;

    final int x0 = x < 0 ? 0 : x;
    final int y0 = y < 0 ? 0 : y;
    final int x1 = (x + w) > width ? width : (x + w);
    final int y1 = (y + h) > height ? height : (y + h);
    if (x0 >= x1 || y0 >= y1) return;

    if (a == 255) {
      for (int py = y0; py < y1; py++) {
        int off = (py * width + x0) * 4;
        for (int px = x0; px < x1; px++) {
          bytes[off] = r;
          bytes[off + 1] = g;
          bytes[off + 2] = b;
          bytes[off + 3] = 255;
          off += 4;
        }
      }
    } else if (a > 0) {
      final double sa = a / 255.0;
      final double inv = 1.0 - sa;
      for (int py = y0; py < y1; py++) {
        int off = (py * width + x0) * 4;
        for (int px = x0; px < x1; px++) {
          final double da = bytes[off + 3] / 255.0;
          final double outA = sa + da * inv;
          if (outA > 0) {
            bytes[off] = ((r * sa + bytes[off] * da * inv) / outA).round().clamp(0, 255);
            bytes[off + 1] = ((g * sa + bytes[off + 1] * da * inv) / outA).round().clamp(0, 255);
            bytes[off + 2] = ((b * sa + bytes[off + 2] * da * inv) / outA).round().clamp(0, 255);
            bytes[off + 3] = (outA * 255.0).round().clamp(0, 255);
          }
          off += 4;
        }
      }
    }
  }
}

class _SpriteWriter {
  final _PixelBuffer buf;
  final int ox;
  final int oy;
  final int w;
  final int h;
  final bool flipX;

  const _SpriteWriter(this.buf, this.ox, this.oy, this.w, this.h, {this.flipX = false});

  void rect(num x, num y, num rw, num rh, int argb) {
    final int ix = x.round();
    final int iy = y.round();
    final int iw = rw.round();
    final int ih = rh.round();
    if (iw <= 0 || ih <= 0) return;
    final int clampedX = ix < 0 ? 0 : ix;
    final int clampedY = iy < 0 ? 0 : iy;
    final int right = (ix + iw) > w ? w : (ix + iw);
    final int bottom = (iy + ih) > h ? h : (iy + ih);
    final int cw = right - clampedX;
    final int ch = bottom - clampedY;
    if (cw <= 0 || ch <= 0) return;

    final int drawX = flipX ? (ox + w - clampedX - cw) : (ox + clampedX);
    buf.fillRect(drawX, oy + clampedY, cw, ch, argb);
  }
}

void _drawPlayerCar(_SpriteWriter s, int steer) {
  final bool isDrift = steer.abs() == 3;
  final double clampedSteer = steer.clamp(-2, 2).toDouble();
  final double shift = clampedSteer * 1.5 + (isDrift ? steer.sign * 1.1 : 0.0);
  final double roofShift = clampedSteer * 2.2 + (isDrift ? steer.sign * 1.6 : 0.0);

  // Ground shadow
  s.rect(4, 27, 46, 4, 0xAD060410);
  s.rect(2, 28, 50, 2, 0x73060410);

  // Rear tires
  final int leftTireX = 5 + (steer < 0 ? 1 : 0);
  final int rightTireX = 40 + (steer > 0 ? -1 : 0);
  s.rect(leftTireX, 20, 9, 9, 0xFF12131C);
  s.rect(leftTireX + 1, 21, 7, 7, 0xFF1D2030);
  s.rect(leftTireX + 2, 23, 3, 2, isDrift ? 0xFFFF9C38 : 0xFF343952);

  s.rect(rightTireX, 20, 9, 9, 0xFF12131C);
  s.rect(rightTireX + 1, 21, 7, 7, 0xFF1D2030);
  s.rect(rightTireX + 4, 23, 3, 2, isDrift ? 0xFFFF9C38 : 0xFF343952);

  // Front tire peek on turn / drift
  if (steer <= -1) {
    s.rect(isDrift ? 2 : 3, 17, isDrift ? 5 : 4, 7, 0xFF141520);
  } else if (steer >= 1) {
    s.rect(isDrift ? 47 : 47, 17, isDrift ? 5 : 4, 7, 0xFF141520);
  }

  // Lower diffuser & quad exhaust
  s.rect(12, 23, 30, 5, 0xFF191A26);
  s.rect(14, 24, 26, 3, 0xFF25283A);
  s.rect(15, 25, 3, 2, 0xFF9BA6C8);
  s.rect(19, 25, 3, 2, 0xFF9BA6C8);
  s.rect(32, 25, 3, 2, 0xFF9BA6C8);
  s.rect(36, 25, 3, 2, 0xFF9BA6C8);
  s.rect(16, 25, 1, 1, 0xFF31374D);
  s.rect(37, 25, 1, 1, 0xFF31374D);

  // Main widebody fenders
  s.rect(5 + shift * 0.4, 15, 44, 9, 0xFFA81434);
  s.rect(6 + shift * 0.4, 14, 42, 9, 0xFFDC1F43);
  s.rect(8 + shift * 0.4, 13, 38, 4, 0xFFFF3B5C);
  s.rect(6 + shift * 0.5, 17, 4, 4, 0xFF4E0A1D);
  s.rect(44 + shift * 0.5, 17, 4, 4, 0xFF4E0A1D);

  // Upper cabin & fastback roof
  final double cabX = 12 + roofShift * 0.7;
  s.rect(cabX - 2, 10, 34, 5, 0xFFC8193B);
  s.rect(cabX, 6, 30, 5, 0xFFEF2D50);
  s.rect(cabX + 2, 5, 26, 2, 0xFFFF6E82);

  // Side mirrors
  s.rect(cabX - 4, 10, 3, 2, 0xFFDC1F43);
  s.rect(cabX + 31, 10, 3, 2, 0xFFDC1F43);

  // Rear louvered window
  final double winX = 14 + roofShift * 0.85;
  s.rect(winX, 7, 26, 6, 0xFF14172B);
  s.rect(winX + 2, 8, 22, 1, 0xFF36447A);
  s.rect(winX + 1, 10, 24, 1, 0xFF2B3663);
  s.rect(winX + 1, 12, 24, 1, 0xFF222B50);
  s.rect(winX + 4, 7, 6, 2, 0xFFFF9878);
  s.rect(winX + 16, 8, 4, 1, 0xFF68D8FF);

  // Full-width taillight grille
  s.rect(8 + shift * 0.4, 17, 38, 5, 0xFF260814);
  s.rect(9 + shift * 0.4, 18, 12, 3, 0xFFFF2644);
  s.rect(10 + shift * 0.4, 19, 10, 1, 0xFFFF9E9E);
  s.rect(33 + shift * 0.4, 18, 12, 3, 0xFFFF2644);
  s.rect(34 + shift * 0.4, 19, 10, 1, 0xFFFF9E9E);
  s.rect(9 + shift * 0.4, 18, 3, 2, 0xFFFFAA28);
  s.rect(42 + shift * 0.4, 18, 3, 2, 0xFFFFAA28);
  s.rect(23 + shift * 0.4, 18, 8, 4, 0xFFE8EEF8);
  s.rect(24 + shift * 0.4, 19, 6, 2, 0xFF243058);

  // GT rear wing
  final double wingX = 6 + roofShift * 0.5;
  s.rect(wingX + 4, 12, 3, 3, 0xFF700C24);
  s.rect(wingX + 35, 12, 3, 3, 0xFF700C24);
  s.rect(wingX, 11, 42, 2, 0xFF9C102E);
  s.rect(wingX + 1, 10, 40, 2, isDrift ? 0xFFFF889E : 0xFFFF4D6D);
  s.rect(wingX, 10, 2, 4, 0xFF5A091C);
  s.rect(wingX + 40, 10, 2, 4, 0xFF5A091C);
}

void _drawRivalCar(_SpriteWriter s, int main, int dark, int light, int accent) {
  s.rect(4, 24, 38, 3, 0xA6060410);
  s.rect(5, 18, 7, 8, 0xFF12131C);
  s.rect(34, 18, 7, 8, 0xFF12131C);
  s.rect(11, 21, 24, 4, 0xFF1B1D2B);
  s.rect(14, 22, 3, 2, 0xFF9BA6C8);
  s.rect(29, 22, 3, 2, 0xFF9BA6C8);

  s.rect(4, 13, 38, 9, dark);
  s.rect(5, 12, 36, 8, main);
  s.rect(7, 11, 32, 3, light);

  s.rect(10, 5, 26, 7, main);
  s.rect(12, 4, 22, 2, light);
  s.rect(21, 4, 4, 18, accent);

  s.rect(12, 6, 22, 5, 0xFF151C36);
  s.rect(14, 7, 8, 2, 0xFF4F6EA8);

  s.rect(6, 15, 34, 4, 0xFF1E0A18);
  s.rect(7, 16, 10, 2, 0xFFFF2C4E);
  s.rect(29, 16, 10, 2, 0xFFFF2C4E);
  s.rect(8, 16, 6, 1, 0xFFFFA8B4);
  s.rect(32, 16, 6, 1, 0xFFFFA8B4);

  s.rect(5, 10, 36, 2, dark);
  s.rect(6, 9, 34, 1, light);
}

void _drawSedan(_SpriteWriter s, int main, int dark, int light) {
  s.rect(4, 22, 34, 3, 0x94060410);
  s.rect(6, 17, 6, 7, 0xFF12131C);
  s.rect(30, 17, 6, 7, 0xFF12131C);
  s.rect(4, 18, 34, 3, 0xFF252838);
  s.rect(5, 19, 32, 1, 0xFF3D435C);

  s.rect(4, 12, 34, 7, dark);
  s.rect(5, 11, 32, 6, main);
  s.rect(6, 11, 30, 2, light);

  s.rect(9, 4, 24, 7, main);
  s.rect(11, 3, 20, 2, light);
  s.rect(11, 5, 20, 5, 0xFF19223C);
  s.rect(13, 6, 7, 2, 0xFF4A6094);

  s.rect(6, 13, 8, 3, 0xFFFF243C);
  s.rect(7, 14, 5, 1, 0xFFFF988C);
  s.rect(28, 13, 8, 3, 0xFFFF243C);
  s.rect(30, 14, 5, 1, 0xFFFF988C);
  s.rect(18, 14, 6, 3, 0xFFDCE4F2);
}

void _drawHatch(_SpriteWriter s, int main, int dark, int light) {
  s.rect(4, 21, 30, 3, 0x94060410);
  s.rect(5, 16, 6, 7, 0xFF12131C);
  s.rect(27, 16, 6, 7, 0xFF12131C);
  s.rect(4, 17, 30, 3, 0xFF262A3B);
  s.rect(4, 10, 30, 8, dark);
  s.rect(5, 9, 28, 7, main);
  s.rect(7, 3, 24, 7, main);
  s.rect(9, 2, 20, 2, light);
  s.rect(9, 4, 20, 6, 0xFF172038);
  s.rect(11, 5, 6, 2, 0xFF4F6AA4);
  s.rect(5, 12, 7, 3, 0xFFFF2640);
  s.rect(26, 12, 7, 3, 0xFFFF2640);
  s.rect(16, 13, 6, 3, 0xFFDCE4F2);
}

void _drawVan(_SpriteWriter s, int main, int dark, int light, int stripe) {
  s.rect(4, 30, 34, 3, 0x9E060410);
  s.rect(5, 24, 7, 8, 0xFF12131C);
  s.rect(30, 24, 7, 8, 0xFF12131C);
  s.rect(4, 25, 34, 3, 0xFF2A2E40);
  s.rect(4, 5, 34, 21, dark);
  s.rect(5, 4, 32, 20, main);
  s.rect(7, 3, 28, 2, light);
  s.rect(5, 17, 32, 2, stripe);
  s.rect(8, 7, 11, 7, 0xFF18213A);
  s.rect(23, 7, 11, 7, 0xFF18213A);
  s.rect(9, 8, 4, 2, 0xFF4E6AA0);
  s.rect(24, 8, 4, 2, 0xFF4E6AA0);
  s.rect(20, 5, 2, 20, dark);
  s.rect(5, 18, 4, 6, 0xFFFF2A40);
  s.rect(33, 18, 4, 6, 0xFFFF2A40);
  s.rect(6, 19, 2, 2, 0xFFFFAE42);
  s.rect(34, 19, 2, 2, 0xFFFFAE42);
}

void _drawTruck(_SpriteWriter s, int boxMain, int boxShade, int stripe) {
  s.rect(3, 44, 46, 4, 0xB8060410);
  s.rect(5, 35, 10, 11, 0xFF11121A);
  s.rect(37, 35, 10, 11, 0xFF11121A);
  s.rect(10, 37, 2, 7, 0xFF222638);
  s.rect(40, 37, 2, 7, 0xFF222638);

  s.rect(8, 35, 36, 6, 0xFF1A1D2A);
  for (int x = 10; x < 42; x += 6) {
    s.rect(x, 39, 3, 2, 0xFFFF3048);
    s.rect(x + 3, 39, 3, 2, 0xFFF0F4FF);
  }

  s.rect(4, 4, 44, 32, boxShade);
  s.rect(6, 5, 40, 29, boxMain);
  s.rect(5, 3, 42, 2, 0xFFEEF2FF);
  s.rect(20, 4, 2, 2, 0xFFFFAA22);
  s.rect(25, 4, 2, 2, 0xFFFFAA22);
  s.rect(30, 4, 2, 2, 0xFFFFAA22);

  s.rect(10, 9, 32, 23, boxShade);
  for (int y = 10; y < 31; y += 3) {
    s.rect(11, y, 30, 2, boxMain);
  }
  s.rect(6, 22, 40, 4, stripe);

  s.rect(6, 33, 6, 3, 0xFFFF263C);
  s.rect(40, 33, 6, 3, 0xFFFF263C);
  s.rect(7, 34, 4, 1, 0xFFFF9988);
  s.rect(41, 34, 4, 1, 0xFFFF9988);
}

void _drawOncoming(_SpriteWriter s, int main, int dark, int light) {
  s.rect(4, 22, 34, 3, 0x9E060410);
  s.rect(6, 17, 6, 7, 0xFF12131C);
  s.rect(30, 17, 6, 7, 0xFF12131C);
  s.rect(4, 17, 34, 4, 0xFF202434);
  s.rect(13, 14, 16, 4, 0xFF10131E);
  s.rect(14, 15, 14, 1, 0xFF4C5878);

  s.rect(4, 11, 34, 7, dark);
  s.rect(5, 10, 32, 6, main);
  s.rect(7, 10, 28, 2, light);

  s.rect(9, 3, 24, 8, main);
  s.rect(11, 4, 20, 6, 0xFF14203C);
  s.rect(13, 5, 8, 2, 0xFF6ED8FF);

  s.rect(5, 12, 8, 4, 0xFFFFF8C4);
  s.rect(6, 13, 6, 2, 0xFFFFFFFF);
  s.rect(29, 12, 8, 4, 0xFFFFF8C4);
  s.rect(30, 13, 6, 2, 0xFFFFFFFF);
  s.rect(3, 11, 12, 6, 0x47FFF8B4);
  s.rect(27, 11, 12, 6, 0x47FFF8B4);
}

void _drawPalm(_SpriteWriter raw, bool flip) {
  final s = flip ? _SpriteWriter(raw.buf, raw.ox, raw.oy, raw.w, raw.h, flipX: true) : raw;

  for (int i = 0; i < 44; i++) {
    final double t = i / 44.0;
    final double x = 18 - math.sin(t * 1.45) * 6;
    final int y = 66 - i;
    final int thickness = math.max(3, (6 - t * 2.6).round());
    s.rect(x, y, thickness, 2, i % 4 < 2 ? 0xFF20102D : 0xFF351844);
    s.rect(x + thickness - 1, y, 1, 2, 0xFF7D2E68);
  }

  const cx = 13.0;
  const cy = 22.0;
  const fronds = [
    [-12.0, -2.0, -10.0],
    [-11.0, -9.0, -4.0],
    [-4.0, -15.0, 2.0],
    [6.0, -15.0, 6.0],
    [16.0, -9.0, 10.0],
    [20.0, -1.0, 12.0],
    [14.0, 7.0, 11.0],
    [-8.0, 6.0, -6.0],
  ];
  for (final f in fronds) {
    for (int step = 0; step <= 10; step++) {
      final double u = step / 10.0;
      final double fx = cx + f[0] * u;
      final double fy = cy + f[1] * u + f[2] * u * u * 0.45;
      final int fw = math.max(2, (5 - u * 3).round());
      s.rect(fx, fy, fw, 3, 0xFF170B26);
      if (step > 2 && step < 8) {
        s.rect(fx, fy, fw, 1, 0xFF582058);
      }
    }
  }
  s.rect(cx - 2, cy - 2, 6, 5, 0xFF120820);
}

void _drawLamp(_SpriteWriter raw, bool flip) {
  final s = flip ? _SpriteWriter(raw.buf, raw.ox, raw.oy, raw.w, raw.h, flipX: true) : raw;
  s.rect(2, 6, 3, 58, 0xFF262B42);
  s.rect(4, 6, 1, 58, 0xFF4A547A);
  s.rect(1, 58, 5, 6, 0xFF1A1E30);
  s.rect(3, 5, 16, 2, 0xFF353C5C);
  s.rect(3, 7, 4, 3, 0xFF262B42);
  s.rect(12, 6, 8, 3, 0xFFFFE29A);
  s.rect(14, 8, 5, 2, 0xFFFFFFFF);
  s.rect(9, 4, 13, 10, 0x38FFC45C);
}

// Crisp 4x6 pixel bitmap font for neon billboards
const Map<String, List<int>> _font4x6 = {
  'T': [0xF, 0x4, 0x4, 0x4, 0x4, 0x0],
  'U': [0x9, 0x9, 0x9, 0x9, 0x6, 0x0],
  'R': [0xE, 0x9, 0xE, 0xA, 0x9, 0x0],
  'B': [0xE, 0x9, 0xE, 0x9, 0xE, 0x0],
  'O': [0x6, 0x9, 0x9, 0x9, 0x6, 0x0],
  'E': [0xF, 0x8, 0xE, 0x8, 0xF, 0x0],
  'D': [0xE, 0x9, 0x9, 0x9, 0xE, 0x0],
  'L': [0x8, 0x8, 0x8, 0x8, 0xF, 0x0],
  'I': [0xE, 0x4, 0x4, 0x4, 0xE, 0x0],
  'N': [0x9, 0xD, 0xB, 0x9, 0x9, 0x0],
  'C': [0x7, 0x8, 0x8, 0x8, 0x7, 0x0],
  'A': [0x6, 0x9, 0xF, 0x9, 0x9, 0x0],
  'S': [0x7, 0x8, 0x6, 0x1, 0xE, 0x0],
  'P': [0xE, 0x9, 0xE, 0x8, 0x8, 0x0],
  'X': [0x9, 0x9, 0x6, 0x9, 0x9, 0x0],
  'G': [0x7, 0x8, 0xB, 0x9, 0x7, 0x0],
  '8': [0x6, 0x9, 0x6, 0x9, 0x6, 0x0],
  '9': [0x6, 0x9, 0x7, 0x1, 0x6, 0x0],
  ' ': [0x0, 0x0, 0x0, 0x0, 0x0, 0x0],
};

void _drawBillboard(_SpriteWriter s, String label, int borderColor, int fillBg, int accent) {
  s.rect(10, 28, 4, 28, 0xFF202438);
  s.rect(38, 28, 4, 28, 0xFF202438);
  s.rect(12, 28, 1, 28, 0xFF424B70);
  s.rect(40, 28, 1, 28, 0xFF424B70);

  s.rect(1, 3, 50, 27, 0x73000000);
  s.rect(2, 4, 48, 25, borderColor);
  s.rect(4, 6, 44, 21, fillBg);
  s.rect(4, 22, 44, 3, accent);
  s.rect(4, 8, 44, 1, 0x38FFFFFF);

  final int totalW = label.length * 5 - 1;
  int cx = ((52 - totalW) / 2).round();
  const int cy = 12;
  for (int i = 0; i < label.length; i++) {
    final glyph = _font4x6[label[i]] ?? _font4x6[' ']!;
    for (int row = 0; row < 5; row++) {
      final int bits = glyph[row];
      for (int col = 0; col < 4; col++) {
        if ((bits & (1 << (3 - col))) != 0) {
          s.rect(cx + col, cy + row, 1, 1, 0xFFFFFFFF);
        }
      }
    }
    cx += 5;
  }
}

void _drawBridgeTower(_SpriteWriter s) {
  s.rect(5, 6, 6, 70, 0xFF2A324D);
  s.rect(25, 6, 6, 70, 0xFF2A324D);
  s.rect(9, 6, 2, 70, 0xFF505E8A);
  s.rect(29, 6, 2, 70, 0xFF505E8A);

  for (final y in [12, 28, 46, 62]) {
    s.rect(8, y, 20, 4, 0xFF364062);
    s.rect(8, y, 20, 1, 0xFF687AB0);
  }
  s.rect(6, 2, 4, 4, 0xFFFF2442);
  s.rect(26, 2, 4, 4, 0xFFFF2442);
  s.rect(4, 0, 8, 8, 0x52FF2442);
  s.rect(24, 0, 8, 8, 0x52FF2442);
}

void _drawRock(_SpriteWriter s) {
  s.rect(4, 12, 28, 10, 0xFF281636);
  s.rect(8, 6, 20, 10, 0xFF3A1F4C);
  s.rect(12, 3, 12, 6, 0xFF562D68);
  s.rect(13, 3, 10, 2, 0xFF92447A);
}

void _drawCityPillar(_SpriteWriter s) {
  s.rect(3, 2, 14, 64, 0xFF181C30);
  s.rect(5, 4, 10, 60, 0xFF232944);
  s.rect(9, 6, 2, 52, 0xFF32E8FF);
  s.rect(7, 6, 6, 52, 0x3332E8FF);
  s.rect(2, 2, 16, 4, 0xFFFF3C9E);
}
