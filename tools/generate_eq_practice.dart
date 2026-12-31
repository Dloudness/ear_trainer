import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'generate_filters.dart'
    show
        Kind,
        Wav,
        butterworth,
        cutoffExplanation,
        mixedOptions,
        changeClip,
        changeIntro,
        changeTag,
        changeWindow,
        fade,
        hz,
        lufs,
        readWav,
        runSection,
        writeWav24;

/// Builds three EQ Avanzado practices on real material (salsa, music,
/// narration voice and acoustic guitar), all by code:
///
/// * Shelves (tags.source = shelf): low and high shelves.
///   1 Básico: what changed? (more/less lows, more/less highs, ±6 dB)
///   2 Intermedio: how much? (±3, ±6, ±9 dB)
///   3 Profesional: where does the shelf start? (+6 dB)
/// * Resonancias (resonance): one narrow, strong peak (+12 dB, Q 8), like a
///   room or a body that rings.
///   1 Básico: lows, mids or highs?  2 Intermedio: by octaves.
///   3 Profesional: by third octaves.
/// * Problemas de voz y guitarra (problem): typical tonal problems.
///   1 Básico: which of two clear opposites?  2 Intermedio: which of four?
///   3 Profesional: where is the excess? (octaves, +6 or +9 dB)
///
/// Only ONE variable changes per exercise. Each file is heard in a single
/// play (changeClip): the original, the move comes in, the original again.
/// Every version is at -24 LUFS (a +9 dB high shelf at -23 peaked above -1 dBFS), so loudness
/// never gives the answer away. Masters go to
/// audio_masters/eq/eq_{shelves|resonances|problems}/. Then run:
///   dart run tools/compress_audio.dart
const catalogPath = 'assets/data/exercises.json';
const module = 'ecualizacionFrecuencias';
const targetLufs = -24.0;
const idPrefixes = ['EQ_SHELF_', 'EQ_RES_', 'EQ_PROB_'];

class Material {
  const Material(this.id, this.path, this.seconds, this.label, {this.from = 0});
  final String id, path, label;
  final double seconds, from;
}

const salsa = Material(
  'salsa',
  'audio_masters/source/music_instrumental_01.wav',
  10,
  'la salsa',
);

/// An even fragment: a song that grows by itself hides the change.
const music = Material(
  'strings_epic',
  'audio_masters/music/music_epic_strings_01.wav',
  10,
  'las cuerdas',
  from: 4.75,
);
const voice = Material(
  'voice',
  'audio_masters/source/voice_narration_01.wav',
  10,
  'la voz',
);

/// Everyone who speaks in Resonancias and Problemas (30 Dec 2026): the
/// exercises are shared among them. The English ones come from the VCTK
/// corpus (CC BY 4.0, see recordings/voz_en_vctk.txt): only the sound is
/// judged here, so the language does not matter.
const speakers = [
  voice,
  Material(
    'voz_mujer1',
    'audio_masters/recordings/voz_mujer1_dji_10cm.wav',
    10,
    'la voz',
  ),
  Material(
    'voz_en_hombre1',
    'audio_masters/recordings/voz_en_hombre1_vctk.wav',
    10,
    'la voz',
  ),
  Material(
    'voz_en_mujer1',
    'audio_masters/recordings/voz_en_mujer1_vctk.wav',
    10,
    'la voz',
  ),
  Material(
    'voz_en_hombre2',
    'audio_masters/recordings/voz_en_hombre2_vctk.wav',
    10,
    'la voz',
  ),
  Material(
    'voz_en_mujer2',
    'audio_masters/recordings/voz_en_mujer2_vctk.wav',
    10,
    'la voz',
  ),
];

/// Shares the exercises of one practice among [speakers]: the one with the
/// fewest in this level (then in the practice) goes next, and nobody
/// repeats an answer in the practice while someone else is available.
class Casting {
  Casting({this.narrow = false});

  /// For resonances: skip whoever has little of that zone just while the
  /// change sounds (measured), because there the peak would not be heard.
  final bool narrow;
  static const _weak = {
    'voice': [(350, 550)],
    'voz_mujer1': [(600, 1100), (1500, 5000)],
    'voz_en_hombre1': [(600, 1700), (2400, 2600)],
    'voz_en_mujer1': [(240, 260), (5500, 9000)],
    'voz_en_hombre2': [(3000, 3700), (5500, 6500)],
    'voz_en_mujer2': [(3000, 4500)],
  };

