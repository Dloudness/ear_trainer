import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'generate_filters.dart' show Wav, lufs, runSection, writeWav24;
import 'generate_sound_design.dart'
    show
        audioHash,
        computerNoise,
        copy,
        cut,
        faded,
        hardClip,
        hex6,
        highShelf,
        hum,
        levelFor,
        loadAt48k,
        lowpass,
        markFreeSamples,
        mixInto,
        musicPieces,
        pad,
        peaking,
        phrases,
        rate,
        recordings,
        saturate,
        voicePath,
        whine;

/// Builds "¿Qué ajustarías en esta toma?" (Diseño sonoro, drill take, three
/// levels), which joins the old "¿Qué le pasa a esta toma?" and "¿Qué
/// ajustarías en esta mezcla?" (7 Dec 2026).
///
/// A voice, alone or over a bed (film music, café, rain), with ONE thing to
/// fix, or nothing. The answers are what a sound person would do. What is
/// heard the most is not always the problem: the music can be right and a
/// hum hide under it, so hearing a bed never gives the answer away.
///
/// * Básico: obvious and audible on a phone speaker.
/// * Intermedio: as on a real set.
/// * Profesional: subtle, and the hums and whines ask for their frequency.
///
/// Tones are set by what the ear can hear, not by loudness alone: a high
/// whine at the LUFS of a 60 Hz hum sounds about 18 dB louder. Each one goes
/// to its level under the voice, or just above what masks it in its critical
/// band (in the quiet moments) when the bed would hide it.
///
/// From Intermedio on there is also a real problem as it was recorded: the
/// shirt rubbing the lavalier (rec_voice_dji_roce, 9 Dec 2026). In every level,
/// noises of the house: a fridge, a washer and a lamp buzz (the fridge and
/// the lamp from commercial libraries: only under a voice, never alone).
///
/// The condenser narration has a faint real whine at about 6.5 kHz that
/// slipped in while recording: it is notched out of every exercise, except
/// the ones where it is the answer.
///
/// Masters go to audio_masters/sound_design/take/ (not in git: this file
/// makes them again). Then run:
///   dart run tools/compress_audio.dart
const catalogPath = 'assets/data/exercises.json';
const mastersDir = 'audio_masters/sound_design/take';
const assetsDir = 'assets/sound_design/take';
const targetLufs = -23.0;

final _rng = Random(2026);

/// Where the condenser's real whine sits.
const leakHz = 6590.0;

/// What sounds under the voice.
enum Bed {
  none,
  music,
  cafe,
  rain;

  bool get isMusic => this == music;
  bool get isPlace => this == cafe || this == rain;
}

/// One exercise to build: what is wrong, the variant, and the bed.
typedef Job = (String kind, String variant, Bed bed);

