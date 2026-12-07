import 'dart:math' as math;

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../game/audio/retro_audio.dart';
import '../game/storage/persistence.dart';
import '../game/sunset_redline_game.dart';
import '../game/types.dart';
import 'crt_overlay.dart';
import 'gamepad_deck.dart';
import 'overlays.dart';
import 'telemetry_strip.dart';

class HandheldScreen extends StatefulWidget {
  final PersistenceStore store;

  const HandheldScreen({super.key, required this.store});

  @override
  State<HandheldScreen> createState() => _HandheldScreenState();
}

class _HandheldScreenState extends State<HandheldScreen> with WidgetsBindingObserver {
  late final RetroAudio _audio;
  late final SunsetRedlineGame _game;
  final GlobalKey<GamepadDeckState> _deckKey = GlobalKey<GamepadDeckState>();
  final FocusNode _focusNode = FocusNode();
  final Set<String> _keyboardPressed = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
    _audio = RetroAudio()..init();
    _game = SunsetRedlineGame(audio: _audio, store: widget.store);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    WidgetsBinding.instance.removeObserver(this);
    _focusNode.dispose();
    _audio.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _deckKey.currentState?.clearTouchPointers();
      _keyboardPressed.clear();
      _game.handleAppLifecyclePaused(true);
    } else if (state == AppLifecycleState.resumed) {
      _game.handleAppLifecyclePaused(false);
    }
  }

  bool _handleHardwareKey(KeyEvent event) {
    final key = event.logicalKey;
    final bool isDown = event is KeyDownEvent || event is KeyRepeatEvent;
    final bool isUp = event is KeyUpEvent;

    if (event is KeyDownEvent) {
      _audio.unlock();
      if (key == LogicalKeyboardKey.keyP || key == LogicalKeyboardKey.escape) {
        _game.togglePause();
        return true;
      }
      if (key == LogicalKeyboardKey.enter) {
        _game.onConfirmKey();
        return true;
      }
    }

    String? mapped;
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.keyA) {
      mapped = 'left';
    } else if (key == LogicalKeyboardKey.arrowRight || key == LogicalKeyboardKey.keyD) {
      mapped = 'right';
    } else if (key == LogicalKeyboardKey.arrowUp || key == LogicalKeyboardKey.keyW) {
      mapped = 'gas';
    } else if (key == LogicalKeyboardKey.arrowDown || key == LogicalKeyboardKey.keyS) {
      mapped = 'brake';
    } else if (key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.shiftLeft ||
        key == LogicalKeyboardKey.shiftRight ||
        key == LogicalKeyboardKey.keyX ||
        key == LogicalKeyboardKey.keyZ) {
      mapped = 'boost';
    }

    if (mapped != null) {
      if (isDown) {
        _keyboardPressed.add(mapped);
      } else if (isUp) {
        _keyboardPressed.remove(mapped);
      }
      _deckKey.currentState?.syncInput();
      return true;
    }

    return false;
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF0B0D13),
      child: Focus(
        focusNode: _focusNode,
        autofocus: true,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            if (!_focusNode.hasFocus) {
              _focusNode.requestFocus();
            }
          },
          child: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0, -0.6),
                radius: 1.15,
                colors: [Color(0xFF1A1F2D), Color(0xFF0B0D13)],
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final bool desktopWide = constraints.maxWidth >= 520;
                final bool showHint = kIsWeb && constraints.maxWidth >= 720;
                final double hintHeight = showHint ? 28.0 : 0.0;

                if (!desktopWide) {
                  // Full-bleed vertical handheld on phones
                  return SafeArea(
                    bottom: true,
                    child: _HandheldBody(
                      game: _game,
                      deckKey: _deckKey,
                      keyboardPressed: _keyboardPressed,
                      framed: false,
                      availableHeight: constraints.maxHeight,
                    ),
                  );
                }

                // Centered retro handheld console frame on tablet/desktop
                final double availH = (constraints.maxHeight - 24 - hintHeight).clamp(520.0, 860.0);
                final double shellW = math.min(440.0, availH * 0.54);

                return Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: shellW,
                      height: availH,
                      child: _HandheldBody(
                        game: _game,
                        deckKey: _deckKey,
                        keyboardPressed: _keyboardPressed,
                        framed: true,
                        availableHeight: availH,
                      ),
                    ),
                    if (showHint) ...[
                      const SizedBox(height: 8),
                      const _DesktopKeyboardHint(),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _HandheldBody extends StatelessWidget {
  final SunsetRedlineGame game;
  final GlobalKey<GamepadDeckState> deckKey;
  final Set<String> keyboardPressed;
  final bool framed;
  final double availableHeight;

  const _HandheldBody({
    required this.game,
    required this.deckKey,
    required this.keyboardPressed,
    required this.framed,
    required this.availableHeight,
  });

  @override
  Widget build(BuildContext context) {
    final double teleHeight = (availableHeight * 0.132).clamp(76.0, 96.0);
    final double deckHeight = (availableHeight * 0.305).clamp(178.0, 246.0);

    return Container(
      padding: framed
          ? const EdgeInsets.fromLTRB(12, 10, 12, 12)
          : const EdgeInsets.fromLTRB(8, 6, 8, 8),
      decoration: BoxDecoration(
        borderRadius: framed ? BorderRadius.circular(26) : BorderRadius.zero,
        border: framed ? Border.all(color: const Color(0xFF383E52), width: 2) : null,
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF262A36), Color(0xFF1D202B), Color(0xFF13151D)],
        ),
        boxShadow: framed
            ? const [
                BoxShadow(color: Color(0xB8000000), blurRadius: 48, offset: Offset(0, 22)),
              ]
            : null,
      ),
      child: Column(
        children: [
          // UPPER HALF (~54%): 2.5D Viewport Bezel
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(7, 5, 7, 7),
              decoration: BoxDecoration(
                color: const Color(0xFF0D0F16),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF2B3042)),
              ),
              child: Column(
                children: [
                  // Bezel header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 0, 2, 4),
                    child: Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0xFF3EF28C),
                            boxShadow: [BoxShadow(color: Color(0xFF3EF28C), blurRadius: 6)],
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'SUNSET REDLINE',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4,
                            color: Color(0xFFCFD9EE),
                          ),
                        ),
                        const Spacer(),
                        const Text(
                          'FLAME 2.5D',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 8,
                            letterSpacing: 1.0,
                            color: Color(0xFF6F7C99),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 2.5D Flame GameWidget + GLSL CRT Shader Overlay
                  Expanded(
                    child: RepaintBoundary(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFF070812),
                            border: Border.all(color: const Color(0xFF1D2233)),
                          ),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              GameWidget<SunsetRedlineGame>(
                                game: game,
                                overlayBuilderMap: {
                                  'title': (_, g) => TitleOverlay(game: g),
                                  'pause': (_, g) => PauseOverlay(game: g),
                                  'result': (_, g) => ResultOverlay(game: g),
                                },
                              ),
                              ValueListenableBuilder<SettingsState>(
                                valueListenable: game.settingsNotifier,
                                builder: (_, s, _) => CrtOverlay(enabled: s.crtEnabled),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 6),

          // MIDDLE TELEMETRY STRIP: Mini-map + KM/H + Time Left + Place
          SizedBox(
            height: teleHeight,
            child: TelemetryStrip(game: game),
          ),

          const SizedBox(height: 6),

          // LOWER VIRTUAL GAMEPAD DECK
          SizedBox(
            height: deckHeight,
            child: GamepadDeck(
              key: deckKey,
              game: game,
              keyboardPressed: keyboardPressed,
            ),
          ),
        ],
      ),
    );
  }
}

class _DesktopKeyboardHint extends StatelessWidget {
  const _DesktopKeyboardHint();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      alignment: WrapAlignment.center,
      children: const [
        _HintItem(keys: '← → / A D', label: 'Steer'),
        _HintItem(keys: '↑ / W', label: 'Gas'),
        _HintItem(keys: '↓ / S', label: 'Brake / Drift'),
        _HintItem(keys: 'SPACE', label: 'Nitro Boost'),
        _HintItem(keys: 'P', label: 'Pause'),
      ],
    );
  }
}

class _HintItem extends StatelessWidget {
  final String keys;
  final String label;
  const _HintItem({required this.keys, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1F2C),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: const Color(0xFF353F59)),
          ),
          child: Text(
            keys,
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 9.5,
              color: Color(0xFFCFD9F0),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 10,
            color: Color(0xFF7B87A4),
          ),
        ),
      ],
    );
  }
}