  final _level = <String, int>{}, _total = <String, int>{};
  final _answers = <String>{};

  Material pick(int level, String answer, Move move) {
    // Under 200 Hz a woman's voice has little to resonate, and the second
    // English woman has the least energy in the esses.
    bool suits(Material m) =>
        !(narrow &&
            move.type == 'bell' &&
            (_weak[m.id] ?? const []).any(
              (z) => move.freq >= z.$1 && move.freq <= z.$2,
            )) &&
        !(move.type == 'bell' &&
            (move.freq < 200 && m.id.contains('mujer') ||
                move.freq >= 6000 && m.id == 'voz_en_mujer2'));
    int cost(Material m) =>
        (_answers.contains('$answer/${m.id}') ? 10000 : 0) +
        100 * (_level['$level/${m.id}'] ?? 0) +
        (_total[m.id] ?? 0);
    final chosen = speakers
        .where(suits)
        .reduce((a, b) => cost(b) < cost(a) ? b : a);
    _level.update('$level/${chosen.id}', (n) => n + 1, ifAbsent: () => 1);
    _total.update(chosen.id, (n) => n + 1, ifAbsent: () => 1);
    _answers.add('$answer/${chosen.id}');
    return chosen;
  }
}

const guitar = Material(
  'guitar',
  'audio_masters/source/guitar_acoustic_01.wav',
  10,
  'la guitarra',
);

/// One EQ move: [type] is bell, lowshelf, highshelf, or a 12 dB/oct cut
/// (hpf, lpf).
class Move {
  const Move(this.type, this.freq, this.gain, [this.q = 0.707]);
  final String type;
  final int freq;
  final double gain, q;

  String get token =>
      '${type}_${freq}_${gain >= 0 ? 'p' : 'm'}${gain.abs().round()}'
      '${type == 'bell' ? '_q${(q * 10).round()}' : ''}';
}