void main() {
  final cache = <String, Wav>{};
  Wav load(String path) => cache.putIfAbsent(path, () => loadAt48k(path));
  Wav rec(String name) => load('$recordings/$name.wav');

  for (final dir in [
    mastersDir,
    assetsDir,
    'audio_masters/sound_design/mix',
    'assets/sound_design/mix',
  ]) {
    final d = Directory(dir);
    if (d.existsSync()) d.deleteSync(recursive: true);
  }
  Directory(mastersDir).createSync(recursive: true);

  // ── Voices ─────────────────────────────────────────────────────────────
  final narration = load(voicePath).channels;
  List<Float64List> piece(double from, double to) {
    final a = (from * rate).round();
    final b = min((to * rate).round(), narration[0].length);
    return [for (final c in narration) Float64List.fromList(c.sublist(a, b))];
  }

  // Three cuts at the pauses of the only take with no noise of its own.
  final clean = <(String, List<Float64List>)>[
    ('narration_whole', piece(0, 99)),
    ('narration_first', piece(0, 7.1)),
    ('narration_last', piece(3, 99)),
  ];
  final condenserRaw = phrases(rec('rec_voice_condenser'));
  final condenser = <(String, List<Float64List>)>[
    for (final (k, p) in condenserRaw.indexed)
      (
        'condenser_${k + 1}',
        [for (final c in p) Float64List.fromList(peaking(c, leakHz, 12, -30))],
      ),
  ];
  final dji = <(String, List<Float64List>)>[
    for (final (k, p) in phrases(rec('rec_voice_dji_close')).indexed)
      ('dji_close_${k + 1}', p),
  ];
  // A second person, close to the DJI (30 Dec 2026).
  final woman = <(String, List<Float64List>)>[
    for (final (k, p) in phrases(rec('voz_mujer1_dji_10cm')).indexed)
      ('voz_mujer1_${k + 1}', p),
  ];
  // The professor reading with the shirt rubbing the lavalier (9 Dec 2026),
  // as recorded. Loudest rub first: by the level of its pauses against the
  // voice.
  final rub = [
    for (final (k, p) in phrases(rec('rec_voice_dji_roce')).indexed)
      ('dji_roce_${k + 1}', p, pauseLevel(p[0]) - lufs(p, rate)),
  ]..sort((a, b) => b.$3.compareTo(a.$3));
  stdout.writeln(
    'Roce:${[for (final r in rub) '${r.$1} ${r.$3.toStringAsFixed(1)} dB'].join(', ')}',
  );

  // A round of voices per group, so the same phrase does not come twice in
  // a row.
  final turns = <String, int>{};
  (String, List<Float64List>) voiceFor(String kind, Bed bed, int level) {
    // Nothing to fix and nothing under it: only the truly clean take. The
    // tones too, so there is a single one to hear.
    final tonal = kind.startsWith('hum') || kind.startsWith('whine');
    final group = bed == Bed.none && (kind == 'fine' || tonal)
        ? ('clean', clean)
        : (
            'all',
            [
              // Three people in turns; the professor alternates microphones.
              for (var i = 0; i < 30; i++) ...[
                clean[i % clean.length],
                woman[i % woman.length],
                i.isEven
                    ? condenser[i ~/ 2 % condenser.length]
                    : dji[i ~/ 2 % dji.length],
              ],
            ],
          );
    final turn = turns.update(group.$1, (t) => t + 1, ifAbsent: () => 0);
    // The turn moves with the level, so a noise is never tied to one voice.
    return group.$2[(turn + level) % group.$2.length];
  }

  // ── Beds ───────────────────────────────────────────────────────────────
  var musicTurn = 0;
  var rainTurn = 0;
  (String, List<Float64List>) bedFor(Bed bed, int length) {
    final (name, path) = switch (bed) {
      Bed.music => () {
        final p = musicPieces[musicTurn++ % musicPieces.length];
        return (p, 'audio_masters/music/$p.wav');
      }(),
      Bed.cafe => ('cafe', 'audio_masters/ambient/ambient_coffe_shop.wav'),
      _ =>
        rainTurn++ % 2 == 0
            ? (
                'rain_city',
                'audio_masters/ambient/Rain_Street_Neighborhood_01.wav',
              )
            : ('rain_roof', '$recordings/rec_rain_roof.wav'),
    };
    final wav = load(path);
    final room = max(0.0, (wav.channels[0].length - length) / rate);
    return (
      name,
      faded(cut(wav, _rng.nextDouble() * room, length / rate), 0.4),
    );
  }

  final extractor = rec('rec_roomtone_extractor_1m');
  final windMic = rec('rec_wind_mic');
  // Real noises of the house (9 Dec 2026). The fridge and the lamp come
  // from commercial libraries: only under a voice, never alone (see
  // audio_masters/recordings/lib_LEEME.txt). The washer from its spin, the
  // lamp from where its buzz is steady.
  final fridge = rec('lib_nevera');
  final washer = Wav(rate, cut(rec('rec_ruido_lavadora'), 4.5, 21.5));
  final lamp = Wav(rate, looped(cut(rec('lib_zumbido_lampara'), 7.4, 8.0), 30));
  double between(double low, double high) =>
      low + _rng.nextDouble() * (high - low);

  // ── What changes with the level ────────────────────────────────────────
  // dB under the voice when nothing hides it.
  const toneUnder = <String, Map<int, (double, double)>>{
    // 60 Hz alone: the ear barely hears it, so it cannot go much lower.
    'hum_60': {2: (25, 28), 3: (33, 35)},
    'hum_buzz': {1: (14, 16), 2: (28, 30), 3: (37, 39)},
    'hum_400': {3: (38, 40)},
    'whine_3000': {1: (19, 21), 2: (33, 35), 3: (42, 44)},
    'whine_4700': {1: (20, 22), 2: (34, 36)},
    'whine_6500': {3: (41, 43)},
  };
  // Level of the tone over what masks it in its critical band. Around -4 dB
  // it stops being heard.
  const overMask = {1: 8.0, 2: 4.0, 3: 1.0};
  const noiseUnder = <String, Map<int, (double, double)>>{
    'interference': {1: (15, 17), 2: (28, 30), 3: (35, 37)},
    'vent': {1: (12, 14), 2: (22, 25), 3: (30, 32)},
    'wind': {1: (9, 11), 2: (17, 20), 3: (25, 27)},
    'fridge': {1: (10, 12), 2: (20, 23), 3: (28, 30)},
    'washer': {1: (12, 14), 2: (22, 25), 3: (30, 32)},
    'lamp': {1: (14, 16), 2: (25, 27), 3: (32, 34)},
  };
  // Where the bed sits against the voice: right, too loud, too quiet.
  const right = {1: -15.0, 2: -15.0, 3: -15.0};
  const loud = {1: -3.0, 2: -6.0, 3: -8.0};
  const quiet = {1: -27.0, 2: -25.0, 3: -24.0};
  const placeRight = -20.0;

  final eq = <String, Map<int, List<List<double> Function(Float64List)>>>{
    'boomy': {
      1: [(c) => peaking(c, 180, 1.0, 12), (c) => peaking(c, 220, 1.0, 12)],
      2: [(c) => peaking(c, 110, 2.0, 12), (c) => peaking(c, 140, 2.0, 12)],
      3: [(c) => peaking(c, 120, 2.0, 7), (c) => peaking(c, 150, 2.0, 7)],
    },
    'dull': {
      1: [
        (c) => lowpass(lowpass(c, 1500), 1500),
        (c) => highShelf(c, 2000, -20),
      ],
      2: [
        (c) => lowpass(lowpass(c, 2500), 2500),
        (c) => highShelf(c, 3000, -14),
      ],
      3: [(c) => lowpass(c, 5000), (c) => highShelf(c, 4000, -8)],
    },
    'distorted': {
      1: [(c) => saturate(c, 10), (c) => hardClip(c, 0.08)],
      2: [(c) => saturate(c, 4), (c) => saturate(c, 6)],
      3: [(c) => saturate(c, 2), (c) => saturate(c, 2.5)],
    },
  };
  final eqTurn = <String, int>{};

  // (component to compare with the mask, its share, how to make it)
  (double, double, List<Float64List> Function(int)) tone(String variant) =>
      switch (variant) {
        'hum_60' => (60, 1.0, (n) => hum(n, buzz: false)),
        'hum_buzz' => (300, 0.5, (n) => hum(n, buzz: true)),
        'hum_400' => (400, 1.0, (n) => whine(n, 400)),
        'whine_3000' => (3150, 1.0, (n) => whine(n, 3150)),
        'whine_4700' => (4700, 1.0, (n) => whine(n, 4700)),
        _ => (6500, 1.0, (n) => whine(n, 6500)),
      };

  // ── Jobs ───────────────────────────────────────────────────────────────
  const voiceProblems = <Job>[
    ('boomy', 'boomy', Bed.none),
    ('boomy', 'boomy', Bed.music),
    ('boomy', 'boomy', Bed.cafe),
    ('dull', 'dull', Bed.none),
    ('dull', 'dull', Bed.music),
    ('dull', 'dull', Bed.rain),
    ('distorted', 'distorted', Bed.none),
    ('distorted', 'distorted', Bed.music),
    ('distorted', 'distorted', Bed.cafe),
  ];
  const balance = <Job>[
    ('bed_loud', 'bed_loud', Bed.music),
    ('bed_loud', 'bed_loud', Bed.music),
    ('bed_loud', 'bed_loud', Bed.music),
    ('bed_loud', 'bed_loud', Bed.cafe),
    ('bed_loud', 'bed_loud', Bed.rain),
    ('bed_quiet', 'bed_quiet', Bed.music),
    ('bed_quiet', 'bed_quiet', Bed.music),
    ('bed_quiet', 'bed_quiet', Bed.music),
    ('fine', 'fine', Bed.none),
    ('fine', 'fine', Bed.none),
    ('fine', 'fine', Bed.music),
    ('fine', 'fine', Bed.music),
    ('fine', 'fine', Bed.music),
    ('fine', 'fine', Bed.cafe),
    ('fine', 'fine', Bed.rain),
  ];
  const slipped = <Job>[
    ('interference', 'interference', Bed.none),
    ('interference', 'interference', Bed.music),
    ('vent', 'vent', Bed.none),
    ('wind', 'wind', Bed.none),
  ];
  // The real rub, as recorded: not loud enough for a phone speaker, so
  // from Intermedio on. Intermedio takes the phrases where it shows most.
  const rubStrong = <Job>[
    ('clothes', 'rub_0', Bed.none),
    ('clothes', 'rub_1', Bed.none),
  ];
  const rubSoft = <Job>[
    ('clothes', 'rub_2', Bed.none),
    ('clothes', 'rub_3', Bed.none),
  ];
  // Noises of the house, in every level.
  const house = <Job>[
    ('appliance', 'fridge', Bed.none),
    ('appliance', 'washer', Bed.none),
    ('lamp', 'lamp', Bed.none),
  ];
  const jobs = <int, List<Job>>{
    1: [
      ('hum_low', 'hum_buzz', Bed.none),
      ('hum_low', 'hum_buzz', Bed.music),
      ('hum_low', 'hum_buzz', Bed.cafe),
      ('whine_high', 'whine_3000', Bed.none),
      ('whine_high', 'whine_4700', Bed.music),
      ('whine_high', 'whine_3000', Bed.rain),
      ...slipped,
      ...house,
      ...voiceProblems,
      ...balance,
    ],
    2: [
      ('hum_low', 'hum_60', Bed.none),
      ('hum_low', 'hum_buzz', Bed.music),
      ('hum_low', 'hum_buzz', Bed.cafe),
      ('whine_high', 'whine_4700', Bed.none),
      ('whine_high', 'whine_3000', Bed.music),
      ('whine_high', 'whine_4700', Bed.cafe),
      ...slipped,
      ...house,
      ...rubStrong,
      ...voiceProblems,
      ...balance,
    ],
    3: [
      ('hum_60', 'hum_60', Bed.none),
      ('hum_60', 'hum_60', Bed.music),
      ('hum_400', 'hum_400', Bed.none),
      ('hum_400', 'hum_400', Bed.music),
      ('whine_3000', 'whine_3000', Bed.none),
      ('whine_3000', 'whine_3000', Bed.music),
      ('whine_6500', 'whine_6500', Bed.none),
      ('whine_6500', 'whine_6500', Bed.music),
      // The real one, as it was recorded (phrases where it stands out).
      ('whine_6500', 'real_1', Bed.none),
      ('whine_6500', 'real_2', Bed.none),
      ('whine_6500', 'real_3', Bed.none),
      ...slipped,
      ...house,
      ...rubSoft,
      ...voiceProblems,
      ...balance,
    ],
  };

  final exercises = <Map<String, dynamic>>[];
  final names = <String>{};
  final report = <String>[];
  var worst = -100.0;

  String write(List<Float64List> channels, double target) {
    final gain = pow(10, (target - lufs(channels, rate)) / 20).toDouble();
    var peak = 0.0;
    for (final c in channels) {
      for (var i = 0; i < c.length; i++) {
        c[i] *= gain;
        peak = max(peak, c[i].abs());
      }
    }
    final peakDb = 20 * log(peak) / ln10;
    worst = max(worst, peakDb);
    if (peakDb > -1) {
      stderr.writeln('Un audio supera -1 dBFS ($peakDb).');
      exit(1);
    }
    // Drawn and not used: see write in generate_sound_design.dart.
    _rng.nextInt(1 << 24);
    var hash = audioHash(channels);
    while (!names.add('sd_take_${hex6(hash)}')) {
      hash++;
    }
    final name = 'sd_take_${hex6(hash)}';
    writeWav24('$mastersDir/$name.wav', channels, rate);
    return '$assetsDir/$name.m4a';
  }

  for (final MapEntry(key: level, value: list) in jobs.entries) {
    for (final (kind, variant, bed) in list) {
      final real = variant.startsWith('real_');
      var (voiceName, voice) = variant.startsWith('rub_')
          ? () {
              final r = rub[int.parse(variant.substring(4))];
              return (r.$1, r.$2);
            }()
          : voiceFor(kind, bed, level);
      if (real) {
        // Phrases 2, 3 and 4 (in the first one the whine barely stands
        // out), with that narrow band raised 8 dB so it is the one thing
        // to find.
        final k = int.parse(variant.substring(5));
        voiceName = 'condenser_${k + 1}';
        voice = [
          for (final c in condenserRaw[k])
            Float64List.fromList(peaking(c, leakHz, 20, 8)),
        ];
      }
      voice = copy(voice);
      final cleanVoice = copy(voice);
      final reference = lufs(voice, rate);

      // The voice with its own problem, at the gain of the clean one: what
      // the EQ does not touch stays the same.
      final moves = eq[kind]?[level];
      if (moves != null) {
        final turn = eqTurn.update(
          '$kind$level',
          (t) => t + 1,
          ifAbsent: () => 0,
        );
        final move = moves[turn % moves.length];
        voice = [for (final c in voice) Float64List.fromList(move(c))];
        if (kind == 'distorted') {
          final g = pow(10, (reference - lufs(voice, rate)) / 20).toDouble();
          for (final c in voice) {
            for (var i = 0; i < c.length; i++) {
              c[i] *= g;
            }
          }
        }
      }

      // The scene: the bed starts before the voice and ends after it.
      final lead = bed == Bed.none ? 0 : rate;
      final tail = bed == Bed.none ? 0 : (1.5 * rate).round();
      final length = lead + voice[0].length + tail;
      List<Float64List> place(List<Float64List> v) => [
        for (final c in v)
          Float64List(length)..setRange(lead, lead + c.length, c),
      ];
      var out = place(voice);
      var cleanMix = place(cleanVoice);
      var material = voiceName;
      double? bedDb;
      if (bed != Bed.none) {
        final (bedName, sound) = bedFor(bed, length);
        material = '$bedName+$voiceName';
        bedDb = switch (kind) {
          'bed_loud' => loud[level]!,
          'bed_quiet' => quiet[level]!,
          _ => bed.isMusic ? right[level]! : placeRight,
        };
        final scale = pow(
          10,
          (reference + bedDb - lufs(sound, rate)) / 20,
        ).toDouble();
        out = mixInto(out, sound, scale);
        cleanMix = mixInto(cleanMix, sound, scale);
      }

      // Something that slipped in.
      if (toneUnder[variant]?[level] case (final low, final high)) {
        final (f, share, make) = tone(variant);
        final sound = make(length);
        final byVoice = levelFor(voice, sound, between(low, high));
        // Over a bed, its quiet moments; with the voice alone, its pauses.
        final mask = quietBandLevel(out[0], f, bed == Bed.none ? 0.06 : 0.25);
        // RMS of a sine of amplitude 1 is -3 dB.
        final byMask =
            pow(10, (mask + overMask[level]! + 3.01) / 20).toDouble() / share;
        final scale = max(byVoice, byMask);
        out = mixInto(out, sound, scale);
        report.add(
          'N$level $variant ${bed.name}: '
          '${(20 * log(byVoice / scale) / ln10).abs().toStringAsFixed(1)} dB '
          'más por el fondo, '
          '${(20 * log(scale * share) / ln10 - 3.01 - mask).toStringAsFixed(1)} '
          'dB sobre lo que lo tapa',
        );
      } else if (noiseUnder[variant]?[level] case (final low, final high)) {
        // Under music a hiss needs a little more to come through.
        final under = between(low, high) - (bed == Bed.none ? 0 : 7);
        final sound = switch (variant) {
          'interference' => computerNoise(length, seed: 3 + level),
          _ => () {
            final wav = switch (variant) {
              'vent' => extractor,
              'fridge' => fridge,
              'washer' => washer,
              'lamp' => lamp,
              _ => windMic,
            };
            final room = max(0.0, (wav.channels[0].length - length) / rate);
            return cut(wav, _rng.nextDouble() * room, length / rate);
          }(),
        };
        out = mixInto(out, sound, levelFor(voice, sound, under));
      }

      // Everything at the same loudness, except the voice EQ: evening it
      // out would change the bands it did not touch.
      final target = kind == 'boomy' || kind == 'dull'
          ? targetLufs + lufs(out, rate) - lufs(cleanMix, rate)
          : targetLufs;
      final path = write(faded(out, 0.05), target);
      final fullRange = variant == 'hum_60' || (kind == 'boomy' && level > 1);
      exercises.add({
        'id': 'SD_FIX_${pad(exercises.length + 1)}',
        'module': 'disenoSonoro',
        'type': 'sd_choice',
        'audio': {'source': 'asset', 'path': path},
        'intro':
            'Una toma que va para la edición. Escúchala como responsable del sonido.',
        'question': '¿Qué ajustarías en esta toma?',
        'options': [
          for (final id in optionsFor(kind, level, bed))
            {'id': id, 'label': labelOf(id, bed)},
        ],
        'correct': kind,
        'difficulty': const {
          1: 'beginner',
          2: 'intermediate',
          3: 'advanced',
        }[level],
        'explanation': explain(kind, variant, level, bed, bedDb),
        'tip': kind.startsWith('bed')
            ? 'La voz manda: si hay que esforzarse para entender una palabra, el fondo está alto. Si el fondo no se siente, no aporta.'
            : 'Escucha las pausas: lo que sigue sonando cuando nadie habla se coló; lo que cambia con la voz es la voz misma.',
        'tags': {
          'drill': 'take',
          'skill': 'take',
          'level': '$level',
          'bed': bed.name,
          'material': material,
          if (fullRange) 'playback': 'full',
        },
        'access': 'premium',
      });
    }
  }

  // A pair of exercises to try before Premium: one where the music is right
  // and something hides under it, and one of balance.
  for (final (kind, bed) in [('whine_high', 'music'), ('bed_loud', 'music')]) {
    exercises.firstWhere(
      (e) =>
          e['correct'] == kind &&
          (e['tags'] as Map)['bed'] == bed &&
          (e['tags'] as Map)['level'] == '1',
    )['access'] = 'free';
  }

  final catalog =
      jsonDecode(File(catalogPath).readAsStringSync()) as Map<String, dynamic>;
  final list = (catalog['exercises'] as List).cast<Map<String, dynamic>>();
  list.removeWhere(
    (e) => const [
      'SD_TAKE_',
      'SD_MIX_',
      'SD_FIX_',
    ].any((p) => (e['id'] as String).startsWith(p)),
  );
  list.addAll(exercises);
  markFreeSamples(list);
  File(catalogPath).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(catalog)}\n',
  );
  stdout.writeln(
    '${exercises.length} ejercicios de ¿Qué ajustarías en esta toma? '
    'Pico máximo: ${worst.toStringAsFixed(1)} dBFS.',
  );
  for (final level in jobs.keys) {
    final counts = <String, int>{};
    for (final (kind, _, _) in jobs[level]!) {
      counts[kind] = (counts[kind] ?? 0) + 1;
    }
    stdout.writeln('  Nivel $level (${jobs[level]!.length}): $counts');
  }
  report.forEach(stdout.writeln);
}

