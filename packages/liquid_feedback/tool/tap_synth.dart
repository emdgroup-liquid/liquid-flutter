import 'dart:math' as math;
import 'dart:typed_data';

/// Pure-Dart parametric synthesizer recreating the tuned Tap A & Thump B sounds.
/// Zero external dependencies — works in Dart CLI, Flutter (iOS/Android/Web/Desktop).
class TapSynth {
  static const int defaultSampleRate = 44100;

  static double _dampedSweepMode(
    double t,
    double amp,
    double fStart,
    double fEnd,
    double tauFreq,
    double tauAmp,
    double phase,
  ) {
    final tf = math.max(tauFreq, 1e-5);
    final ta = math.max(tauAmp, 1e-5);
    final instPhase =
        2.0 *
            math.pi *
            (fEnd * t + (fStart - fEnd) * tf * (1.0 - math.exp(-t / tf))) +
        phase;
    return amp * math.exp(-t / ta) * math.sin(instPhase);
  }

  static double _tanh(double x) {
    if (x > 20.0) return 1.0;
    if (x < -20.0) return -1.0;
    final e2x = math.exp(2.0 * x);
    return (e2x - 1.0) / (e2x + 1.0);
  }

  static double _softClip(double x, double drive) {
    if (drive <= 1.0) return x.clamp(-1.0, 1.0);
    return _tanh(x * drive) / _tanh(drive);
  }

  /// Generates Tap A as normalized mono float samples in [-1, 1].
  /// Uses your tuned defaults (pitch 0.76x, decay 0.58x, fuller body & sub tail).
  static Float32List synthTap({
    double duration = 0.14,
    int sampleRate = defaultSampleRate,
    double pitchScale = 0.76,
    double decayScale = 0.58,
    double clickGain = 0.69,
    double bodyGain = 1.61,
    double subGain = 1.71,
    double drive = 1.85,
    double fadeInMs = 0.25,
    double humanize = 0.0,
    int? seed,
  }) {
    final rng = math.Random(seed);
    final ps =
        pitchScale * (1.0 + ((rng.nextDouble() * 2.0 - 1.0) * 0.04 * humanize));
    final ds =
        decayScale * (1.0 + ((rng.nextDouble() * 2.0 - 1.0) * 0.08 * humanize));

    final n = (duration * sampleRate).floor();
    final fadeIn = math.max(1, (fadeInMs * 0.001 * sampleRate).floor());
    final out = Float32List(n);

    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      final m1 = _dampedSweepMode(
        t,
        1.28 * clickGain,
        1317.0 * ps,
        1271.0 * ps,
        0.00205 * ds,
        0.00290 * ds,
        2.58,
      );
      final m2 = _dampedSweepMode(
        t,
        0.14 * bodyGain,
        521.0 * ps,
        315.0 * ps,
        0.00220 * ds,
        0.00869 * ds,
        0.65,
      );
      final m3 = _dampedSweepMode(
        t,
        0.045 * subGain,
        199.0 * ps,
        25.0 * ps,
        0.02108 * ds,
        0.07715 * ds,
        0.70,
      );

      var s = _softClip(m1 + m2 + m3, drive);
      if (i < fadeIn) s *= i / fadeIn;
      out[i] = s;
    }