void main() {
  final exercises = <Map<String, dynamic>>[];
  final report = <String>[];

  final cache = <String, Wav>{};
  final cleans = <String, List<Float64List>>{};
  final written = <String>{};
  Wav load(Material material) => cache.putIfAbsent(material.id, () {
    final w = readWav(material.path);
    final start = (material.from * w.rate).round();
    final n = min(
      (material.seconds * w.rate).round(),
      w.channels[0].length - start,
    );
    return Wav(w.rate, [
      for (final c in w.channels) Float64List.sublistView(c, start, start + n),
    ]);
  });
  (double, double) window(Material material) {
    final wav = load(material);
    return changeWindow(material.id, wav.channels[0].length / wav.rate);
  }

  /// [material], through [move] if any, at the common loudness.
  List<Float64List> level(Material material, Move? move) {
    final wav = load(material);
    final name = '${move?.token ?? 'reference'}_${material.id}';
    final shaped = [
      for (final c in wav.channels)
        fade(
          Float64List.fromList(move == null ? c : apply(c, wav.rate, move)),
          wav.rate,
        ),
    ];
    final loud = lufs(shaped, wav.rate);
    final gain = pow(10, (targetLufs - loud) / 20).toDouble();
    var peak = 0.0;
    for (final c in shaped) {
      for (var i = 0; i < c.length; i++) {
        c[i] *= gain;
        peak = max(peak, c[i].abs());
      }
    }
    final peakDb = 20 * log(peak) / ln10;
    report.add('$name: pico ${peakDb.toStringAsFixed(1)} dBFS');
    if (peakDb > -1) {
      stderr.writeln('$name supera -1 dBFS ($peakDb). Baja targetLufs.');
      exit(1);
    }
    return shaped;
  }

  /// Writes the single-play file of [move] on [material] into [dir] (once)
  /// and returns the app path (.m4a).
  String render(String dir, Material material, Move move) {
    final name = 'change_${move.token}_${material.id}_01';
    final appPath = 'assets/eq/$dir/$name.m4a';
    if (!written.add(name + dir)) return appPath;
    final rate = load(material).rate;
    Directory('audio_masters/eq/$dir').createSync(recursive: true);
    writeWav24(
      'audio_masters/eq/$dir/$name.wav',
      changeClip(
        cleans.putIfAbsent(material.id, () => level(material, null)),
        level(material, move),
        rate,
        window(material),
      ),
      rate,
    );
    return appPath;
  }

  Map<String, dynamic> exercise({
    required String id,
    required String source,
    required String dir,
    required Material material,
    required Move move,
    required int level,
    required String drill,
    required String question,
    required List<(String, String)> options,
    required String correct,
    required String explanation,
    required String tip,
    bool ordered = true,
    Map<String, String> tags = const {},
  }) => {
    'id': id,
    'module': module,
    'type': 'eq_band',
    'audio': {'source': 'asset', 'path': render(dir, material, move)},
    'intro': changeIntro,
    'question': question,
    'options': [
      for (final (optionId, label) in options) {'id': optionId, 'label': label},
    ],
    'correct': correct,
    'difficulty': const ['beginner', 'intermediate', 'advanced'][level - 1],
    'explanation': explanation,
    'tip': tip,
    'tags': {
      'skill': source,
      'source': source,
      'material': material.id,
      'level': '$level',
      'drill': drill,
      if (ordered) 'ordered': 'true',
      'change': changeTag(window(material)),
      'type': move.type,
      'frequency': '${move.freq}',
      'gain': '${move.gain.round()}',
      ...tags,
    },
    'access': 'free',
  };

  // ------------------------------------------------------------- shelves
  String shelfLabel(String type, double gain) =>
      '${gain > 0 ? 'Más' : 'Menos'} ${type == 'lowshelf' ? 'graves' : 'agudos'}';
  String gainLabel(double g) => '${g > 0 ? '+' : '−'}${g.abs().round()} dB';

  for (final m in [salsa, music]) {
    final src = m.id.toUpperCase();
    // L1: what changed?
    for (final (type, freq) in [
      ('lowshelf', 120),
      ('lowshelf', 250),
      ('highshelf', 4000),
      ('highshelf', 8000),
    ]) {
      for (final gain in [6.0, -6.0]) {
        final move = Move(type, freq, gain);
        exercises.add(
          exercise(
            id: 'EQ_SHELF_L1_${move.token.toUpperCase()}_$src',
            source: 'shelf',
            dir: 'eq_shelves',
            material: m,
            move: move,
            level: 1,
            drill: 'change',
            question: '¿Qué cambió?',
            options: [
              ('lowshelf_p', 'Más graves'),
              ('lowshelf_m', 'Menos graves'),
              ('highshelf_p', 'Más agudos'),
              ('highshelf_m', 'Menos agudos'),
            ],
            correct: '${type}_${gain > 0 ? 'p' : 'm'}',
            explanation:
                '${shelfLabel(type, gain)}: un shelf de ${type == 'lowshelf' ? 'graves' : 'agudos'} '
                'de ${gainLabel(gain)} desde ${hz(freq)}. Un shelf sube o baja todo lo que está '
                '${type == 'lowshelf' ? 'por debajo' : 'por encima'} de esa frecuencia, como un escalón.',
            tip:
                'Compara con el original: ¿cambió el peso (los graves) o el brillo (los agudos)? '
                '¿Hay más o hay menos?',
          ),
        );
      }
    }
    // L2: how much?
    for (final (type, freq) in [('lowshelf', 200), ('highshelf', 5000)]) {
      const gains = [9.0, 6.0, 3.0, -3.0, -6.0, -9.0];
      for (final gain in gains) {
        final move = Move(type, freq, gain);
        final zone = type == 'lowshelf' ? 'graves' : 'agudos';
        exercises.add(
          exercise(
            id: 'EQ_SHELF_L2_${move.token.toUpperCase()}_$src',
            source: 'shelf',
            dir: 'eq_shelves',
            material: m,
            move: move,
            level: 2,
            drill: 'gain',
            question: 'Shelf de $zone en ${hz(freq)}. ¿Cuánto se ajustó?',
            options: [for (final g in gains) ('g${g.round()}', gainLabel(g))],
            correct: 'g${gain.round()}',
            explanation:
                'Era un shelf de $zone de ${gainLabel(gain)} desde ${hz(freq)}. '
                '${gain.abs() == 3
                    ? 'Con 3 dB el cambio es sutil, de los que se hacen al pulir una mezcla.'
                    : gain.abs() == 6
                    ? 'Con 6 dB el cambio es claro sin exagerar.'
                    : 'Con 9 dB el cambio es fuerte: transforma el color de la mezcla.'}',
            tip:
                'Primero decide si subió o bajó; después, si el cambio es sutil (3), claro (6) o fuerte (9).',
          ),
        );
      }
    }
    // L3: where does it start?
    for (final (type, freqs) in [
      ('lowshelf', [100, 200, 400, 800]),
      ('highshelf', [2000, 4000, 8000, 12000]),
    ]) {
      for (final freq in freqs) {
        final move = Move(type, freq, 6);
        final zone = type == 'lowshelf' ? 'graves' : 'agudos';
        exercises.add(
          exercise(
            id: 'EQ_SHELF_L3_${move.token.toUpperCase()}_$src',
            source: 'shelf',
            dir: 'eq_shelves',
            material: m,
            move: move,
            level: 3,
            drill: 'frequency',
            question: 'Shelf de $zone de +6 dB. ¿En qué frecuencia está?',
            options: [for (final f in freqs) ('f$f', hz(f))],
            correct: 'f$freq',
            explanation:
                'El shelf está en ${hz(freq)}. ${shelfWhere(type, freq)}',
            tip: type == 'lowshelf'
                ? 'Cuanto más alto el shelf de graves, más instrumentos engorda: primero el bombo y el bajo, después el piano y las voces.'
                : 'Cuanto más bajo el shelf de agudos, más se ilumina todo: primero el aire de los platillos, después la presencia de las voces.',
          ),
        );
      }
    }
  }

  // ---------------------------------------------------------- resonances
  List<int> nearest(List<int> set, int f) {
    final i = set.indexOf(f);
    final start = (i - 1).clamp(0, set.length - 4);
    return set.sublist(start, start + 4);
  }

  for (final base in [voice, guitar]) {
    final src = base.id.toUpperCase();
    final casting = Casting(narrow: true);
    Map<String, dynamic> res(
      int level,
      String drill,
      int freq,
      String question,
      List<(String, String)> options,
      String correct,
      String explanation, {
      Move? as,
    }) {
      final move = as ?? Move('bell', freq, 12, 8);
      final m = base == voice ? casting.pick(level, correct, move) : base;
      return exercise(
        id:
            'EQ_RES_L${level}_${move.type == 'bell' ? '' : '${move.type.toUpperCase()}_'}$freq'
            '${level == 3 ? '_P${move.gain.round()}' : ''}_$src',
        source: 'resonance',
        dir: 'eq_resonances',
        material: m,
        move: move,
        level: level,
        drill: drill,
        question: question,
        options: options,
        correct: correct,
        explanation: explanation,
        tip: level == 2
            ? 'Primero decide si algo se fue (un corte) o si algo sobresale (una '
                  'resonancia). Después busca en qué zona.'
            : 'Una resonancia es una nota que "silba" o "zumba" por encima del resto. '
                  'Tararéala: si la puedes cantar, ya sabes en qué zona está.',
      );
    }

    // L1: lows, mids or highs?
    for (final (freq, zone) in [
      (150, 'graves'),
      (220, 'graves'),
      (700, 'medios'),
      (1200, 'medios'),
      (3500, 'agudos'),
      (6000, 'agudos'),
    ]) {
      exercises.add(
        res(
          1,
          'zone',
          freq,
          '¿Dónde está la resonancia?',
          const [
            ('graves', 'Resonancia en graves'),
            ('medios', 'Resonancia en medios'),
            ('agudos', 'Resonancia en agudos'),
          ],
          zone,
          'La resonancia está en ${hz(freq)}, en los $zone de ${base.label}: un pico angosto '
              'de +12 dB que hace sonar esa nota por encima del resto.',
        ),
      );
    }
    // L2: a resonance or a cut, and where, by octaves.
    for (final (i, (type, freq))
        in (base == voice
                ? const [
                    ('bell', 125), ('bell', 250), ('bell', 500), //
                    ('bell', 2000), ('bell', 8000), ('hpf', 400), ('lpf', 4000),
                  ]
                : const [
                    ('bell', 125), ('bell', 500), ('bell', 1000), //
                    ('bell', 2000), ('bell', 4000), ('hpf', 400), ('lpf', 2000),
                  ])
            .indexed) {
      final isPeak = type == 'bell';
      exercises.add(
        res(
          2,
          'mixed_octave',
          freq,
          '¿Qué cambió y en qué frecuencia?',
          mixedOptions(type, freq, i + (base == voice ? 0 : 1)),
          '${type}_$freq',
          isPeak
              ? 'Es una resonancia en ${hz(freq)}. ${resonanceWhere(freq)}'
              : 'No era una resonancia: era un corte. '
                    '${cutoffExplanation(Kind.values.byName(type), freq)}',
          as: isPeak ? null : Move(type, freq, 0),
        ),
      );
    }
    // L3: subtle ones. The softer, the wider and the further apart.
    for (final (gain, q, freqs, set, why) in const [
      (
        6.0,
        4.0,
        [400, 630, 1600, 2500],
        [250, 400, 630, 1000, 1600, 2500, 4000],
        'Con 6 dB ya no salta sola: hay que buscarla.',
      ),
      (
        3.0,
        2.0,
        [500, 1000, 2000, 4000],
        [250, 500, 1000, 2000, 4000, 8000],
        'Con 3 dB es sutil: es el tamaño de los ajustes que se hacen al mezclar.',
      ),
      (
        2.0,
        1.4,
        [500, 1000, 2000, 4000],
        [250, 500, 1000, 2000, 4000, 8000],
        'Con 2 dB está cerca del límite de lo que se nota: es oído fino.',
      ),
    ]) {
      // The guitar has little of 400 Hz and 1.6 kHz in this fragment.
      for (final freq
          in gain == 6 && base == guitar
              ? const [250, 630, 1000, 2500]
              : freqs) {
        exercises.add(
          res(
            3,
            'subtle',
            freq,
            'Resonancia de +${gain.round()} dB. ¿En qué frecuencia está?',
            [for (final f in nearest(set, freq)) ('f$f', hz(f))],
            'f$freq',
            'La resonancia está en ${hz(freq)}. $why',
            as: Move('bell', freq, gain, q),
          ),
        );
      }
    }
  }

  // ------------------------------------------------------------ problems
  final problems = <Material, List<Problem>>{
    voice: const [
      Problem(
        'muddy',
        'Embarrada',
        Move('bell', 250, 6, 1.0),
        'le sobran medios graves alrededor de 250 Hz: suena espesa y poco clara',
      ),
      Problem(
        'boxy',
        'Encajonada',
        Move('bell', 500, 6, 1.4),
        'le sobran medios alrededor de 500 Hz: suena como dentro de una caja',
      ),
      Problem(
        'nasal',
        'Nasal',
        Move('bell', 1000, 6, 1.4),
        'le sobra 1 kHz: suena como con la nariz tapada o por teléfono',
      ),
      Problem(
        'sibilant',
        'Sibilante',
        Move('bell', 7000, 7, 2.0),
        'le sobran agudos alrededor de 7 kHz: las eses silban y cansan',
      ),
      Problem(
        'dull',
        'Apagada',
        Move('highshelf', 4000, -8),
        'le faltan agudos desde 4 kHz: suena opaca, como detrás de una tela',
      ),
      Problem(
        'thin',
        'Delgada',
        Move('lowshelf', 250, -8),
        'le faltan graves por debajo de 250 Hz: pierde cuerpo y calidez',
      ),
    ],
    guitar: const [
      Problem(
        'boomy',
        'Retumbante',
        Move('bell', 120, 6, 1.0),
        'le sobran graves alrededor de 120 Hz: la caja de la guitarra retumba',
      ),
      Problem(
        'boxy',
        'Encajonada',
        Move('bell', 500, 6, 1.4),
        'le sobran medios alrededor de 500 Hz: suena como una caja de cartón',
      ),
      Problem(
        'harsh',
        'Chillona',
        Move('bell', 3000, 6, 1.4),
        'le sobra 3 kHz: el ataque de las cuerdas se vuelve áspero',
      ),
      Problem(
        'dull',
        'Apagada',
        Move('highshelf', 4000, -8),
        'le faltan agudos desde 4 kHz: las cuerdas pierden brillo',
      ),
      Problem(
        'thin',
        'Delgada',
        Move('lowshelf', 200, -8),
        'le faltan graves por debajo de 200 Hz: pierde cuerpo',
      ),
    ],
  };
  // Clear opposites for the first level.
  const opposite = {
    'muddy': 'sibilant',
    'boxy': 'thin',
    'nasal': 'dull',
    'sibilant': 'muddy',
    'dull': 'thin',
    'thin': 'dull',
    'boomy': 'harsh',
    'harsh': 'boomy',
  };
  final rng = Random(20261125);
  for (final entry in problems.entries) {
    final m = entry.key, list = entry.value;
    final src = m.id.toUpperCase();
    final who = m == voice ? 'La voz' : 'La guitarra';
    final casting = Casting();
    for (final p in list) {
      final other = list.firstWhere((o) => o.id == opposite[p.id]);
      final pair = [p, other]..shuffle(rng);
      final distractors = [...list]
        ..remove(p)
        ..shuffle(rng);
      final four = [p, ...distractors.take(3)]..shuffle(rng);
      for (final (level, choices) in [(1, pair), (2, four)]) {
        final spoken = m == voice ? casting.pick(level, p.id, p.move) : m;
        exercises.add(
          exercise(
            id: 'EQ_PROB_L${level}_${p.id.toUpperCase()}_$src',
            source: 'problem',
            dir: 'eq_problems',
            material: spoken,
            move: p.move,
            level: level,
            drill: 'problem',
            question: '¿Qué problema aparece en ${m.label}?',
            options: [for (final c in choices) (c.id, c.label)],
            correct: p.id,
            ordered: false,
            explanation: '$who está ${p.label.toLowerCase()}: ${p.why}.',
            tip:
                'Compara con el original y ponle nombre a lo que cambió: '
                '¿sobra algo (embarrada, nasal, chillona…) o falta algo (apagada, delgada)?',
            tags: {'problem': p.id},
          ),
        );
      }
    }
    // L3: where is the excess? (a bell, octaves, +6 or +9 dB)
    final freqs = m == voice
        ? const [250, 500, 1000, 2000, 4000, 8000]
        : const [125, 250, 500, 1000, 2000, 4000];
    for (final freq in freqs) {
      for (final gain in [6.0, 9.0]) {
        final move = Move('bell', freq, gain, 1.4);
        final spoken = m == voice ? casting.pick(3, 'f$freq', move) : m;
        exercises.add(
          exercise(
            id: 'EQ_PROB_L3_${freq}_P${gain.round()}_$src',
            source: 'problem',
            dir: 'eq_problems',
            material: spoken,
            move: move,
            level: 3,
            drill: 'frequency',
            question: 'A ${m.label} le sobra una zona. ¿En qué frecuencia?',
            options: [for (final f in nearest(freqs, freq)) ('f$f', hz(f))],
            correct: 'f$freq',
            explanation:
                'Sobran ${gainLabel(gain)} en ${hz(freq)}. ${problemWhere(m == voice, freq)}',
            tip:
                'Primero nombra el problema (embarrada, nasal, chillona…); '
                'cada nombre corresponde a una zona de frecuencias.',
          ),
        );
      }
    }
  }

  final catalog =
      jsonDecode(File(catalogPath).readAsStringSync()) as Map<String, dynamic>;
  final list = (catalog['exercises'] as List).cast<Map<String, dynamic>>();
  final before = list.length;
  list.removeWhere(
    (e) => idPrefixes.any((p) => (e['id'] as String).startsWith(p)),
  );
  final removed = before - list.length;
  list.addAll(exercises);
  File(catalogPath).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(catalog)}\n',
  );
  final worst = report
      .map(
        (r) =>
            double.parse(RegExp(r'pico (-?[\d.]+)').firstMatch(r)!.group(1)!),
      )
      .reduce(max);
  stdout.writeln('Pico máximo: ${worst.toStringAsFixed(1)} dBFS');
  for (final s in ['shelf', 'resonance', 'problem']) {
    final n = exercises.where((e) => (e['tags'] as Map)['source'] == s).length;
    stdout.writeln('  $s: $n ejercicios');
  }
  stdout.writeln(
    'Retirados: $removed · Conectados: ${exercises.length} · Audios: ${written.length}',
  );
  stdout.writeln('Ahora corre: dart run tools/compress_audio.dart');
}

