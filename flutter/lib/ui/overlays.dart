import 'package:flutter/widgets.dart';
import '../game/sunset_redline_game.dart';
import '../game/types.dart';

String _formatTimeMs(int ms) {
  final double totalSec = ms / 1000.0;
  final int mins = totalSec ~/ 60;
  final int secs = (totalSec % 60).floor();
  final int tenths = (ms % 1000) ~/ 100;
  return '$mins:${secs.toString().padLeft(2, '0')}.$tenths';
}

String _ordinal(int n) {
  if (n == 1) return '1ST';
  if (n == 2) return '2ND';
  if (n == 3) return '3RD';
  return '${n}TH';
}

String _formatScore(int n) {
  final s = n.toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}

class TitleOverlay extends StatelessWidget {
  final SunsetRedlineGame game;

  const TitleOverlay({super.key, required this.game});

  @override
  Widget build(BuildContext context) {
    final scores = game.sim.highScores;
    final String raceBest = scores.bestRacePlace != null
        ? '${_ordinal(scores.bestRacePlace!)}${scores.bestRaceTimeMs != null ? ' • ${_formatTimeMs(scores.bestRaceTimeMs!)}' : ''}'
        : 'NO RUN YET';
    final String endlessBest = scores.bestEndlessDistanceKm > 0
        ? '${scores.bestEndlessDistanceKm.toStringAsFixed(1)} KM • #${scores.bestEndlessRank}'
        : 'NO RUN YET';

    return _OverlayScrim(
      child: _ModalBox(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'COASTAL NIGHT EXPRESSWAY',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 9,
                letterSpacing: 1.5,
                color: Color(0xFF36EEFF),
              ),
            ),
            const SizedBox(height: 2),
            const Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'SUNSET\n',
                    style: TextStyle(color: Color(0xFFFFF3D6)),
                  ),
                  TextSpan(
                    text: 'REDLINE',
                    style: TextStyle(color: Color(0xFFFFB838)),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 25,
                fontWeight: FontWeight.w900,
                height: 0.96,
                letterSpacing: 1.8,
                shadows: [
                  Shadow(color: Color(0xFFB81D48), offset: Offset(0, 2)),
                  Shadow(color: Color(0x73FF446C), blurRadius: 12),
                ],
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Weave traffic • Drift curves • Draft for Nitro',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 9,
                color: Color(0xFFB4C2DE),
                letterSpacing: 0.2,
              ),
            ),
            const SizedBox(height: 9),
            _ArcadeButton(
              variant: _BtnVariant.primary,
              label: 'RACE MODE',
              note: '12 Racers • 4 Zones • Checkpoints',
              onTap: () => game.startMode(GameMode.race),
            ),
            const SizedBox(height: 6),
            _ArcadeButton(
              variant: _BtnVariant.secondary,
              label: 'ENDLESS HIGHWAY',
              note: 'Infinite Traffic • Climb Ranks',
              onTap: () => game.startMode(GameMode.endless),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.only(top: 7),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0xFF28324A))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _RecordItem(label: 'BEST RACE', value: raceBest),
                  ),
                  Expanded(
                    child: _RecordItem(label: 'BEST ENDLESS', value: endlessBest),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PauseOverlay extends StatelessWidget {
  final SunsetRedlineGame game;

  const PauseOverlay({super.key, required this.game});

  @override
  Widget build(BuildContext context) {
    return _OverlayScrim(
      child: _ModalBox(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'PAUSED',
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 18,
                fontWeight: FontWeight.w900,
                letterSpacing: 2.6,
                color: Color(0xFFEDF3FF),
              ),
            ),
            const SizedBox(height: 10),
            _ArcadeButton(
              variant: _BtnVariant.primary,
              label: 'RESUME',
              onTap: game.togglePause,
            ),
            const SizedBox(height: 7),
            _ArcadeButton(
              variant: _BtnVariant.secondary,
              label: 'RESTART',
              onTap: () => game.startMode(game.sim.mode),
            ),
            const SizedBox(height: 7),
            _ArcadeButton(
              variant: _BtnVariant.ghost,
              label: 'TITLE MENU',
              onTap: game.returnToTitle,
            ),
          ],
        ),
      ),
    );
  }
}

class ResultOverlay extends StatelessWidget {
  final SunsetRedlineGame game;

  const ResultOverlay({super.key, required this.game});

