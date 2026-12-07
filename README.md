# SUNSET REDLINE

Retro pixelated 2.5D vertical mobile traffic racing arcade game powered by **Flutter 3.50 + Flame Engine (Dart)** with GPU-batched Impeller rendering, multi-touch 0ms handheld controls, and Web deployment.

## Play Online & Mobile

- **Play Live (Flutter Web):** **https://gabriel1100011.github.io/sunset-redline/**
- **Android APK:** Built automatically on GitHub Actions (`sunset-redline-android-apk` artifact) or locally via `flutter build apk --release`.

## Monorepo Layout

- `flutter/` — Primary mobile-optimized **Flutter + Flame** app (Android, iOS-ready, and Flutter Web):
  - **GPU-Batched 2.5D Road Engine:** Pre-allocated `Float32List`/`Int32List` buffers via `Canvas.drawVertices` + single baked `512×256` RGBA pixel-art sprite atlas rendered via `Canvas.drawRawAtlas` (`FilterQuality.none`).
  - **GLSL Fragment Shader (`shaders/crt.frag`):** Hardware-accelerated retro CRT scanlines, aperture grille tint, and curved vignette toggleable in-game.
  - **Flame Particles & Overlays:** Native `ParticleSystemComponent` bursts for collisions, off-road gravel, and Power Drift tire sparks, plus Flame `overlayBuilderMap` modals.
  - **0ms Multi-Touch Handheld Deck:** Raw `Listener` pointer-ID tracking for simultaneous slideable Left/Right D-pad steering, `GAS`, `BRK / DRIFT`, `N2O BOOST`, and utility switches (`AUTO`, `SFX`, `BGM`, `CRT`, `PAUSE`).
  - **Power Drift & Rival Proximity Radar:** Brake+steer (or carve hard into corners) to Power Drift with spark showers, reduced outward pull, extra turn-in grip, `+N2O` recharge, and an exit `DRIFT BOOST!`. Rivals show distance badges (`#3 42m`) ahead and a pulsing rearview threat indicator (`▲ #5 14m`) when closing from behind.
  - **Procedural Retro Audio & Native Haptics:** 134 BPM synthwave BGM, pitch-modulated 5-gear engine loop, tire screech, and arcade SFX (`assets/audio/*.wav`, generated via `tool/generate_audio.dart`) paired with mobile `HapticFeedback`.
- `legacy-web/` — Original Vite + TypeScript HTML5 Canvas prototype preserved intact.

## Controls

| Action | Mobile Virtual Gamepad | Desktop Keyboard (Web) |
| --- | --- | --- |
| Steer Left / Right | Left D-pad (tap or slide thumb) | `←` / `→` or `A` / `D` |
| Accelerate | `GAS` button (or toggle `AUTO`) | `↑` or `W` |
| Brake / Power Drift | `BRK` button (`BRK` + steer in curve) | `↓` or `S` |
| Nitro Boost | `N2O BOOST` button | `Space`, `Shift`, `X`, or `Z` |
| Pause | `PAUSE` switch | `P` or `Esc` |

## Build & Run (`flutter/`)

```bash
cd flutter
flutter pub get
dart run tool/generate_audio.dart   # Regenerate procedural retro WAV assets
flutter analyze
flutter test
flutter build apk --release         # Android APK -> build/app/outputs/flutter-apk/app-release.apk
flutter build web --release --base-href /sunset-redline/ --no-web-resources-cdn
```
