import 'dart:io';
import 'dart:math';

import 'generate_filters.dart' show lufs, readWav, writeWav24;

/// Brings every chord to -25 LUFS, the level of intervals and tuning: the
/// recordings were about 8 dB lower (-29 to -39), so the listener had to
/// turn the volume up when changing practice.
///
/// Only gain, never a limiter; stops if a peak would pass -1 dBFS. Rewrites
/// the masters in place and can run again without changing anything. Then:
///   dart run tools/compress_audio.dart
const target = -25.0;
const folders = [
  'audio_masters/musical/chords_min_maj',
  'audio_masters/musical/chords_maj7_min7_dom7',
  'audio_masters/musical/triadas_inversiones',
  'audio_masters/musical/inversiones_chords',
];

void main() {
  var changed = 0, worst = -100.0;
  for (final folder in folders) {
    final files = [
      for (final f in Directory(folder).listSync())
        if (f is File && f.path.toLowerCase().endsWith('.wav')) f.path,
    ]..sort();
    for (final path in files) {
      final wav = readWav(path);
      final gainDb = target - lufs(wav.channels, wav.rate);
      var peak = 0.0;
      for (final c in wav.channels) {
        for (final v in c) {
          peak = max(peak, v.abs());
        }
      }
      final peakDb = 20 * log(peak) / ln10 + gainDb;
      worst = max(worst, peakDb);
      if (peakDb > -1) {
        stderr.writeln('$path pasaría de -1 dBFS ($peakDb).');
        exit(1);
      }
      if (gainDb.abs() < 0.05) continue;
      final gain = pow(10, gainDb / 20).toDouble();
      for (final c in wav.channels) {
        for (var i = 0; i < c.length; i++) {
          c[i] *= gain;
        }
      }
      writeWav24(path, wav.channels, wav.rate);
      changed++;
    }
  }
  stdout.writeln(
    'Acordes a $target LUFS: $changed cambiados. '
    'Pico más alto: ${worst.toStringAsFixed(1)} dBFS.',
  );
}