class Problem {
  const Problem(this.id, this.label, this.move, this.why);
  final String id, label, why;
  final Move move;
}

String shelfWhere(String type, int freq) => switch ((type, freq)) {
  ('lowshelf', 100) => 'Solo engorda los subgraves: el bombo y el bajo.',
  ('lowshelf', 200) => 'Engorda los graves: el bajo y la base del piano.',
  ('lowshelf', 400) =>
    'Ya engorda el cuerpo de casi todo: la mezcla se vuelve pesada.',
  ('lowshelf', 800) =>
    'Llega a los medios: todo suena más grueso y menos claro.',
  ('highshelf', 2000) =>
    'Abarca la presencia: las voces y la percusión se adelantan.',
  ('highshelf', 4000) =>
    'Realza el brillo: platillos y consonantes más definidos.',
  ('highshelf', 8000) => 'Solo el brillo alto: los platillos y el aire.',
  _ => 'Solo el aire: un cambio fino, arriba de todo.',
};

String resonanceWhere(int freq) => switch (freq) {
  125 => 'En los graves: un zumbido grave, como un cuarto que retumba.',
  250 => 'En los medios graves: un zumbido que espesa el sonido.',
  500 => 'En los medios: un tono hueco, como de caja.',
  1000 => 'En los medios: un tono nasal que se queda sonando.',
  2000 => 'En los medios agudos: un tono duro, metálico.',
  4000 => 'En la presencia: un silbido punzante.',
  _ => 'En los agudos: un silbido fino.',
};

