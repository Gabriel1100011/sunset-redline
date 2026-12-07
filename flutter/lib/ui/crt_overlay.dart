import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';

class CrtOverlay extends StatefulWidget {
  final bool enabled;

  const CrtOverlay({super.key, required this.enabled});

  @override
  State<CrtOverlay> createState() => _CrtOverlayState();
}

class _CrtOverlayState extends State<CrtOverlay> {
  ui.FragmentProgram? _program;

  @override
  void initState() {
    super.initState();
    _loadShader();
  }

  Future<void> _loadShader() async {
    try {
      final prog = await ui.FragmentProgram.fromAsset('shaders/crt.frag');
      if (mounted) {
        setState(() => _program = prog);
      }
    } catch (_) {
      // Fallback to pure Canvas scanlines if runtime shader isn't available
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return const SizedBox.shrink();
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _CrtPainter(program: _program),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _CrtPainter extends CustomPainter {
  final ui.FragmentProgram? program;

  _CrtPainter({this.program});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final prog = program;
    if (prog != null) {
      try {
        final shader = prog.fragmentShader();
        shader.setFloat(0, size.width);
        shader.setFloat(1, size.height);
        final paint = Paint()..shader = shader;
        canvas.drawRect(Offset.zero & size, paint);
        return;
      } catch (_) {
        // Fallback below
      }
    }

    // Pure Canvas scanline + vignette fallback
    final scanPaint = Paint()..color = const Color(0x28000000);
    for (double y = 0; y < size.height; y += 3.0) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1.0), scanPaint);
    }

    final vigPaint = Paint()
      ..shader = ui.Gradient.radial(
        Offset(size.width * 0.5, size.height * 0.5),
        size.longestSide * 0.68,
        [const Color(0x00000000), const Color(0x55000000)],
      );
    canvas.drawRect(Offset.zero & size, vigPaint);
  }

  @override
  bool shouldRepaint(covariant _CrtPainter oldDelegate) => oldDelegate.program != program;
}