// ── Answers ─────────────────────────────────────────────────────────────

/// The answer each problem is easiest to take for.
const twins = {
  'hum_low': 'boomy',
  'whine_high': 'interference',
  'hum_60': 'hum_400',
  'hum_400': 'hum_60',
  'whine_3000': 'whine_6500',
  'whine_6500': 'whine_3000',
  'interference': 'whine_high',
  'vent': 'dull',
  'wind': 'boomy',
  'dull': 'distorted',
  'distorted': 'dull',
};

List<String> optionsFor(String kind, int level, Bed bed) {
  // The rub is taken for wind (a burst on the microphone) and for
  // interference (crackles).
  if (kind == 'clothes') {
    return const ['clothes', 'wind', 'interference', 'fine'];
  }
  // A fridge or a washer is taken for the extractor (another motor) and for
  // an electric hum; the lamp, for a hum and for interference.
  final hum = level == 3 ? 'hum_60' : 'hum_low';
  if (kind == 'appliance') return ['appliance', 'vent', hum, 'fine'];
  if (kind == 'lamp') return ['lamp', hum, 'interference', 'fine'];
  final tones = level == 3
      ? const ['hum_60', 'hum_400', 'whine_3000', 'whine_6500']
      : const ['hum_low', 'whine_high'];
  final problems = [
    ...tones,
    'boomy',
    'dull',
    'distorted',
    'interference',
    // Rain sounds like a fan and like wind: never both in doubt.
    if (bed != Bed.rain) ...['vent', 'wind'],
  ];
  String twinOf(String id) {
    final twin = switch (id) {
      'boomy' => level == 3 ? 'hum_60' : 'hum_low',
      'interference' => level == 3 ? 'whine_3000' : 'whine_high',
      _ => twins[id]!,
    };
    return problems.contains(twin) ? twin : 'distorted';
  }

  String other(Set<String> taken) {
    final free = [
      for (final p in problems)
        if (!taken.contains(p)) p,
    ];
    return free[_rng.nextInt(free.length)];
  }

  // With a bed, changing its level is always on the table.
  String bedMove() => bed.isMusic && _rng.nextBool() ? 'bed_quiet' : 'bed_loud';

  final shown = <String>{};
  if (kind == 'fine') {
    if (bed != Bed.none) shown.add(bedMove());
    final a = other(const {});
    shown
      ..add(a)
      ..add(twinOf(a));
    while (shown.length < 3) {
      shown.add(other(shown));
    }
  } else if (kind.startsWith('bed')) {
    shown.add(kind);
    if (bed.isMusic) shown.add(kind == 'bed_loud' ? 'bed_quiet' : 'bed_loud');
    while (shown.length < 3) {
      shown.add(other(shown));
    }
  } else {
    shown
      ..add(kind)
      ..add(twinOf(kind));
    shown.add(bed == Bed.none ? other(shown) : bedMove());
  }
  return [...shown, 'fine'];
}