String problemWhere(bool isVoice, int freq) => switch (freq) {
  125 => 'Es el retumbe de la caja de la guitarra.',
  250 =>
    isVoice
        ? 'Es la zona que embarra la voz.'
        : 'Es la zona que engorda y embarra la guitarra.',
  500 => 'Es la zona que suena a caja.',
  1000 =>
    isVoice ? 'Es la zona nasal.' : 'Es la zona nasal, con tono de radio.',
  2000 => 'Es la zona dura de los medios agudos.',
  4000 =>
    isVoice
        ? 'Es la presencia: en exceso, chillona.'
        : 'Es el ataque de las cuerdas: en exceso, chillón.',
  _ => 'Es la zona de las eses y el aire.',
};

// ---------------------------------------------------------------- DSP

/// Applies [move] with an RBJ cookbook biquad (bell or shelf).
Float64List apply(Float64List x, int rate, Move move) {
  final a = pow(10, move.gain / 40).toDouble();
  final w = 2 * pi * move.freq / rate;
  final c = cos(w), s = sin(w);
  final List<double> b, d;
  if (move.type == 'hpf' || move.type == 'lpf') {
    return butterworth(x, rate, Kind.values.byName(move.type), move.freq, 2);
  }
  if (move.type == 'bell') {
    final alpha = s / (2 * move.q);
    b = [1 + alpha * a, -2 * c, 1 - alpha * a];
    d = [1 + alpha / a, -2 * c, 1 - alpha / a];
  } else {
    // Shelf slope S = 1.
    final alpha = s / 2 * sqrt(2);
    final r = 2 * sqrt(a) * alpha;
    if (move.type == 'lowshelf') {
      b = [
        a * ((a + 1) - (a - 1) * c + r),
        2 * a * ((a - 1) - (a + 1) * c),
        a * ((a + 1) - (a - 1) * c - r),
      ];
      d = [
        (a + 1) + (a - 1) * c + r,
        -2 * ((a - 1) + (a + 1) * c),
        (a + 1) + (a - 1) * c - r,
      ];
    } else {
      b = [
        a * ((a + 1) + (a - 1) * c + r),
        -2 * a * ((a - 1) + (a + 1) * c),
        a * ((a + 1) + (a - 1) * c - r),
      ];
      d = [
        (a + 1) - (a - 1) * c + r,
        2 * ((a - 1) - (a + 1) * c),
        (a + 1) - (a - 1) * c - r,
      ];
    }
  }
  return runSection(x, [
    b[0] / d[0],
    b[1] / d[0],
    b[2] / d[0],
    d[1] / d[0],
    d[2] / d[0],
  ]);
}
