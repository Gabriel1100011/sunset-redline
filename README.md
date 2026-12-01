# SUNSET REDLINE

Retro pixelated 2.5D vertical mobile traffic racing arcade game built with HTML5 Canvas, TypeScript, Vite, and Web Audio synthesis.

## Play Online

Live on GitHub Pages: **https://gabriel1100011.github.io/sunset-redline/**

## Features

- **Classic 16-Bit 2.5D Pseudo-3D Road Engine** — Sweeping curves, rolling hills, parallax sunset-to-midnight coastal skyline, suspension bridge towers, neon tunnel arches, and crisp procedural pixel-art sprites.
- **Vertical Retro Handheld Layout**
  - **Upper Half (~52%):** Crisp pixelated 2.5D viewport with optional CRT scanline toggle.
  - **Middle Telemetry Strip:** Track-route mini-map (full stage spline in Race Mode, scrolling forward radar in Endless Mode), digital `km/h` speedometer + segmented RPM tachometer + Nitro meter, countdown **Time Left**, and **Leaderboard Place / Rank**.
  - **Lower Deck:** Tactile multi-touch virtual gamepad with slideable Left/Right steering D-pad, Gas, Brake, Boost, plus Auto-Gas / SFX / BGM / CRT / Pause switches.
- **Two Arcade Modes**
  - **Race Mode:** Battle 11 rival racers across 4 seamlessly transitioning dusk-to-midnight zones (`Sunset Coast` → `Twilight Bay` → `Neon Tunnel` → `Midnight City`), hit checkpoints to extend the timer, and fight for 1st place.
  - **Endless Highway:** Infinite procedural highway with escalating traffic, checkpoints, and rival overtakes to climb the endless rank leaderboard.
- **Weaving Risk-Reward Loop:** Near-miss combos and slipstream drafting charge your **Nitro** bar for 365 km/h bursts with neon exhaust flames.
- **Procedural Web Audio Soundscape:** Dynamic 5-gear chiptune engine synthesizer, tire screech, near-miss chimes, collision crunch, checkpoint fanfare, and toggleable 16-bit synthwave BGM.

## Controls

| Action | Mobile Virtual Gamepad | Desktop Keyboard |
| --- | --- | --- |
| Steer Left / Right | Left D-pad (tap or slide thumb) | `←` / `→` or `A` / `D` |
| Accelerate | `GAS` button (or toggle `AUTO`) | `↑` or `W` |
| Brake | `BRK` button | `↓` or `S` |
| Nitro Boost | `N2O BOOST` button | `Space`, `Shift`, `X`, or `Z` |
| Pause | `PAUSE` switch | `P` or `Esc` |

## Development

```bash
npm install
npm run dev          # Local dev server
npm run build        # Production build (dist/)
npm run build:single # Self-contained single HTML build (dist-single/index.html)
```