String labelOf(String id, Bed bed) => switch (id) {
  'hum_low' => 'Se coló un zumbido grave: filtrarlo',
  'whine_high' => 'Se coló un chillido agudo: filtrarlo',
  'hum_60' => 'Se coló un zumbido cerca de 60 Hz: filtrarlo',
  'hum_400' => 'Se coló un zumbido cerca de 400 Hz: filtrarlo',
  'whine_3000' => 'Se coló un chillido cerca de 3 kHz: filtrarlo',
  'whine_6500' => 'Se coló un chillido cerca de 6,5 kHz: filtrarlo',
  'interference' => 'Se coló interferencia de un equipo: alejar los cables',
  'vent' => 'Se coló un extractor: apagarlo y regrabar',
  'wind' => 'El viento golpea el micrófono: ponerle protector',
  'clothes' => 'La ropa roza el micrófono de solapa: volver a fijarlo',
  'appliance' => 'Se coló una nevera o una lavadora: apagarla y regrabar',
  'lamp' => 'Se coló el zumbido de una lámpara: apagarla o cambiarla',
  'boomy' => 'La voz retumba: quitarle graves',
  'dull' => 'La voz está apagada: devolverle agudos',
  'distorted' => 'La voz está saturada: regrabar con menos ganancia',
  'bed_loud' => bed.isMusic ? 'Bajar la música' : 'Bajar el sonido ambiente',
  'bed_quiet' => 'Subir la música',
  _ => 'Nada: está bien así',
};

