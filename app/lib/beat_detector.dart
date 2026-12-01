import 'dart:math' as math;
import 'dart:typed_data';

/// Detect attacks in mono, little-endian PCM16. Fixed 20 ms windows make the
/// timing independent of the microphone driver's packet size.
class BeatDetector {
  static const sampleRate = 16000;
  static const _windowSize = sampleRate ~/ 50;

  int _samples = 0, _windows = 0, _lastBeat = -20;
  int? _lowByte;
  double _bass = 0, _squares = 0, _bassSquares = 0;
  double _baseline = 0, _previous = 0;
  double level = 0;
  double sensitivity = .5;
  final tempo = BeatTempo();
  int get audioMs => _windows * 20;
  int? get bpm => tempo.bpmAt(audioMs);

  int add(Uint8List bytes) {
    int beats = 0;
    for (final byte in bytes) {
      final low = _lowByte;
      if (low == null) {
        _lowByte = byte;
        continue;
      }
      _lowByte = null;
      final sample = ((byte << 8) | low).toSigned(16) / 32768;
      // Include bass energy so a kick can stand out beneath vocals.
      _bass += .07 * (sample - _bass);
      _squares += sample * sample;
      _bassSquares += _bass * _bass;
      if (++_samples != _windowSize) continue;
      final rms = math.sqrt(_squares / _windowSize);
      final energy = .45 * rms + math.sqrt(_bassSquares / _windowSize);
      level = (math.sqrt(rms) * 1.8).clamp(0, 1);
      _windows++;
      if (_windows > 5 &&
          _windows - _lastBeat >= 12 &&
          energy >
              math.max(
                .012 * (1.75 - 1.5 * sensitivity),
                _baseline * (1.65 - .6 * sensitivity),
              ) &&
          energy - _previous >
              math.max(
                .004 * (1.75 - 1.5 * sensitivity),
                _baseline * (.18 - .12 * sensitivity),
              )) {
        beats++;
        _lastBeat = _windows;
        tempo.record(audioMs);
      }
      _baseline += .09 * (energy - _baseline);
      _previous = energy;
      _samples = 0;
      _squares = _bassSquares = 0;
    }
    return beats;
  }
}

class BeatTempo {
  int? last;
  final intervals = <int>[];
  void record(int ms) {
    final prior = last;
    last = ms;
    if (prior == null) return;
    final delta = ms - prior;
    if (delta < 250 || delta > 2000) {
      intervals.clear();
      return;
    }
    intervals.add(delta);
    if (intervals.length > 5) intervals.removeAt(0);
  }

  int? bpmAt(int ms) {
    if (intervals.isEmpty || last == null || ms - last! > 2500) return null;
    final sorted = intervals.toList()..sort();
    final middle = sorted.length ~/ 2;
    final period = sorted.length.isOdd
        ? sorted[middle]
        : (sorted[middle - 1] + sorted[middle]) / 2;
    return (60000 / period).round();
  }
}
