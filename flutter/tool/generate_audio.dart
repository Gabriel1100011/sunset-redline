import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

const int sampleRate = 22050;

class Rng {
  int _state = 19860812;
  double next() {
    _state = (_state * 1664525 + 1013904223) & 0xFFFFFFFF;
    return (_state / 4294967296.0) * 2.0 - 1.0;
  }
}

void writeWav(String path, Float64List samples) {
  final int numSamples = samples.length;
  final int dataSize = numSamples * 2;
  final ByteData header = ByteData(44 + dataSize);

  void writeAscii(int offset, String s) {
    for (int i = 0; i < s.length; i++) {
      header.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  writeAscii(0, 'RIFF');
  header.setUint32(4, 36 + dataSize, Endian.little);
  writeAscii(8, 'WAVE');
  writeAscii(12, 'fmt ');
  header.setUint32(16, 16, Endian.little); // PCM chunk size
  header.setUint16(20, 1, Endian.little); // PCM format
  header.setUint16(22, 1, Endian.little); // Mono
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, sampleRate * 2, Endian.little); // Byte rate
  header.setUint16(32, 2, Endian.little); // Block align
  header.setUint16(34, 16, Endian.little); // Bits per sample
  writeAscii(36, 'data');
  header.setUint32(40, dataSize, Endian.little);

  for (int i = 0; i < numSamples; i++) {
    final double clamped = samples[i].clamp(-0.98, 0.98);
    final int pcm = (clamped * 32767.0).round();
    header.setInt16(44 + i * 2, pcm, Endian.little);
  }

  File(path).writeAsBytesSync(header.buffer.asUint8List());
}

void addTone(
  Float64List buf, {
  required double startSec,
  required double durSec,
  required double freqStart,
  double? freqEnd,
  required String wave,
  double amp = 0.25,
  double lpCutoff = 3200.0,
}) {
  final int startIdx = (startSec * sampleRate).round();
  final int count = (durSec * sampleRate).round();
  if (count <= 0) return;

  final double endF = freqEnd ?? freqStart;
  final double alpha = (2 * math.pi * lpCutoff / sampleRate) /
      (1 + 2 * math.pi * lpCutoff / sampleRate);

  double phase = 0.0;
  double lp = 0.0;
  for (int i = 0; i < count; i++) {
    final int idx = startIdx + i;
    if (idx >= buf.length) break;
    if (idx < 0) continue;

    final double t = i / count;
    final double freq = freqStart + (endF - freqStart) * t;
    phase += freq / sampleRate;
    final double frac = phase - phase.floorToDouble();

    double raw;
    switch (wave) {
      case 'square':
        raw = frac < 0.5 ? 1.0 : -1.0;
        break;
      case 'saw':
        raw = 2.0 * frac - 1.0;
        break;
      case 'triangle':
        raw = 1.0 - 4.0 * (frac - 0.5).abs();
        break;
      default:
        raw = math.sin(2.0 * math.pi * frac);
    }

    lp += alpha * (raw - lp);

    final double attack = math.min(1.0, (i / sampleRate) / 0.008);
    final double release = math.exp(-4.2 * t);
    buf[idx] += lp * amp * attack * release;
  }
}

void addKick(Float64List buf, double startSec, {double amp = 0.45}) {
  final int startIdx = (startSec * sampleRate).round();
  final int count = (0.14 * sampleRate).round();
  double phase = 0.0;
  for (int i = 0; i < count; i++) {
    final int idx = startIdx + i;
    if (idx >= buf.length) break;
    final double t = i / count;
    final double freq = 148.0 * math.pow(38.0 / 148.0, t).toDouble();
    phase += freq / sampleRate;
    final double env = math.exp(-5.5 * t);
    buf[idx] += math.sin(2.0 * math.pi * phase) * amp * env;
  }
}

void addSnare(Float64List buf, double startSec, Rng rng, {double amp = 0.26}) {
  final int startIdx = (startSec * sampleRate).round();
  final int count = (0.12 * sampleRate).round();
  double prev = 0.0;
  for (int i = 0; i < count; i++) {
    final int idx = startIdx + i;
    if (idx >= buf.length) break;
    final double t = i / count;
    final double n = rng.next();
    final double hp = n - prev * 0.78;
    prev = n;
    final double env = math.exp(-7.0 * t);
    final double body = math.sin(2 * math.pi * 195 * (i / sampleRate)) * 0.35;
    buf[idx] += (hp * 0.8 + body) * amp * env;
  }
}

void addHat(Float64List buf, double startSec, Rng rng, {double amp = 0.09}) {
  final int startIdx = (startSec * sampleRate).round();
  final int count = (0.04 * sampleRate).round();
  double prev = 0.0;
  for (int i = 0; i < count; i++) {
    final int idx = startIdx + i;
    if (idx >= buf.length) break;
    final double t = i / count;
    final double n = rng.next();
    final double hp = n - prev * 0.92;
    prev = n;
    buf[idx] += hp * amp * math.exp(-9.0 * t);
  }
}

void generateBgm(String outDir) {
  const double stepDur = 60.0 / 134.0 / 4.0; // 134 BPM 16ths
  const int totalSteps = 128;
  final int totalSamples = (totalSteps * stepDur * sampleRate).round();
  final Float64List buf = Float64List(totalSamples);
  final Rng rng = Rng();

  const List<double> bassRoots = [55.0, 55.0, 43.65, 43.65, 65.41, 65.41, 49.0, 61.74];
  const List<int> melodyPattern = [
    // Bar 0 (Am)
    69, 0, 72, 0, 76, 0, 72, 74, 76, 0, 79, 0, 76, 0, 72, 0,
    // Bar 1 (Am)
    69, 0, 76, 0, 79, 0, 81, 0, 79, 0, 76, 74, 72, 0, 0, 0,
    // Bar 2 (F)
    65, 0, 69, 0, 72, 0, 69, 72, 77, 0, 76, 0, 72, 0, 69, 0,
    // Bar 3 (F)
    72, 0, 74, 0, 76, 0, 74, 0, 72, 0, 69, 0, 65, 0, 0, 0,
    // Bar 4 (C)
    72, 0, 76, 0, 79, 0, 76, 79, 84, 0, 83, 0, 79, 0, 76, 0,
    // Bar 5 (C)
    79, 0, 81, 0, 84, 0, 83, 0, 79, 0, 76, 0, 72, 0, 0, 0,
    // Bar 6 (G)
    74, 0, 79, 0, 83, 0, 79, 0, 81, 0, 79, 0, 74, 0, 71, 0,
    // Bar 7 (E/G turnaround)
    76, 0, 79, 0, 83, 0, 81, 0, 79, 76, 74, 0, 71, 0, 67, 0,
  ];

  for (int step = 0; step < totalSteps; step++) {
    final double time = step * stepDur;
    final int bar = (step ~/ 16) % 8;
    final int inBar = step % 16;
    final double root = bassRoots[bar];

    final double bassFreq = inBar.isOdd ? root * 2.0 : root;
    addTone(
      buf,
      startSec: time,
      durSec: stepDur * 0.9,
      freqStart: bassFreq,
      wave: 'saw',
      amp: 0.25,
      lpCutoff: 620.0,
    );

    if (inBar % 4 == 0) addKick(buf, time, amp: 0.42);
    if (inBar == 4 || inBar == 12) addSnare(buf, time, rng, amp: 0.24);
    if (inBar.isOdd) addHat(buf, time, rng, amp: inBar % 4 == 3 ? 0.10 : 0.06);

    final int midi = melodyPattern[step];
    if (midi > 0) {
      final double freq = 440.0 * math.pow(2.0, (midi - 69) / 12.0).toDouble();
      addTone(
        buf,
        startSec: time,
        durSec: stepDur * 1.65,
        freqStart: freq,
        wave: 'square',
        amp: 0.14,
        lpCutoff: 2700.0,
      );
    }
  }

  // Soft-clip limiter for warm 16-bit punch
  for (int i = 0; i < buf.length; i++) {
    final double x = buf[i] * 1.05;
    buf[i] = x / (1.0 + x.abs() * 0.3);
  }

  writeWav('$outDir/bgm_synthwave.wav', buf);
}

void generateEngineLoop(String outDir) {
  // Exact integer cycles at 110.25 Hz -> 22050 / 110.25 = 200 samples/cycle!
  // 50 cycles = 10000 samples (~0.4535s), zero-click loop seam!
  const int samplesPerCycle = 200;
  const int cycles = 50;
  final int len = samplesPerCycle * cycles;
  final Float64List buf = Float64List(len);

  double lp = 0.0;
  const double alpha = 0.14;
  for (int i = 0; i < len; i++) {
    final double p1 = (i % samplesPerCycle) / samplesPerCycle;
    final double p2 = ((i * 1.5) % samplesPerCycle) / samplesPerCycle;
    final double pSub = ((i * 0.5) % samplesPerCycle) / samplesPerCycle;
    final double saw = 2.0 * p1 - 1.0;
    final double tri = 1.0 - 4.0 * (p2 - 0.5).abs();
    final double sub = math.sin(2.0 * math.pi * pSub);
    final double raw = saw * 0.45 + tri * 0.35 + sub * 0.28;
    lp += alpha * (raw - lp);
    buf[i] = lp * 0.55;
  }

  writeWav('$outDir/engine_loop.wav', buf);
}

void generateScreechLoop(String outDir) {
  const int len = 11025; // 0.5s
  final Float64List raw = Float64List(len);
  final Rng rng = Rng();

  // Dual resonant tire squeal + band-passed asphalt hiss
  double lp = 0.0;
  double hpPrev = 0.0;
  for (int i = 0; i < len; i++) {
    final double t = i / sampleRate;
    final double squeal =
        math.sin(2 * math.pi * 1640 * t + math.sin(2 * math.pi * 14 * t) * 0.4) * 0.35 +
        math.sin(2 * math.pi * 2180 * t) * 0.2;
    final double n = rng.next() * 0.65;
    final double hp = n - hpPrev * 0.72;
    hpPrev = n;
    lp += 0.35 * (hp + squeal - lp);
    raw[i] = lp * 0.45;
  }

  // Crossfade tail into head for seamless loop
  const int fade = 800;
  final Float64List buf = Float64List.fromList(raw);
  for (int i = 0; i < fade; i++) {
    final double k = i / fade;
    buf[i] = raw[i] * k + raw[len - fade + i] * (1.0 - k);
  }
  writeWav('$outDir/screech_loop.wav', buf);
}

void generateSfx(String outDir) {
  final Rng rng = Rng();

  // 1. UI Click
  {
    final buf = Float64List((0.06 * sampleRate).round());
    addTone(buf, startSec: 0, durSec: 0.045, freqStart: 880, wave: 'square', amp: 0.32, lpCutoff: 3400);
    writeWav('$outDir/ui_click.wav', buf);
  }

  // 2. Countdown beep
  {
    final buf = Float64List((0.18 * sampleRate).round());
    addTone(buf, startSec: 0, durSec: 0.14, freqStart: 440, wave: 'square', amp: 0.35, lpCutoff: 2400);
    writeWav('$outDir/countdown_beep.wav', buf);
  }

  // 3. Countdown GO!
  {
    final buf = Float64List((0.36 * sampleRate).round());
    addTone(buf, startSec: 0, durSec: 0.12, freqStart: 880, wave: 'square', amp: 0.32, lpCutoff: 4000);
    addTone(buf, startSec: 0.05, durSec: 0.28, freqStart: 1318.5, wave: 'square', amp: 0.34, lpCutoff: 4200);
    writeWav('$outDir/countdown_go.wav', buf);
  }

  // 4. Near miss chime
  {
    final buf = Float64List((0.20 * sampleRate).round());
    addTone(buf, startSec: 0, durSec: 0.09, freqStart: 659.25, wave: 'triangle', amp: 0.36, lpCutoff: 4500);
    addTone(buf, startSec: 0.045, durSec: 0.13, freqStart: 987.77, wave: 'square', amp: 0.26, lpCutoff: 4800);
    writeWav('$outDir/near_miss.wav', buf);
  }

  // 5. Overtake chime
  {
    final buf = Float64List((0.22 * sampleRate).round());
    addTone(buf, startSec: 0, durSec: 0.075, freqStart: 659.25, wave: 'square', amp: 0.28, lpCutoff: 3600);
    addTone(buf, startSec: 0.06, durSec: 0.13, freqStart: 987.77, wave: 'square', amp: 0.28, lpCutoff: 3800);
    writeWav('$outDir/overtake.wav', buf);
  }

  // 6. Nitro ignite whoosh
  {
    final int len = (0.34 * sampleRate).round();
    final buf = Float64List(len);
    double lp = 0.0;
    for (int i = 0; i < len; i++) {
      final double t = i / len;
      final double n = rng.next();
      final double alpha = 0.08 + t * 0.45;
      lp += alpha * (n - lp);
      final double env = math.sin(math.pi * t) * math.exp(-1.8 * t);
      buf[i] += lp * 0.55 * env;
    }
    addTone(buf, startSec: 0, durSec: 0.20, freqStart: 210, freqEnd: 520, wave: 'saw', amp: 0.28, lpCutoff: 2100);
    writeWav('$outDir/nitro_ignite.wav', buf);
  }

  // 7. Collision crunch
  {
    final int len = (0.32 * sampleRate).round();
    final buf = Float64List(len);
    double lp = 0.0;
    for (int i = 0; i < len; i++) {
      final double t = i / len;
      final double n = rng.next();
      final double alpha = 0.42 * (1.0 - t * 0.85);
      lp += alpha * (n - lp);
      buf[i] += lp * 0.65 * math.exp(-5.0 * t);
    }
    addTone(buf, startSec: 0, durSec: 0.25, freqStart: 138, freqEnd: 34, wave: 'saw', amp: 0.42, lpCutoff: 1100);
    writeWav('$outDir/crash.wav', buf);
  }

  // 8. Checkpoint fanfare
  {
    final buf = Float64List((0.44 * sampleRate).round());
    const notes = [523.25, 659.25, 783.99, 1046.5];
    for (int i = 0; i < notes.length; i++) {
      addTone(buf, startSec: i * 0.065, durSec: 0.16, freqStart: notes[i], wave: 'square', amp: 0.28, lpCutoff: 4200);
    }
    writeWav('$outDir/checkpoint.wav', buf);
  }

  // 9. Low time beep
  {
    final buf = Float64List((0.09 * sampleRate).round());
    addTone(buf, startSec: 0, durSec: 0.065, freqStart: 980, wave: 'square', amp: 0.28, lpCutoff: 3200);
    writeWav('$outDir/low_time.wav', buf);
  }

  // 10. Finish Win
  {
    final buf = Float64List((0.86 * sampleRate).round());
    const notes = [523.25, 659.25, 783.99, 1046.5, 987.77, 1046.5, 1318.5];
    for (int i = 0; i < notes.length; i++) {
      addTone(buf, startSec: i * 0.095, durSec: 0.22, freqStart: notes[i], wave: 'square', amp: 0.28, lpCutoff: 4000);
    }
    writeWav('$outDir/finish_win.wav', buf);
  }

  // 11. Finish Lose / Time Over
  {
    final buf = Float64List((0.64 * sampleRate).round());
    const notes = [440.0, 392.0, 349.23, 293.66];
    for (int i = 0; i < notes.length; i++) {
      addTone(buf, startSec: i * 0.105, durSec: 0.24, freqStart: notes[i], wave: 'square', amp: 0.28, lpCutoff: 3000);
    }
    writeWav('$outDir/finish_lose.wav', buf);
  }

  // 12. Drift Boost exit burst
  {
    final buf = Float64List((0.26 * sampleRate).round());
    addTone(buf, startSec: 0, durSec: 0.18, freqStart: 420, freqEnd: 1180, wave: 'saw', amp: 0.30, lpCutoff: 3600);
    addTone(buf, startSec: 0.04, durSec: 0.16, freqStart: 880, freqEnd: 1320, wave: 'triangle', amp: 0.24, lpCutoff: 4200);
    writeWav('$outDir/drift_boost.wav', buf);
  }
}

void main() {
  const outDir = 'assets/audio';
  Directory(outDir).createSync(recursive: true);

  generateBgm(outDir);
  generateEngineLoop(outDir);
  generateScreechLoop(outDir);
  generateSfx(outDir);

  int totalBytes = 0;
  for (final entity in Directory(outDir).listSync().whereType<File>()) {
    totalBytes += entity.lengthSync();
  }
  stdout.writeln(
    'Generated retro audio assets in $outDir (${(totalBytes / 1024).toStringAsFixed(1)} KB total).',
  );
}