String explain(String kind, String variant, int level, Bed bed, double? bedDb) {
  final db = bedDb?.abs().round();
  final text = switch (kind) {
    'bed_loud' when bed.isMusic =>
      'La música está solo $db dB por debajo de la voz y compite con las palabras. En cine y TV suele ir entre 12 y 18 dB por debajo del diálogo: había que bajarla unos ${15 - db!} dB.',
    'bed_loud' =>
      'El ambiente está solo $db dB por debajo de la voz y compite con las palabras. Un ambiente cuenta dónde estamos sin estorbar: suele ir bastante más abajo, cerca de 20 dB por debajo de la voz.',
    'bed_quiet' =>
      'La música está $db dB por debajo de la voz: casi desaparece y la escena pierde emoción. En cine y TV suele ir entre 12 y 18 dB por debajo del diálogo: había que subirla unos ${db! - 15} dB.',
    'fine' when bed.isMusic =>
      'No hay nada que ajustar. La música está 15 dB por debajo de la voz, dentro de lo habitual en cine y TV (entre 12 y 18 dB), y la voz está limpia. Saber cuándo no tocar nada también es oficio.',
    'fine' when bed.isPlace =>
      'No hay nada que ajustar. El ambiente cuenta dónde estamos, queda muy por debajo de la voz y no tapa las palabras: que se oiga no significa que sobre.',
    'fine' =>
      'No hay nada que ajustar: la voz tiene sus graves y sus agudos naturales y en las pausas no suena nada. Reconocer una toma buena es tan importante como detectar un problema.',
    'hum_low' when variant == 'hum_60' =>
      'Se coló un zumbido grave de 60 Hz, el de la red eléctrica: un tono fijo que no cambia con la voz. Viene de cables, luces o una mala tierra, y se quita con un filtro angosto. Una voz que retumba también suena grave, pero solo mientras la persona habla.',
    'hum_low' =>
      'Se coló un zumbido grave y áspero: 60 Hz con sus armónicos, como el de un dimmer o una mala tierra. Es fijo, no cambia con la voz y se nota en las pausas. Una voz que retumba también suena grave, pero solo mientras la persona habla.',
    'hum_60' =>
      'Se coló un zumbido de 60 Hz, el de la red eléctrica: tan grave que casi se siente más de lo que se oye. A 400 Hz sonaría como una nota clara, parecida al pitido de un teléfono. Se quita con un filtro angosto en 60 Hz y, si hace falta, en 120 Hz.',
    'hum_400' =>
      'Se coló un zumbido cerca de 400 Hz: una nota que se podría cantar, en los medios graves. El de la red eléctrica (60 Hz) es mucho más grave y casi no se siente como nota. Se quita con un filtro angosto.',
    'whine_high' =>
      'Se coló un chillido eléctrico agudo, cerca de ${variant == 'whine_4700' ? '4,7' : '3'} kHz: el que hacen los cargadores y las fuentes de poder. Es un tono fijo que no sigue a la voz y se nota en las pausas. Se quita con un filtro angosto. La interferencia de un equipo, en cambio, trae chasquidos y ráfagas.',
    'whine_3000' =>
      'Se coló un chillido cerca de 3 kHz, en la zona donde el oído es más sensible: por eso molesta aunque esté muy bajo. A 6,5 kHz sonaría más fino, en la zona de las eses. Se quita con un filtro angosto.',
    'whine_6500' when variant.startsWith('real_') =>
      'Se coló un chillido cerca de 6,5 kHz, muy fino y en la zona de las eses. Este es real: apareció durante la grabación con el micrófono de condensador. Así llegan en la vida real, muy bajos, y hay que buscarlos con audífonos en las pausas.',
    'whine_6500' =>
      'Se coló un chillido cerca de 6,5 kHz: muy fino, en la zona de las eses. A 3 kHz sonaría más lleno y molesto. Se quita con un filtro angosto sin dañar la voz.',
    'interference' =>
      'Se coló la interferencia de un equipo, como un computador: chasquidos y ráfagas que cambian todo el tiempo. Un chillido sería un tono fijo. Entra por cables mal blindados o tierras compartidas, y como ocupa muchas frecuencias no se quita con un filtro: hay que evitarla al grabar.',
    'vent' =>
      'Se coló un extractor: un soplido parejo con el tono del motor, que sigue en las pausas. Como ocupa muchas frecuencias, quitarlo después daña la voz: lo mejor es apagarlo y regrabar.',
    'wind' =>
      'El viento golpea el micrófono: ráfagas graves e irregulares que aparecen incluso en medio de una palabra. Se evita con un protector peludo. Una voz que retumba también suena grave, pero sin ráfagas y solo mientras la persona habla.',
    'appliance' when variant == 'fridge' =>
      'Se coló una nevera: un zumbido grave y parejo, con el ruido del motor, que sigue sonando en las pausas. Un extractor sopla más aire; un zumbido eléctrico es un tono puro, sin ese ruido. Hay que apagarla mientras se graba (y acordarse de volver a encenderla).',
    'appliance' =>
      'Se coló una lavadora centrifugando: un rugido grave y ancho que gira y no se detiene en las pausas. Un extractor es más parejo y soplado. Como ocupa muchas frecuencias, quitarlo después daña la voz: hay que apagarla y regrabar.',
    'lamp' =>
      'Se coló el zumbido de una lámpara: un sonido metálico y áspero, con su fuerza en los medios (cerca de 1,3 kHz), que no sigue a la voz. Lo hacen las bombillas, los dimmers y los balastos. El de la red eléctrica (60 Hz) es mucho más grave; la interferencia de un equipo trae chasquidos y ráfagas. Se apaga o se cambia la lámpara.',
    'clothes' =>
      'La ropa roza el micrófono de solapa: un frote áspero e irregular que aparece cuando la persona se mueve, también en las pausas. Este es real: se grabó así. En la edición casi no se puede quitar porque se mezcla con la voz; se evita fijando el micrófono con cinta o un soporte, lejos de la tela. El viento golpea con ráfagas graves; la interferencia trae chasquidos eléctricos.',
    'boomy' =>
      'A la voz le sobran graves (${level == 1 ? 'cerca de 200 Hz' : 'entre 110 y 150 Hz'}): cada sílaba retumba, como con el micrófono muy pegado a la boca. Los agudos siguen ahí, así que no está apagada. En las pausas el exceso desaparece: por eso no es un zumbido.',
    'dull' =>
      'A la voz le faltan agudos: suena opaca, como detrás de una tela o con el micrófono mal orientado. El sonido es limpio, solo le falta brillo. Una voz saturada, en cambio, se rompe en las sílabas fuertes.',
    _ =>
      'La voz está saturada: en las sílabas fuertes aparece una aspereza, el sonido se rompe. Pasa con la ganancia de entrada muy alta y no tiene arreglo en la edición: hay que regrabar. Una voz apagada pierde brillo, pero no se rompe.',
  };
  // The bed was right: say it, so the listener learns to set it aside.
  if (bed == Bed.none || kind == 'fine' || kind.startsWith('bed')) return text;
  return bed.isMusic
      ? '$text La música estaba en su sitio, unos 15 dB por debajo de la voz.'
      : '$text El ambiente estaba en su sitio: se oye, pero no estorba.';
}