  @override
  Widget build(BuildContext context) {
    final snap = game.sim.getHudSnapshot();
    final bool finished = snap.phase == GamePhase.finished;
    final bool won = snap.place == 1;
    final bool podium = snap.place <= 3;

    final String title;
    final Color titleColor;
    final String sub;
    final String stat1Lbl;
    final String stat1Val;
    final String stat2Lbl;
    final String stat2Val;

    if (finished) {
      title = won
          ? '1ST PLACE VICTORY!'
          : podium
              ? '${_ordinal(snap.place)} PLACE PODIUM!'
              : 'FINISHED ${_ordinal(snap.place)}';
      titleColor = won
          ? const Color(0xFFFFD84A)
          : podium
              ? const Color(0xFF36EEFF)
              : const Color(0xFFFFB838);
      sub = won
          ? 'KING OF THE MIDNIGHT EXPRESSWAY'
          : podium
              ? 'GREAT WEAVING — GO FOR 1ST!'
              : 'DRIFT & NEAR-MISS FOR MORE NITRO!';
      stat1Lbl = 'FINISH TIME';
      stat1Val = _formatTimeMs(snap.finishTimeMs);
      stat2Lbl = 'FINAL PLACE';
      stat2Val = '${snap.place} / ${snap.totalRacers}';
    } else {
      title = 'TIME OVER';
      titleColor = const Color(0xFFFF4668);
      sub = snap.mode == GameMode.endless
          ? 'ENDLESS RUN • ${snap.overtakes} RIVALS PASSED'
          : 'REACH CHECKPOINTS FASTER TO EXTEND TIME';
      stat1Lbl = 'DISTANCE';
      stat1Val = '${snap.distanceKm.toStringAsFixed(2)} KM';
      stat2Lbl = snap.mode == GameMode.endless ? 'BEST RANK' : 'REACHED';
      stat2Val = snap.mode == GameMode.endless
          ? '#${snap.place}'
          : '${(snap.progress * 100).round()}%';
    }

    final GameMode otherMode = snap.mode == GameMode.race ? GameMode.endless : GameMode.race;

    return _OverlayScrim(
      child: _ModalBox(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (snap.newRecord)
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0x29FFD84A),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: const Color(0xFFFFD84A)),
                ),
                child: const Text(
                  '★ NEW PERSONAL BEST ★',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: Color(0xFFFFD84A),
                  ),
                ),
              ),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
                color: titleColor,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              sub,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 8.5,
                color: Color(0xFFAAB8D6),
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _StatCell(label: stat1Lbl, value: stat1Val)),
                const SizedBox(width: 6),
                Expanded(child: _StatCell(label: stat2Lbl, value: stat2Val)),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: _StatCell(label: 'SCORE', value: _formatScore(snap.score))),
                const SizedBox(width: 6),
                Expanded(child: _StatCell(label: 'NEAR MISSES', value: '${snap.nearMisses}')),
              ],
            ),
            const SizedBox(height: 9),
            _ArcadeButton(
              variant: _BtnVariant.primary,
              label: 'RACE AGAIN',
              onTap: () => game.startMode(snap.mode),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _ArcadeButton(
                    variant: _BtnVariant.secondary,
                    label: otherMode == GameMode.endless ? 'TRY ENDLESS' : 'TRY RACE',
                    onTap: () => game.startMode(otherMode),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _ArcadeButton(
                    variant: _BtnVariant.ghost,
                    label: 'TITLE',
                    onTap: game.returnToTitle,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OverlayScrim extends StatelessWidget {
  final Widget child;
  const _OverlayScrim({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xB8080A14),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(10),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320, minWidth: 260),
          child: child,
        ),
      ),
    );
  }
}

class _ModalBox extends StatelessWidget {
  final Widget child;
  const _ModalBox({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xF00E111D),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF35415E), width: 2),
        boxShadow: const [BoxShadow(color: Color(0xA6000000), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: child,
    );
  }
}

enum _BtnVariant { primary, secondary, ghost }

class _ArcadeButton extends StatefulWidget {
  final _BtnVariant variant;
  final String label;
  final String? note;
  final VoidCallback onTap;

  const _ArcadeButton({
    required this.variant,
    required this.label,
    required this.onTap,
    this.note,
  });

  @override
  State<_ArcadeButton> createState() => _ArcadeButtonState();
}

class _ArcadeButtonState extends State<_ArcadeButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final (top, bot, border, shadow, fg) = switch (widget.variant) {
      _BtnVariant.primary => (
          const Color(0xFFFF5072),
          const Color(0xFFD41C44),
          const Color(0xFFFF94A8),
          const Color(0xFF7B0D26),
          const Color(0xFFFFFFFF),
        ),
      _BtnVariant.secondary => (
          const Color(0xFF1D3557),
          const Color(0xFF13233B),
          const Color(0xFF36EEFF),
          const Color(0xFF0A1526),
          const Color(0xFFE6FBFF),
        ),
      _BtnVariant.ghost => (
          const Color(0xFF1A1F2E),
          const Color(0xFF1A1F2E),
          const Color(0xFF3D4866),
          const Color(0xFF0E111A),
          const Color(0xFFC5D1EA),
        ),
    };

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      child: Transform.translate(
        offset: Offset(0, _pressed ? 2 : 0),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: border, width: 2),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [top, bot],
            ),
            boxShadow: [BoxShadow(color: shadow, offset: Offset(0, _pressed ? 1 : 3))],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: fg,
                ),
              ),
              if (widget.note != null) ...[
                const SizedBox(height: 1.5),
                Text(
                  widget.note!,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 8.5,
                    fontWeight: FontWeight.w600,
                    color: fg.withValues(alpha: 0.88),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordItem extends StatelessWidget {
  final String label;
  final String value;
  const _RecordItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 8,
            color: Color(0xFF8A97B5),
            letterSpacing: 0.9,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFFFFD84A),
          ),
        ),
      ],
    );
  }
}

class _StatCell extends StatelessWidget {
  final String label;
  final String value;
  const _StatCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFF0C111E),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF26324D)),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 7.5,
              color: Color(0xFF8A97B5),
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFFFFFFFF),
            ),
          ),
        ],
      ),
    );
  }
}
