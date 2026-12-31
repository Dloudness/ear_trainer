import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'generate_eq_practice.dart' show Move, apply;
import 'generate_filters.dart'
    show
        Kind,
        butterworth,
        changeClip,
        changeIntro,
        changeTag,
        changeWindow,
        fade,
        lufs,
        readWav,
        writeWav24;

/// EQ Inicial, heard in a single play (30 Dec 2026, like the first promo
/// video): the sound starts as it is, something changes and it comes back.
/// One question, "¿Qué cambió?", and four answers that name the EQ move:
/// low cut, high cut, resonance in the mids or resonance in the highs.
///
/// Ten sounds, two exercises each, never with the same answer. Everything
/// is above 300 Hz so a phone speaker plays it. The loudness
/// is evened out. Masters go to
/// audio_masters/eq/eq_initial/. Then: dart run tools/compress_audio.dart
const catalogPath = 'assets/data/exercises.json';
const dir = 'eq_initial';
const idPrefix = 'EQ_CHANGE_';

/// Fragments whose own level stays even (measured): a song or a piano that
/// grows by itself would be mistaken for a change of volume.
const sounds = <String, (String, String, double, double)>{
  // tag: (file, how it is named, from second, seconds)
  'salsa': ('source/music_instrumental_01', 'la salsa', 0, 10),
  'guitar': ('source/guitar_acoustic_01', 'la guitarra', 0, 10),
  'strings_epic': ('music/music_epic_strings_01', 'las cuerdas', 4.75, 10),
  'strings_tension': ('music/strings_tesion_01', 'las cuerdas', 5, 8),
  'voice': ('source/voice_narration_01', 'la voz', 0, 10),
  'voz_mujer1': ('recordings/voz_mujer1_dji_10cm', 'la voz', 0, 10),
  'voz_en_hombre1': ('recordings/voz_en_hombre1_vctk', 'la voz', 0, 10),
  'voz_en_hombre2': ('recordings/voz_en_hombre2_vctk', 'la voz', 0, 10),
  'voz_en_mujer1': ('recordings/voz_en_mujer1_vctk', 'la voz', 0, 10),
  'voz_en_mujer2': ('recordings/voz_en_mujer2_vctk', 'la voz', 0, 10),
};

/// (answer, sound, free without an account)
const plan = [
  ('low_cut', 'salsa', true),
  ('mid_peak', 'guitar', true),
  ('high_cut', 'voz_en_hombre2', true),
  ('high_peak', 'voz_en_mujer1', true),
  ('low_cut', 'voz_mujer1', true),
  ('high_cut', 'strings_tension', true),
  ('mid_peak', 'salsa', false),
  ('high_peak', 'voz_en_hombre1', false),
  ('low_cut', 'strings_epic', false),
  ('high_cut', 'voice', false),
  ('mid_peak', 'voz_en_mujer1', false),
  ('high_peak', 'strings_tension', false),
  ('low_cut', 'voz_en_hombre1', false),
  ('high_cut', 'guitar', false),
  ('mid_peak', 'voz_en_mujer2', false),
  ('high_peak', 'voz_en_hombre2', false),
  ('low_cut', 'voice', false),
  ('high_cut', 'voz_mujer1', false),
  ('mid_peak', 'strings_epic', false),
  ('high_peak', 'voz_en_mujer2', false),
];

const answers = [
  ('low_cut', 'Corte de graves'),
  ('high_cut', 'Corte de agudos'),
  ('mid_peak', 'Resonancia en medios'),
  ('high_peak', 'Resonancia en agudos'),
];

String explain(String answer, String what) => switch (answer) {
  'low_cut' =>
    'Era un corte de graves en $what: pierde peso y cuerpo, y suena delgado, como en una radio pequeña.',
  'high_cut' =>
    'Era un corte de agudos en $what: pierde brillo y detalle, y suena opaco, como detrás de una pared.',
  'mid_peak' =>
    'Era una resonancia en los medios de $what: una zona sobresale y suena hueca o nasal, como dentro de una caja.',
  _ =>
    'Era una resonancia en los agudos de $what: una zona sobresale y suena punzante, como un silbido.',
};