// ── Hearing ─────────────────────────────────────────────────────────────

/// Level (dB RMS) of [x] inside the critical band around [f], in its quiet
/// moments (the [share] quietest of its 40 ms frames): what a tone at [f] has
/// to come through.
double quietBandLevel(Float64List x, double f, double share) {
  final width = 24.7 * (4.37 * f / 1000 + 1);
  final band = bandpass(bandpass(x, f, f / width), f, f / width);
  final frame = (0.04 * rate).round();
  final levels = <double>[
    // Skips the fades at both ends.
    for (var i = rate ~/ 2; i + frame < x.length - rate ~/ 2; i += frame)
      () {
        var e = 0.0;
        for (var j = i; j < i + frame; j++) {
          e += band[j] * band[j];
        }
        return 10 * log(e / frame + 1e-20) / ln10;
      }(),
  ]..sort();
  return levels[(levels.length * share).floor()];
}

/// [channels] repeated with 0.3 s crossfades until it lasts [seconds].
List<Float64List> looped(List<Float64List> channels, double seconds) {
  final x = (0.3 * rate).round();
  final n = (seconds * rate).round();
  return [
    for (final c in channels)
      () {
        final out = Float64List(n);
        var pos = 0;
        while (pos < n) {
          for (var i = 0; i < c.length && pos + i < n; i++) {
            final fadeIn = pos > 0 && i < x ? i / x : 1.0;
            final fadeOut = i >= c.length - x ? (c.length - i) / x : 1.0;
            out[pos + i] += c[i] * (pos > 0 ? fadeIn : 1.0) * fadeOut;
          }
          pos += c.length - x;
        }
        return out;
      }(),
  ];
}

/// Level (dB RMS) of [x] in its pauses: its quietest 10 % of 40 ms frames.
double pauseLevel(Float64List x) {
  final frame = (0.04 * rate).round();
  final levels = <double>[
    for (var i = 0; i + frame <= x.length; i += frame)
      () {
        var e = 0.0;
        for (var j = i; j < i + frame; j++) {
          e += x[j] * x[j];
        }
        return 10 * log(e / frame + 1e-20) / ln10;
      }(),
  ]..sort();
  return levels[(levels.length * 0.1).floor()];
}

/// RBJ band-pass, 0 dB at [f].
Float64List bandpass(Float64List x, double f, double q) {
  final w = 2 * pi * f / rate;
  final alpha = sin(w) / (2 * q);
  final d0 = 1 + alpha;
  return runSection(x, [
    alpha / d0,
    0,
    -alpha / d0,
    -2 * cos(w) / d0,
    (1 - alpha) / d0,
  ]);
}
