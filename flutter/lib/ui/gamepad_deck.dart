import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import '../game/sunset_redline_game.dart';
import '../game/types.dart';

class GamepadDeck extends StatefulWidget {
  final SunsetRedlineGame game;
  final Set<String> keyboardPressed;

  const GamepadDeck({
    super.key,
    required this.game,
    required this.keyboardPressed,
  });

  @override
  State<GamepadDeck> createState() => GamepadDeckState();
}

class GamepadDeckState extends State<GamepadDeck> {
  final GlobalKey _dpadKey = GlobalKey();

  int? _dpadPointerId;
  bool _touchLeft = false;
  bool _touchRight = false;

  final Set<int> _gasPointers = <int>{};
  final Set<int> _brakePointers = <int>{};
  final Set<int> _boostPointers = <int>{};

  void syncInput() {
    final kb = widget.keyboardPressed;
    final bool left = _touchLeft || kb.contains('left');
    final bool right = _touchRight || kb.contains('right');
    final bool gas = _gasPointers.isNotEmpty || kb.contains('gas');
    final bool brake = _brakePointers.isNotEmpty || kb.contains('brake');
    final bool boost = _boostPointers.isNotEmpty || kb.contains('boost');

    widget.game.setInput(
      InputState(
        left: left,
        right: right,
        gas: gas,
        brake: brake,
        boost: boost,
        steerAxis: (right ? 1.0 : 0.0) - (left ? 1.0 : 0.0),
      ),
    );
  }

  void clearTouchPointers() {
    _dpadPointerId = null;
    _touchLeft = false;
    _touchRight = false;
    _gasPointers.clear();
    _brakePointers.clear();
    _boostPointers.clear();
    syncInput();
  }

