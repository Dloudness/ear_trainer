import 'dart:io';
import 'dart:math' as math;

import 'audio_kit.dart';

/// Renders short piano and guitar phrases with real dynamics (loud and
/// soft notes, natural decays) from the owner's recorded notes, as source
/// material for "¿Natural o comprimida?" in Diseño sonoro. The notes come
/// level-matched, so each one gets an explicit gain: accents near 0 dB,
/// soft notes 12-16 dB lower.
///
///   dart run tools/render_dynamic_phrases.dart E:/ear_trainer_grabaciones
///
/// Writes audio_masters/recordings/rec_{piano,guitar}_dyn_NN.wav (mono,
/// -25 LUFS). generate_sound_design.dart reads them from there, so it does
/// not need the recordings folder.
void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('Uso: dart run tools/render_dynamic_phrases.dart <carpeta>');
    exit(64);
  }
  const outDir = 'audio_masters/recordings';
  Directory(outDir).createSync(recursive: true);
  final rng = math.Random(20261201);
  final piano = Instrument.load(
    'piano',
    'piano',
    '${args[0]}/piano_notas',
    48,
    84,
    bass: 48,
    chord: 57,
    melody: 67,
    strumMs: 0,
  );
  final guitar = Instrument.load(
    'guitar',
    'guitarra',
    '${args[0]}/guitarra_notas',
    40,
    76,
    bass: 40,
    chord: 52,
    melody: 59,
    strumMs: 18,
  );
  double db(double v) => math.pow(10, v / 20).toDouble();

  // Each phrase: (start s, notes, hold s, gain dB). Chords are lists of
  // MIDI notes; a melody note is a one-note list.
  final pianoPhrases = <List<(double, List<int>, double, double)>>[
    [
      (0.0, [48, 55, 64], 1.6, 0),
      (0.8, [67], 0.4, -14),
      (1.2, [69], 0.4, -12),
      (1.6, [71], 0.4, -15),
      (2.0, [53, 57, 72], 1.8, -1),
      (3.0, [74], 0.4, -13),
      (3.4, [76], 0.9, -4),
      (4.4, [55, 59, 74], 2.2, -16),
    ],
    [
      (0.0, [57, 64, 72], 2.0, -2),
      (0.5, [76], 0.5, -15),
      (1.0, [74], 0.5, -14),
      (1.5, [72], 0.5, -16),
      (2.0, [53, 60, 69], 2.0, 0),
      (2.5, [72], 0.5, -13),
      (3.0, [77], 1.0, -3),
      (4.2, [55, 62, 71], 2.2, -14),
    ],
    [
      (0.0, [67], 0.35, -3),
      (0.35, [69], 0.35, -15),
      (0.7, [71], 0.35, -14),
      (1.05, [72], 0.7, -1),
      (1.0, [48, 52, 55], 2.0, -12),
      (2.0, [74], 0.35, -16),
      (2.35, [72], 0.35, -15),
      (2.7, [71], 0.7, -2),
      (3.0, [50, 55, 59], 2.6, -13),
    ],
  ];
  final guitarPhrases = <List<(double, List<int>, double, double)>>[
    [
      (0.0, [40, 47, 52, 55, 59, 64], 1.0, 0),
      (1.0, [52, 55, 59], 0.5, -14),
      (1.5, [52, 55, 59], 0.5, -15),
      (2.0, [45, 52, 57, 60, 64], 1.0, -1),
      (3.0, [57, 60, 64], 0.5, -13),
      (3.5, [57, 60, 64], 0.5, -16),
      (4.0, [43, 50, 55, 59, 62, 67], 2.0, -2),
    ],
    [
      (0.0, [45, 52, 57, 60, 64], 1.5, -1),
      (1.5, [64], 0.4, -14),
      (1.9, [62], 0.4, -15),
      (2.3, [60], 0.4, -13),
      (2.7, [41, 48, 53, 57, 60], 1.5, 0),
      (4.2, [59], 0.4, -16),
      (4.6, [40, 47, 52, 56, 59, 64], 2.0, -3),
    ],
  ];

  void render(
    Instrument instrument,
    List<(double, List<int>, double, double)> phrase,
    String path,
  ) {
    final mix = Mix();
    for (final (t, notes, hold, gain) in phrase) {
      if (notes.length == 1) {
        mix.add(instrument.note(notes.first, rng, 0), t, hold, db(gain));
      } else {
        instrument.chordAt(mix, notes, t, hold, db(gain) * 0.6, rng);
      }
    }
    mix.write(path);
    stdout.writeln(
      '$path: pico '
      '${(20 * math.log(peaks[path]!) / math.ln10).toStringAsFixed(1)} dBFS',
    );
  }

  for (final (k, phrase) in pianoPhrases.indexed) {
    render(piano, phrase, '$outDir/rec_piano_dyn_${k + 1}.wav');
  }
  for (final (k, phrase) in guitarPhrases.indexed) {
    render(guitar, phrase, '$outDir/rec_guitar_dyn_${k + 1}.wav');
  }
}
