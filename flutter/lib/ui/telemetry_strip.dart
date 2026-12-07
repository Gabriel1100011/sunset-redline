import 'package:flutter/widgets.dart';
import '../game/sunset_redline_game.dart';
import '../game/types.dart';
import 'minimap_painter.dart';

class TelemetryStrip extends StatelessWidget {
  final SunsetRedlineGame game;

  const TelemetryStrip({super.key, required this.game});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // LEFT: Track-Route Mini-Map
          Expanded(
            flex: 105,
            child: _LcdPanel(
              padding: const EdgeInsets.all(3),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: TrackMinimap(sim: game.sim, tick: game.minimapTick),
              ),
            ),
          ),
          const SizedBox(width: 6),

          // CENTER & RIGHT: Speedometer, RPM, Nitro, Time Left, Place/Rank
          Expanded(
            flex: 227,
            child: ValueListenableBuilder<HudSnapshot>(
              valueListenable: game.hudNotifier,
              builder: (context, snap, _) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      flex: 125,
                      child: _SpeedPanel(snap: snap),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      flex: 102,
                      child: _StatusPanel(snap: snap),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LcdPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _LcdPanel({
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: const Color(0xFF0A1019),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFF253247), width: 1.5),
        boxShadow: const [
          BoxShadow(color: Color(0x10FFFFFF), offset: Offset(0, 1)),
        ],
      ),
      child: child,
    );
  }
}

class _SpeedPanel extends StatelessWidget {
  final HudSnapshot snap;
  const _SpeedPanel({required this.snap});

  @override
  Widget build(BuildContext context) {
    final int litCount = (snap.rpmRatio * 10).round().clamp(0, 10);
    final double nitroRatio = (snap.nitro / 100.0).clamp(0.0, 1.0);
    final String nitroText = snap.isBoosting
        ? 'BOOST!'
        : snap.isDrifting
            ? 'DRIFT!'
            : snap.nitroReady
                ? 'N2O RDY'
                : 'NITRO';

    return _LcdPanel(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    snap.speedKmh.toString().padLeft(3, '0'),
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      height: 0.95,
                      letterSpacing: 0.8,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: snap.isBoosting ? const Color(0xFF36EEFF) : const Color(0xFFF4F8FF),
                      shadows: snap.isBoosting
                          ? const [Shadow(color: Color(0xAA36EEFF), blurRadius: 8)]
                          : null,
                    ),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'KM/H',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 7.5,
                      color: Color(0xFF8A97B5),
                      letterSpacing: 0.6,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                    decoration: BoxDecoration(
                      color: const Color(0x24FFB838),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: const Color(0x73FFB838)),
                    ),
                    child: Text(
                      'G${snap.gear}',
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFFFB838),
                        height: 1.0,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          // 10-segment LED tachometer
          SizedBox(
            height: 7,
            child: Row(
              children: List.generate(10, (i) {
                final bool lit = i < litCount;
                final Color segColor = !lit
                    ? const Color(0xFF1A2436)
                    : i >= 8
                        ? const Color(0xFFFF4668)
                        : i >= 6
                            ? const Color(0xFFFFB838)
                            : const Color(0xFF3EF28C);
                return Expanded(
                  child: Container(
                    margin: EdgeInsets.only(right: i == 9 ? 0 : 2),
                    decoration: BoxDecoration(
                      color: segColor,
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
                );
              }),
            ),
          ),

          // Nitro gauge
          Row(
            children: [
              Text(
                nitroText,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 7.5,
                  fontWeight: FontWeight.w800,
                  color: snap.isDrifting ? const Color(0xFFFFB838) : const Color(0xFF36EEFF),
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Container(
                  height: 7,
                  decoration: BoxDecoration(
                    color: const Color(0xFF151E2E),
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(color: const Color(0xFF263954)),
                  ),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: nitroRatio,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        gradient: LinearGradient(
                          colors: snap.isBoosting
                              ? const [Color(0xFFFF3EA5), Color(0xFF36EEFF)]
                              : const [Color(0xFF1EA8FF), Color(0xFF36EEFF)],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  final HudSnapshot snap;
  const _StatusPanel({required this.snap});

  @override
  Widget build(BuildContext context) {
    final bool critical = snap.timeLeft <= 8.0 && snap.phase == GamePhase.playing;
    final String placeLabel = snap.mode == GameMode.race ? 'PLACE' : 'RANK';
    final String placeText = snap.mode == GameMode.race
        ? '${snap.place}/${snap.totalRacers}'
        : '#${snap.place}';
    final bool podium = snap.mode == GameMode.race ? snap.place <= 3 : snap.place <= 10;
    final String subText = snap.mode == GameMode.race
        ? '${(snap.progress * 100).round()}% STAGE'
        : '${snap.distanceKm.toStringAsFixed(1)} KM';

    return _LcdPanel(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                'TIME',
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 7.5,
                  color: Color(0xFF8A97B5),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      snap.timeLeft.clamp(0.0, 99.9).toStringAsFixed(1).padLeft(4, '0'),
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: critical ? const Color(0xFFFF4668) : const Color(0xFFF4F8FF),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                placeLabel,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 7.5,
                  color: Color(0xFF8A97B5),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      placeText,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: podium ? const Color(0xFFFFD84A) : const Color(0xFFFFB838),
                        shadows: podium
                            ? const [Shadow(color: Color(0x73FFD84A), blurRadius: 6)]
                            : null,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(top: 2),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFF1D283B))),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                subText,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 8,
                  color: Color(0xFF36EEFF),
                  letterSpacing: 0.6,
                  height: 1.1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