    return out;
  }

  /// Generates Thump B as normalized mono float samples in [-1, 1].
  static Float32List synthThump({
    double duration = 0.42,
    int sampleRate = defaultSampleRate,
    double pitchScale = 1.0,
    double decayScale = 1.0,
    double attackGain = 1.0,
    double bodyGain = 1.0,
    double subGain = 1.0,
    double drive = 1.15,
    double fadeInMs = 0.4,
    double humanize = 0.0,
    int? seed,
  }) {
    final rng = math.Random(seed);
    final ps =
        pitchScale * (1.0 + ((rng.nextDouble() * 2.0 - 1.0) * 0.03 * humanize));
    final ds =
        decayScale * (1.0 + ((rng.nextDouble() * 2.0 - 1.0) * 0.06 * humanize));

    final n = (duration * sampleRate).floor();
    final fadeIn = math.max(1, (fadeInMs * 0.001 * sampleRate).floor());
    final out = Float32List(n);

    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      final m1 = _dampedSweepMode(
        t,
        0.67 * attackGain,
        444.0 * ps,
        80.0 * ps,
        0.02294 * ds,
        0.02030 * ds,
        -3.14,
      );
      final m2 = _dampedSweepMode(
        t,
        0.30 * bodyGain,
        221.0 * ps,
        21.0 * ps,
        0.02268 * ds,
        0.11348 * ds,
        1.81,
      );
      final m3 = _dampedSweepMode(
        t,
        0.28 * subGain,
        95.0 * ps,
        20.5 * ps,
        0.05746 * ds,
        0.05029 * ds,
        1.43,
      );

      var s = _softClip(m1 + m2 + m3, drive);
      if (i < fadeIn) s *= i / fadeIn;
      out[i] = s;
    }

    return out;
  }

  /// Generates Cancel C: soft, tactile two-step downward knock ("released / dismissed").
  static Float32List synthCancel({
    double duration = 0.28,
    int sampleRate = defaultSampleRate,
    double pitchScale = 0.50,
    double decayScale = 0.56,
    double gapMs = 98.0,
    double firstGain = 0.98,
    double secondGain = 0.24,
    double subGain = 0.71,
    double drive = 1.15,
    double fadeInMs = 0.35,
    double humanize = 0.0,
    int? seed,
  }) {
    final rng = math.Random(seed);
    final ps =
        pitchScale * (1.0 + ((rng.nextDouble() * 2.0 - 1.0) * 0.03 * humanize));
    final ds =
        decayScale * (1.0 + ((rng.nextDouble() * 2.0 - 1.0) * 0.06 * humanize));
    final gapS = gapMs * 0.001;

    final n = (duration * sampleRate).floor();
    final fadeIn = math.max(1, (fadeInMs * 0.001 * sampleRate).floor());
    final fadeInS = fadeIn / sampleRate;
    final out = Float32List(n);

    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;

      final s1 =
          _dampedSweepMode(
            t,
            0.52 * firstGain,
            560.0 * ps,
            350.0 * ps,
            0.009 * ds,
            0.014 * ds,
            0.2,
          ) +
          _dampedSweepMode(
            t,
            0.22 * firstGain,
            920.0 * ps,
            780.0 * ps,
            0.003 * ds,
            0.004 * ds,
            1.1,
          );

      final t2 = t - gapS;
      var s2 = 0.0;
      if (t2 >= 0.0) {
        s2 =
            _dampedSweepMode(
              t2,
              0.58 * secondGain,
              330.0 * ps,
              155.0 * ps,
              0.018 * ds,
              0.026 * ds,
              0.4,
            ) +
            _dampedSweepMode(
              t2,
              0.22 * subGain,
              125.0 * ps,
              42.0 * ps,
              0.032 * ds,
              0.055 * ds,
              0.9,
            );
        if (t2 < fadeInS) s2 *= t2 / fadeInS;
      }

      var s = _softClip(s1 + s2, drive);
      if (i < fadeIn) s *= i / fadeIn;
      out[i] = s;
    }

    return out;
  }

  /// Generates Success D: warm, crafted wooden-glass bloom (root -> fifth -> add9/octave halo).
  static Float32List synthSuccess({
    double? duration,
    int sampleRate = defaultSampleRate,
    double pitchScale = 0.79,
    double decayScale = 1.55,
    double gapMs = 88.0,
    double firstGain = 0.72,
    double secondGain = 0.92,
    double sparkleGain = 0.42,
    double drive = 1.08,
    double fadeInMs = 4.5,
    double humanize = 0.0,
    int? seed,
  }) {
    final rng = math.Random(seed);
    final ps =
        pitchScale * (1.0 + ((rng.nextDouble() * 2.0 - 1.0) * 0.01 * humanize));
    final ds =
        decayScale * (1.0 + ((rng.nextDouble() * 2.0 - 1.0) * 0.03 * humanize));
    final gapS = gapMs * 0.001;

    final root = 523.25 * ps;
    final maj3 = root * 1.25;
    final fifth = root * 1.5;
    final octave = root * 2.0;

    final totalDuration =
        duration ?? math.max(1.20, 2.6 * gapS + 5.5 * 0.175 * ds);
    final n = (totalDuration * sampleRate).floor();
    final fadeOut = math.max(1, (0.055 * sampleRate).floor());
    final velvetS = math.max(0.001, fadeInMs * 0.001);
    final out = Float32List(n);

    double velvetNote(
      double tLocal,
      double amp,
      double freq,
      double tauAmp, {
      double mallet = 0.0,
      bool shimmer = false,
    }) {
      if (tLocal < 0.0) return 0.0;
      final atk = tLocal >= velvetS
          ? 1.0
          : 0.5 * (1.0 - math.cos(math.pi * tLocal / velvetS));
      final env = atk * math.exp(-tLocal / math.max(tauAmp, 1e-4));
      var sig = math.sin(2.0 * math.pi * freq * tLocal);
      if (shimmer) {
        sig =
            0.65 * sig +
            0.35 * math.sin(2.0 * math.pi * (freq * 1.0022) * tLocal + 0.3);
      }
      final warm =
          0.16 *
          math.exp(-tLocal / math.max(tauAmp * 0.40, 1e-4)) *
          math.sin(2.0 * math.pi * (freq * 2.0) * tLocal);
      final tap = mallet > 0.0
          ? mallet *
                math.exp(-tLocal / 0.006) *
                math.sin(2.0 * math.pi * (freq * 2.98) * tLocal)
          : 0.0;
      return amp * (env * (sig + warm) + atk * tap);
    }

    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      final s1 =
          velvetNote(t, 0.36 * firstGain, root, 0.095 * ds, mallet: 0.14) +
          velvetNote(t, 0.14 * firstGain, root * 0.5, 0.055 * ds);
      final s2 = velvetNote(
        t - 0.80 * gapS,
        0.38 * firstGain,
        maj3,
        0.115 * ds,
        mallet: 0.11,
      );
      final s3 = velvetNote(
        t - 1.60 * gapS,
        0.40 * secondGain,
        fifth,
        0.145 * ds,
        mallet: 0.10,
        shimmer: true,
      );
      final t4 = t - 2.45 * gapS;
      final s4 =
          velvetNote(
            t4,
            0.44 * secondGain,
            octave,
            0.175 * ds,
            mallet: 0.09,
            shimmer: true,
          ) +
          velvetNote(
            t4,
            0.16 * sparkleGain,
            fifth * 2.0,
            0.160 * ds,
            shimmer: true,
          ) +
          velvetNote(
            t4,
            0.14 * sparkleGain,
            maj3 * 2.0,
            0.140 * ds,
            shimmer: true,
          );

      var s = _softClip(s1 + s2 + s3 + s4, drive);
      if (i >= n - fadeOut) s *= (n - 1 - i) / fadeOut;
      out[i] = s;
    }

    return out;
  }

  /// Generates Attention F: triple Tap A knock ("knock knock knock") with slight upward accent.
  static Float32List synthAttention({
    double gapMs = 135.0,
    int sampleRate = defaultSampleRate,
    double pitchScale = 0.76,
    double decayScale = 0.58,
    double humanize = 0.25,
    int? seed = 42,
  }) {
    final gapS = gapMs * 0.001;
    final totalSamples = ((2.0 * gapS + 0.18) * sampleRate).floor();
    final buf = Float32List(totalSamples);
    final specs = <(double, double, double)>[
      (0.0, 0.84, pitchScale * 0.99),
      (gapS, 0.94, pitchScale * 1.00),
      (2.0 * gapS, 1.04, pitchScale * 1.02),
    ];

    for (var k = 0; k < specs.length; k++) {
      final (offsetS, gain, p) = specs[k];
      final hit = synthTap(
        sampleRate: sampleRate,
        pitchScale: p,
        decayScale: decayScale,
        humanize: humanize,
        seed: seed == null ? null : seed + k,
      );
      final idx0 = (offsetS * sampleRate).floor();
      for (var j = 0; j < hit.length; j++) {
        final idx = idx0 + j;
        if (idx >= 0 && idx < buf.length) {
          buf[idx] += hit[j] * gain;
        }
      }
    }

    var peak = 0.0;
    for (final v in buf) {
      if (v.abs() > peak) peak = v.abs();
    }
    if (peak > 0.98) {
      final scale = 0.95 / peak;
      for (var i = 0; i < buf.length; i++) {
        buf[i] *= scale;
      }
    }
    return buf;
  }

  /// Generates Error E: unmistakable tactile failure — two crisp, tense descending knocks
  /// followed by a heavier, longer sinking hit with minor-second + tritone dissonance.
  static Float32List synthError({
    double? duration,
    int sampleRate = defaultSampleRate,
    double pitchScale = 0.60,
    double decayScale = 0.85,
    double gapMs = 140.0,
    double bodyGain = 0.90,
    double tensionGain = 1.15,
    double subGain = 1.05,
    double drive = 1.55,
    double fadeInMs = 0.35,
    double humanize = 0.0,
    int? seed,
  }) {
    final rng = math.Random(seed);
    final ps =
        pitchScale *
        (1.0 + ((rng.nextDouble() * 2.0 - 1.0) * 0.015 * humanize));
    final ds =
        decayScale * (1.0 + ((rng.nextDouble() * 2.0 - 1.0) * 0.04 * humanize));
    final gapS = gapMs * 0.001;

    final totalDuration =
        duration ?? math.max(0.58, 2.0 * gapS + 5.5 * 0.075 * ds);
    final n = (totalDuration * sampleRate).floor();
    final fadeIn = math.max(1, (fadeInMs * 0.001 * sampleRate).floor());
    final fadeOut = math.max(1, (0.022 * sampleRate).floor());
    final fadeInS = fadeIn / sampleRate;
    final out = Float32List(n);

    double failHit(
      double tLocal,
      double weight,
      double pitchMult,
      double tailMult, {
      double sink = 0.0,
    }) {
      if (tLocal < 0.0) return 0.0;
      final base = 205.0 * ps * pitchMult;
      final endBase = base * (1.0 - sink);
      final ta = 0.032 * ds * tailMult;
      var h =
          _dampedSweepMode(
            tLocal,
            0.52 * bodyGain * weight,
            base * 1.08,
            endBase,
            sink > 0 ? 0.012 : 0.005,
            ta,
            0.0,
          ) +
          _dampedSweepMode(
            tLocal,
            0.22 * tensionGain * weight,
            base * 1.062 * 1.04,
            endBase * 1.062,
            sink > 0 ? 0.014 : 0.006,
            ta * 0.92,
            0.5,
          ) +
          _dampedSweepMode(
            tLocal,
            0.20 * tensionGain * weight,
            base * 1.414 * 1.03,
            endBase * 1.414,
            sink > 0 ? 0.012 : 0.005,
            ta * 0.80,
            1.1,
          ) +
          _dampedSweepMode(
            tLocal,
            0.26 * subGain * weight,
            base * 0.55,
            endBase * 0.36,
            sink > 0 ? 0.035 : 0.018,
            ta * 1.15,
            0.3,
          );
      if (tLocal < fadeInS) h *= tLocal / fadeInS;
      return h;
    }

    for (var i = 0; i < n; i++) {
      final t = i / sampleRate;
      var s =
          failHit(t, 0.82, 1.18, 0.85) +
          failHit(t - gapS, 0.90, 1.05, 0.90, sink: 0.02) +
          failHit(t - 2.0 * gapS, 1.08, 0.78, 2.35, sink: 0.10);
      s = _softClip(s, drive);
      if (i < fadeIn) s *= i / fadeIn;
      if (i >= n - fadeOut) s *= (n - 1 - i) / fadeOut;
      out[i] = s;
    }

    return out;
  }

  /// Encodes mono float samples [-1, 1] as a standard 16-bit PCM WAV byte buffer.
  static Uint8List encodeWav(
    Float32List samples, {
    int sampleRate = defaultSampleRate,
  }) {
    final dataLength = samples.length * 2;
    final bytes = ByteData(44 + dataLength);

    void writeAscii(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        bytes.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeAscii(0, 'RIFF');
    bytes.setUint32(4, 36 + dataLength, Endian.little);
    writeAscii(8, 'WAVE');
    writeAscii(12, 'fmt ');
    bytes.setUint32(16, 16, Endian.little); // PCM chunk size
    bytes.setUint16(20, 1, Endian.little); // PCM format
    bytes.setUint16(22, 1, Endian.little); // mono
    bytes.setUint32(24, sampleRate, Endian.little);
    bytes.setUint32(28, sampleRate * 2, Endian.little); // byte rate
    bytes.setUint16(32, 2, Endian.little); // block align
    bytes.setUint16(34, 16, Endian.little); // bits per sample
    writeAscii(36, 'data');
    bytes.setUint32(40, dataLength, Endian.little);

    var offset = 44;
    for (var i = 0; i < samples.length; i++, offset += 2) {
      final s = samples[i].clamp(-1.0, 1.0);
      final pcm = (s * 32767.0).round().clamp(-32767, 32767);
      bytes.setInt16(offset, pcm, Endian.little);
    }

    return bytes.buffer.asUint8List();
  }
}