void main() {
  final exercises = <Map<String, dynamic>>[];
  Directory('audio_masters/eq/$dir').createSync(recursive: true);
  var worst = -99.0;

  List<Float64List> level(List<Float64List> audio, int rate, double target) {
    final shaped = [for (final c in audio) fade(Float64List.fromList(c), rate)];
    final gain = pow(10, (target - lufs(shaped, rate)) / 20).toDouble();
    var peak = 0.0;
    for (final c in shaped) {
      for (var i = 0; i < c.length; i++) {
        c[i] *= gain;
        peak = max(peak, c[i].abs());
      }
    }
    final db = 20 * log(peak) / ln10;
    worst = max(worst, db);
    if (db > -1) {
      stderr.writeln('Un audio supera -1 dBFS ($db). Baja el nivel.');
      exit(1);
    }
    return shaped;
  }

  for (final (index, (answer, sound, free)) in plan.indexed) {
    final (file, what, from, seconds) = sounds[sound]!;
    final wav = readWav('audio_masters/$file.wav');
    final start = (from * wav.rate).round();
    final n = min((seconds * wav.rate).round(), wav.channels[0].length - start);
    final source = [
      for (final c in wav.channels)
        Float64List.sublistView(c, start, start + n),
    ];
    List<Float64List> through(Float64List Function(Float64List) f) => [
      for (final c in source) f(c),
    ];
    final changed = through(
      (c) => switch (answer) {
        'low_cut' => butterworth(c, wav.rate, Kind.hpf, 400, 4),
        'high_cut' => butterworth(c, wav.rate, Kind.lpf, 1200, 4),
        'mid_peak' => apply(c, wav.rate, const Move('bell', 900, 14, 4)),
        _ => apply(c, wav.rate, const Move('bell', 4000, 14, 4)),
      },
    );
    final window = changeWindow(sound, n / wav.rate);
    final name = 'initial_${(index + 1).toString().padLeft(2, '0')}';
    writeWav24(
      'audio_masters/eq/$dir/$name.wav',
      changeClip(
        level(source, wav.rate, -24),
        level(changed, wav.rate, -24),
        wav.rate,
        window,
      ),
      wav.rate,
    );
    exercises.add({
      'id': '$idPrefix${(index + 1).toString().padLeft(2, '0')}',
      'module': 'ecualizacionFrecuencias',
      'type': 'eq_change',
      'audio': {'source': 'asset', 'path': 'assets/eq/$dir/$name.m4a'},
      'intro': changeIntro.replaceFirst('el ajuste', 'un cambio'),
      'question': '¿Qué cambió?',
      'options': [
        for (final (id, label) in answers) {'id': id, 'label': label},
      ],
      'correct': answer,
      'difficulty': 'beginner',
      'explanation': explain(answer, what),
      'tags': {
        'skill': 'change',
        'source': 'initial',
        'material': sound,
        'drill': 'move',
        'ordered': 'true',
        'change': changeTag(window),
      },
      'access': free ? 'free' : 'account',
    });
  }

  final catalog =
      jsonDecode(File(catalogPath).readAsStringSync()) as Map<String, dynamic>;
  final list = (catalog['exercises'] as List).cast<Map<String, dynamic>>();
  list.removeWhere((e) => (e['id'] as String).startsWith(idPrefix));
  list.addAll(exercises);
  File(catalogPath).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(catalog)}\n',
  );
  stdout.writeln(
    'EQ Inicial: ${exercises.length} ejercicios. Pico máximo: '
    '${worst.toStringAsFixed(1)} dBFS. Ahora: dart run tools/compress_audio.dart',
  );
}