  void _updateDpadFromGlobal(Offset globalPos) {
    final box = _dpadKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final local = box.globalToLocal(globalPos);
    final double relX = (local.dx / math.max(1.0, box.size.width)).clamp(0.0, 1.0);
    if (relX < 0.48) {
      _touchLeft = true;
      _touchRight = false;
    } else if (relX > 0.52) {
      _touchLeft = false;
      _touchRight = true;
    } else {
      _touchLeft = false;
      _touchRight = false;
    }
    syncInput();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Column(
        children: [
          // Slim utility switch bar
          ValueListenableBuilder<SettingsState>(
            valueListenable: widget.game.settingsNotifier,
            builder: (context, settings, _) {
              return Row(
                children: [
                  Expanded(
                    child: _UtilToggle(
                      label: 'AUTO',
                      isOn: settings.autoGas,
                      onTap: widget.game.toggleAutoGas,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: _UtilToggle(
                      label: 'SFX',
                      isOn: settings.sfxEnabled,
                      onTap: widget.game.toggleSfx,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: _UtilToggle(
                      label: 'BGM',
                      isOn: settings.bgmEnabled,
                      onTap: widget.game.toggleBgm,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: _UtilToggle(
                      label: 'CRT',
                      isOn: settings.crtEnabled,
                      onTap: widget.game.toggleCrt,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: _UtilToggle(
                      label: 'PAUSE',
                      showLed: false,
                      isOn: false,
                      onTap: widget.game.togglePause,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 6),

          // Main 0ms Multi-Touch Handheld Controls
          Expanded(
            child: ValueListenableBuilder<InputState>(
              valueListenable: widget.game.inputNotifier,
              builder: (context, input, _) {
                return ValueListenableBuilder<HudSnapshot>(
                  valueListenable: widget.game.hudNotifier,
                  builder: (context, snap, _) {
                    final bool autoLit = widget.game.settings.autoGas &&
                        snap.phase == GamePhase.playing &&
                        !input.brake;

                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // LEFT: Slideable D-Pad Steering Rocker
                        Expanded(
                          flex: 115,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Listener(
                                  behavior: HitTestBehavior.opaque,
                                  onPointerDown: (e) {
                                    widget.game.audio.unlock();
                                    widget.game.audio.hapticTap();
                                    _dpadPointerId = e.pointer;
                                    _updateDpadFromGlobal(e.position);
                                  },
                                  onPointerMove: (e) {
                                    if (e.pointer == _dpadPointerId) {
                                      _updateDpadFromGlobal(e.position);
                                    }
                                  },
                                  onPointerUp: (e) {
                                    if (e.pointer == _dpadPointerId) {
                                      _dpadPointerId = null;
                                      _touchLeft = false;
                                      _touchRight = false;
                                      syncInput();
                                    }
                                  },
                                  onPointerCancel: (e) {
                                    if (e.pointer == _dpadPointerId) {
                                      _dpadPointerId = null;
                                      _touchLeft = false;
                                      _touchRight = false;
                                      syncInput();
                                    }
                                  },
                                  child: Container(
                                    key: _dpadKey,
                                    constraints: const BoxConstraints(maxWidth: 176, maxHeight: 108),
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10131C),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(color: const Color(0xFF2D3347), width: 1.5),
                                    ),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(
                                          child: _DpadWing(
                                            isLeft: true,
                                            pressed: input.left,
                                          ),
                                        ),
                                        Container(
                                          width: 12,
                                          margin: const EdgeInsets.symmetric(vertical: 10),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF1A1F2D),
                                            borderRadius: BorderRadius.circular(3),
                                            border: Border.all(color: const Color(0xFF282F42)),
                                          ),
                                        ),
                                        Expanded(
                                          child: _DpadWing(
                                            isLeft: false,
                                            pressed: input.right,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 5),
                              const Text(
                                'STEER',
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.8,
                                  color: Color(0xFF6B7694),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // CENTER: Molded Speaker Grill
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 6),
                          child: _SpeakerGrill(),
                        ),

                        // RIGHT: Tactile BOOST, BRK/DRIFT, GAS
                        Expanded(
                          flex: 115,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 176),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  // N2O BOOST button
                                  Flexible(
                                    flex: 48,
                                    child: Listener(
                                      behavior: HitTestBehavior.opaque,
                                      onPointerDown: (e) {
                                        widget.game.audio.unlock();
                                        widget.game.audio.hapticTap();
                                        _boostPointers.add(e.pointer);
                                        syncInput();
                                      },
                                      onPointerUp: (e) {
                                        _boostPointers.remove(e.pointer);
                                        syncInput();
                                      },
                                      onPointerCancel: (e) {
                                        _boostPointers.remove(e.pointer);
                                        syncInput();
                                      },
                                      child: _PadButton(
                                        pressed: input.boost || snap.isBoosting,
                                        ready: snap.nitroReady && snap.phase == GamePhase.playing,
                                        topColor: const Color(0xFF1B364D),
                                        botColor: const Color(0xFF102132),
                                        borderColor: const Color(0xFF36688A),
                                        readyTopColor: const Color(0xFF146A8E),
                                        readyBotColor: const Color(0xFF0D4460),
                                        readyBorderColor: const Color(0xFF36EEFF),
                                        pressedTopColor: const Color(0xFF25B8D9),
                                        pressedBotColor: const Color(0xFF0F688A),
                                        pressedBorderColor: const Color(0xFFBDF8FF),
                                        textColor: const Color(0xFF9BEEFF),
                                        title: 'N2O',
                                        subtitle: 'BOOST',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 7),

                                  // BRK / DRIFT & GAS pedals
                                  Flexible(
                                    flex: 74,
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(
                                          flex: 88,
                                          child: Listener(
                                            behavior: HitTestBehavior.opaque,
                                            onPointerDown: (e) {
                                              widget.game.audio.unlock();
                                              widget.game.audio.hapticTap();
                                              _brakePointers.add(e.pointer);
                                              syncInput();
                                            },
                                            onPointerUp: (e) {
                                              _brakePointers.remove(e.pointer);
                                              syncInput();
                                            },
                                            onPointerCancel: (e) {
                                              _brakePointers.remove(e.pointer);
                                              syncInput();
                                            },
                                            child: _PadButton(
                                              pressed: input.brake,
                                              ready: snap.isDrifting,
                                              topColor: const Color(0xFF542230),
                                              botColor: const Color(0xFF36131E),
                                              borderColor: const Color(0xFF8A364C),
                                              readyTopColor: const Color(0xFF803824),
                                              readyBotColor: const Color(0xFF542014),
                                              readyBorderColor: const Color(0xFFFFB838),
                                              pressedTopColor: const Color(0xFFCC2848),
                                              pressedBotColor: const Color(0xFF8F1630),
                                              pressedBorderColor: const Color(0xFFFF94A8),
                                              textColor: const Color(0xFFFFC2CE),
                                              title: 'BRK',
                                              subtitle: snap.isDrifting ? 'DRIFT' : null,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          flex: 112,
                                          child: Listener(
                                            behavior: HitTestBehavior.opaque,
                                            onPointerDown: (e) {
                                              widget.game.audio.unlock();
                                              widget.game.audio.hapticTap();
                                              _gasPointers.add(e.pointer);
                                              syncInput();
                                            },
                                            onPointerUp: (e) {
                                              _gasPointers.remove(e.pointer);
                                              syncInput();
                                            },
                                            onPointerCancel: (e) {
                                              _gasPointers.remove(e.pointer);
                                              syncInput();
                                            },
                                            child: _PadButton(
                                              pressed: input.gas || autoLit,
                                              ready: false,
                                              topColor: const Color(0xFF1D5740),
                                              botColor: const Color(0xFF113829),
                                              borderColor: const Color(0xFF36946B),
                                              readyTopColor: const Color(0xFF1D5740),
                                              readyBotColor: const Color(0xFF113829),
                                              readyBorderColor: const Color(0xFF36946B),
                                              pressedTopColor: const Color(0xFF24A86E),
                                              pressedBotColor: const Color(0xFF157048),
                                              pressedBorderColor: const Color(0xFF8EFFC8),
                                              textColor: const Color(0xFFC8FFE4),
                                              title: 'GAS',
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _UtilToggle extends StatelessWidget {
  final String label;
  final bool isOn;
  final bool showLed;
  final VoidCallback onTap;

  const _UtilToggle({
    required this.label,
    required this.isOn,
    required this.onTap,
    this.showLed = true,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: isOn ? const Color(0xFF546282) : const Color(0xFF3C445C)),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF272C3C), Color(0xFF1B1F2C)],
          ),
          boxShadow: const [BoxShadow(color: Color(0xFF0E1018), offset: Offset(0, 2))],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (showLed) ...[
              Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isOn ? const Color(0xFF3EF28C) : const Color(0xFF3A4259),
                  boxShadow: isOn ? const [BoxShadow(color: Color(0xFF3EF28C), blurRadius: 5)] : null,
                ),
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.clip,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: isOn ? const Color(0xFFEAF2FF) : const Color(0xFF9BA8C4),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DpadWing extends StatelessWidget {
  final bool isLeft;
  final bool pressed;

  const _DpadWing({
    required this.isLeft,
    required this.pressed,
  });

  @override
  Widget build(BuildContext context) {
    final Color arrowColor = pressed ? const Color(0xFF36EEFF) : const Color(0xFFCDD8F2);
    return Transform.translate(
      offset: Offset(0, pressed ? 2.5 : 0),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: isLeft
              ? const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  bottomLeft: Radius.circular(12),
                  topRight: Radius.circular(4),
                  bottomRight: Radius.circular(4),
                )
              : const BorderRadius.only(
                  topLeft: Radius.circular(4),
                  bottomLeft: Radius.circular(4),
                  topRight: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
          border: Border.all(
            color: pressed ? const Color(0xFF36EEFF) : const Color(0xFF485270),
            width: 1.5,
          ),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: pressed
                ? const [Color(0xFF253D5C), Color(0xFF17273D)]
                : const [Color(0xFF32394E), Color(0xFF202535)],
          ),
          boxShadow: [
            BoxShadow(color: const Color(0xFF0C0E16), offset: Offset(0, pressed ? 1 : 4)),
            if (pressed) const BoxShadow(color: Color(0x5936EEFF), blurRadius: 12),
          ],
        ),
        child: Center(
          child: CustomPaint(
            size: const Size(18, 20),
            painter: _ArrowTrianglePainter(isLeft: isLeft, color: arrowColor),
          ),
        ),
      ),
    );
  }
}

class _ArrowTrianglePainter extends CustomPainter {
  final bool isLeft;
  final Color color;

  const _ArrowTrianglePainter({required this.isLeft, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = false;
    final path = Path();
    if (isLeft) {
      path
        ..moveTo(0, size.height * 0.5)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height)
        ..close();
    } else {
      path
        ..moveTo(size.width, size.height * 0.5)
        ..lineTo(0, 0)
        ..lineTo(0, size.height)
        ..close();
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _ArrowTrianglePainter oldDelegate) =>
      oldDelegate.isLeft != isLeft || oldDelegate.color != color;
}

class _SpeakerGrill extends StatelessWidget {
  const _SpeakerGrill();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(4, (i) {
        return Transform.rotate(
          angle: -0.28,
          child: Container(
            width: 18,
            height: 3,
            margin: EdgeInsets.only(bottom: i == 3 ? 0 : 5),
            decoration: BoxDecoration(
              color: const Color(0xFF0C0E15),
              borderRadius: BorderRadius.circular(99),
              border: const Border(bottom: BorderSide(color: Color(0x14FFFFFF), width: 0.8)),
            ),
          ),
        );
      }),
    );
  }
}

class _PadButton extends StatelessWidget {
  final bool pressed;
  final bool ready;
  final Color topColor;
  final Color botColor;
  final Color borderColor;
  final Color readyTopColor;
  final Color readyBotColor;
  final Color readyBorderColor;
  final Color pressedTopColor;
  final Color pressedBotColor;
  final Color pressedBorderColor;
  final Color textColor;
  final String title;
  final String? subtitle;

  const _PadButton({
    required this.pressed,
    required this.ready,
    required this.topColor,
    required this.botColor,
    required this.borderColor,
    required this.readyTopColor,
    required this.readyBotColor,
    required this.readyBorderColor,
    required this.pressedTopColor,
    required this.pressedBotColor,
    required this.pressedBorderColor,
    required this.textColor,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final Color tCol = pressed ? pressedTopColor : (ready ? readyTopColor : topColor);
    final Color bCol = pressed ? pressedBotColor : (ready ? readyBotColor : botColor);
    final Color brdCol = pressed ? pressedBorderColor : (ready ? readyBorderColor : borderColor);
    final Color fg = (pressed || ready) ? const Color(0xFFFFFFFF) : textColor;

    return Transform.translate(
      offset: Offset(0, pressed ? 2.5 : 0),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: brdCol, width: 2),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [tCol, bCol],
          ),
          boxShadow: [
            BoxShadow(color: const Color(0xFF091018), offset: Offset(0, pressed ? 1 : 4)),
            if (pressed || ready) BoxShadow(color: brdCol.withValues(alpha: pressed ? 0.55 : 0.35), blurRadius: 12),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.1,
                color: fg,
                height: 1.05,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 7.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: fg.withValues(alpha: 0.88),
                  height: 1.15,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
