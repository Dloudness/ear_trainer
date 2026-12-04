import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'generate_filters.dart' show Wav, lufs, readWav, runSection, writeWav24;

/// Builds Diseño sonoro (module disenoSonoro, Premium) from the professor's
/// recordings (audio_masters/recordings: studio condenser narration, the
/// same narration with a DJI wireless at three distances, real room tone,
/// rain on a roof, wind on the microphone, a clock near and far) and the
/// material already in the project:
///
/// * ¿Qué ambiente es? (ambience): 8 s of a place; the wrong options are
///   places that sound alike.
/// * ¿Qué le pasa a esta toma? (take): a narration phrase with ONE problem,
///   or clean (a quarter). Real noises (extractor, rain on a roof, wind on
///   the mic) and exact ones by code (hum, boomy and dull EQ at the gain of
///   the clean take, saturation in three degrees).
/// * ¿Cerca o lejos? (distance, two levels): the same narration recorded
///   close, at 30 cm and at 1 m, and the clock close and at 1 m.
/// * ¿Qué ajustarías en esta mezcla? (mix): voice over music at -3, -15 or
///   -26 dB → lower the music, fine, raise it.
/// * ¿Natural o comprimida? (compression): voice, piano, guitar (rendered by
///   render_dynamic_phrases.dart) and the clock, as recorded or with a heavy
///   compressor by code; plus the DJI's own limiter, recorded. With a guided
///   reference (natural, moderate, over-compressed) in
///   assets/data/sound_design_reference.json.
/// * ¿Se nota el corte? (continuity): one phrase cut in two takes over real
///   room tone; the background stays, jumps in level, disappears or another
///   one appears, or the microphone changes (condenser → DJI, the readings
///   aligned by their loudness contour). The intro says where the cut is.
///
/// The reverb drill was removed on 1 Dec 2026 (the professor did not find
/// its purpose); it may come back with real rooms ("¿dónde se grabó?").
///
/// Only one thing changes per exercise and the loudness is evened out, so
/// it never gives the answer away. File names are neutral (they never say
/// the answer). Masters go to audio_masters/sound_design/(drill)/. Then:
///   dart run tools/compress_audio.dart
const catalogPath = 'assets/data/exercises.json';
const module = 'disenoSonoro';
const idPrefix = 'SD_';
const targetLufs = -23.0;
const rate = 48000;
const recordings = 'audio_masters/recordings';
const referencePath = 'assets/data/sound_design_reference.json';

final _rng = Random(11);

// ── Material ────────────────────────────────────────────────────────────

class Ambience {
  const Ambience(
    this.file,
    this.id,
    this.label,
    this.explain,
    this.lookalikes, {
    this.dir = 'audio_masters/ambient',
  });
  final String file;
  final String id;
  final String label;
  final String explain;

  /// Places that sound similar: the tempting wrong answers.
  final List<String> lookalikes;
  final String dir;
  String get path => '$dir/$file.wav';
}

const ambiences = [
  Ambience(
    'ambient_coffe_shop',
    'cafe',
    'Cafetería con gente',
    'Es una cafetería: murmullo de conversaciones mezclado con loza, tazas y cubiertos. Una oficina tendría teclados y teléfonos; un aula, una voz que domina.',
    ['Oficina con gente', 'Aula de clase', 'Estación de bus'],
  ),
  Ambience(
    'Rain_Street_Neighborhood_01',
    'rain_city',
    'Lluvia en la ciudad',
    'Es lluvia en la ciudad: miles de gotas pequeñas sobre superficies duras, con la calle de fondo. Sobre un tejado el repiqueteo sería más cercano y marcado; un río fluye más parejo y grave; una fritura chisporrotea más agudo y seco.',
    ['Río o quebrada', 'Fritura en una sartén', 'Lluvia sobre un tejado'],
  ),
  // ambient_field_cold_rain_01 ("Lluvia en el campo") is out: it opens with
  // an icy wind before the rain, so the answer was not coherent.
  Ambience(
    'rec_rain_roof',
    'rain_roof',
    'Lluvia sobre un tejado',
    'Es lluvia sobre un tejado: las gotas golpean una superficie dura y cercana, con un repiqueteo marcado y brillante. Sobre tierra o pasto la lluvia es más suave y apagada; una fritura chisporrotea más agudo y seco, sin el golpe de la gota.',
    ['Lluvia en el campo', 'Fritura en una sartén', 'Río o quebrada'],
    dir: recordings,
  ),
  Ambience(
    'ambient_field_birds_01',
    'birds',
    'Campo con pájaros',
    'Es un campo con pájaros: cantos que aparecen y se alejan sobre un fondo abierto y tranquilo. En un parque de ciudad se oirían tráfico y gente lejos.',
    [
      'Parque en la ciudad',
      'Noche con insectos',
      'Jaula de aves en un zoológico',
    ],
  ),
  Ambience(
    'Wind_birds_01',
    'wind_birds',
    'Bosque con viento y pájaros',
    'Es un bosque con viento: ráfagas entre los árboles y pájaros a lo lejos. En la playa se oiría el ritmo de las olas; en un parque de ciudad, tráfico y gente.',
    ['Parque en la ciudad', 'Playa con gaviotas', 'Noche con insectos'],
  ),
  Ambience(
    'ambient_insects_nigth_01',
    'night',
    'Noche con insectos',
    'Es una noche con insectos: grillos y chicharras que repiten un patrón agudo y constante. Un zumbido eléctrico sería un tono fijo, sin ese pulso.',
    ['Campo con pájaros', 'Zumbido eléctrico de una lámpara', 'Lluvia suave'],
  ),
  Ambience(
    'ambient_insects_nigth_02',
    'night',
    'Noche con insectos',
    'Es una noche con insectos: grillos y chicharras que repiten un patrón agudo y constante. Un zumbido eléctrico sería un tono fijo, sin ese pulso.',
    ['Campo con pájaros', 'Zumbido eléctrico de una lámpara', 'Lluvia suave'],
  ),
  Ambience(
    'wind_snow_cold_01',
    'wind',
    'Viento helado',
    'Es viento: ráfagas que crecen y bajan, sin gotas ni cantos. El mar tendría el ritmo de las olas; el tráfico, motores que pasan.',
    ['Mar con oleaje', 'Tráfico lejano', 'Lluvia en la ciudad'],
  ),
];

const voicePath = 'audio_masters/source/voice_narration_01.wav';

/// The pieces chosen by the professor for dialogue under music.
const musicPieces = [
  'music_epic_strings_01',
  'music_tension_strings_01',
  'strings_epic_01',
  'strings_tesion_01',
];

// ── Main ────────────────────────────────────────────────────────────────

void main() {
  final exercises = <Map<String, dynamic>>[];
  final report = <String>[];
  final cache = <String, Wav>{};
  Wav load(String path) => cache.putIfAbsent(path, () => loadAt48k(path));
  Wav rec(String name) => load('$recordings/$name.wav');

  // Everything under audio_masters/sound_design is generated here.
  final masters = Directory('audio_masters/sound_design');
  if (masters.existsSync()) masters.deleteSync(recursive: true);

  final usedNames = <String>{};
  final written = <String, String>{};

  /// Evens [channels] out to [target] LUFS, checks the peak and writes the
  /// master under a neutral name. The same [key] is written once. Returns
  /// the app path (.m4a).
  String write(
    String dir,
    List<Float64List> channels, {
    String? key,
    double target = targetLufs,
  }) {
    final known = key == null ? null : written[key];
    if (known != null) return known;
    final gain = pow(10, (target - lufs(channels, rate)) / 20).toDouble();
    var peak = 0.0;
    for (final c in channels) {
      for (var i = 0; i < c.length; i++) {
        c[i] *= gain;
        peak = max(peak, c[i].abs());
      }
    }
    String name;
    do {
      name =
          'sd_${dir}_${_rng.nextInt(1 << 24).toRadixString(16).padLeft(6, '0')}';
    } while (!usedNames.add(name));
    final peakDb = 20 * log(peak) / ln10;
    report.add('$dir/$name: pico ${peakDb.toStringAsFixed(1)} dBFS');
    if (peakDb > -1) {
      stderr.writeln('$dir/$name ($key) supera -1 dBFS ($peakDb).');
      exit(1);
    }
    Directory('audio_masters/sound_design/$dir').createSync(recursive: true);
    writeWav24('audio_masters/sound_design/$dir/$name.wav', channels, rate);
    final path = 'assets/sound_design/$dir/$name.m4a';
    if (key != null) written[key] = path;
    return path;
  }

  Map<String, dynamic> exercise({
    required String id,
    required String drill,
    required String path,
    required String intro,
    required String question,
    required List<Map<String, String>> options,
    required String correct,
    required String explanation,
    required String tip,
    int? maxOptions,
    bool ordered = false,
    String? material,
    int level = 1,
    String? playback,
    String access = 'premium',
  }) => {
    'id': id,
    'module': module,
    'type': 'sd_choice',
    'audio': {'source': 'asset', 'path': path},
    'intro': intro,
    'question': question,
    'options': options,
    'maxOptions': ?maxOptions,
    'correct': correct,
    'difficulty': const {1: 'beginner', 2: 'intermediate'}[level] ?? 'advanced',
    'explanation': explanation,
    'tip': tip,
    'tags': {
      'drill': drill,
      'skill': drill,
      'level': '$level',
      if (ordered) 'ordered': 'true',
      'material': ?material,
      'playback': ?playback,
    },
    'access': access,
  };

  // Voices: the old narration and the professor's condenser narration cut
  // into phrases, so the same sentence is not heard every time.
  final condenser = phrases(rec('rec_voice_condenser'));
  final voices = <(String, List<Float64List>)>[
    ('voice_narration_01', copy(load(voicePath).channels)),
    for (final (k, p) in condenser.indexed) ('condenser_${k + 1}', p),
  ];
  report.add('Frases de la narración con condensador: ${condenser.length}');

  // 1 · ¿Qué ambiente es? ─────────────────────────────────────────────────
  const clip = 8.0;
  var n = 0;
  for (final ambience in ambiences) {
    final wav = load(ambience.path);
    final seconds = wav.channels[0].length / rate;
    final count = (seconds / 12).floor().clamp(1, 4);
    for (var i = 0; i < count; i++) {
      final start = count == 1
          ? (seconds - clip) / 2
          : (seconds - clip) * (i + 0.5) / count;
      final audio = safeClip(wav, start, clip);
      if (audio == null) {
        report.add(
          'ambience/${ambience.file} $i: omitido, sus golpes pasan de -1 dBFS',
        );
        continue;
      }
      n++;
      exercises.add(
        exercise(
          id: 'SD_AMB_${pad(n)}',
          drill: 'ambience',
          path: write('ambience', audio),
          intro: 'Cierra los ojos. Escucha el lugar.',
          question: '¿Qué ambiente es?',
          options: [
            {'id': ambience.id, 'label': ambience.label},
            for (final (k, label) in ambience.lookalikes.indexed)
              {'id': 'alt$k', 'label': label},
          ],
          maxOptions: 3,
          correct: ambience.id,
          explanation: ambience.explain,
          tip:
              'Busca el detalle que delata el lugar: loza, motores, gotas sobre una superficie, el pulso de un insecto.',
          material: ambience.file,
          // Free to try: the first clip of each place (two of the city and
          // roof rain). The rest is Premium.
          access: i == 0 || (i == 1 && ambience.id.startsWith('rain'))
              ? 'free'
              : 'premium',
        ),
      );
    }
  }

  // 2 · ¿Qué le pasa a esta toma? ─────────────────────────────────────────
  /// [noise] (a random stretch of it) [lu] LU under [voice].
  List<Float64List> under(List<Float64List> voice, Wav noise, double lu) {
    final len = voice[0].length;
    final total = noise.channels[0].length / rate;
    final bed = cut(
      noise,
      _rng.nextDouble() * max(0, total - len / rate),
      len / rate,
    );
    final scale = pow(
      10,
      (lufs(voice, rate) - lu - lufs(bed, rate)) / 20,
    ).toDouble();
    return mixInto(voice, bed, scale);
  }

  List<Float64List> each(
    List<Float64List> voice,
    List<double> Function(Float64List) f,
  ) => [for (final c in voice) Float64List.fromList(f(c))];

  const takeLabels = {
    'hum': 'Ruido eléctrico (zumbido o chillido de equipos)',
    'boomy': 'Voz retumbante: le sobran graves',
    'air': 'Ruido de ventilación (extractor o aire acondicionado)',
    'rain': 'Lluvia de fondo',
    'wind': 'Viento golpeando el micrófono',
    'dull': 'Voz apagada: le faltan agudos',
    'distorted': 'Voz saturada (distorsión)',
    'clean': 'Nada, la toma está limpia',
  };
  // The option each problem is easiest to confuse with.
  const twins = {
    'hum': 'boomy',
    'boomy': 'hum',
    'air': 'rain',
    'rain': 'air',
    'wind': 'boomy',
    'dull': 'distorted',
    'distorted': 'dull',
  };
  const takeExplain = {
    'hum':
        'Hay un zumbido grave y constante de 60 Hz, el de la red eléctrica: un tono fijo que no cambia con la voz. Suele venir de cables, luces o una mala tierra. La voz retumbante también suena grave, pero solo cuando la persona habla.',
    'hum_buzz':
        'Hay un zumbido eléctrico áspero: 60 Hz con muchos armónicos, como el de un dimmer o una mala tierra. Es un sonido fijo que no cambia con la voz y se nota en las pausas. La voz retumbante también suena grave, pero solo cuando la persona habla.',
    'hum_whine':
        'Hay un chillido eléctrico agudo, de unos 3 kHz: el que hacen fuentes de poder, cargadores o computadores bajo carga (bobinas que vibran). Es un tono fijo que no sigue a la voz y se nota en las pausas. El ruido de ventilación es un soplido ancho, sin tono.',
    'hum_computer':
        'Hay ruido eléctrico de computador: un chillido agudo con chasquidos y ráfagas que cambian con la actividad del equipo, repartido en muchas frecuencias. Se cuela por cables mal blindados o tierras compartidas. La ventilación sería un soplido parejo, sin tono ni chasquidos.',
    'boomy':
        'A la voz le sobran graves (entre 100 y 150 Hz): cada sílaba retumba en el pecho, como si el micrófono estuviera pegado a la boca o en una sala pequeña. Los agudos siguen ahí: no es una voz apagada. A diferencia del zumbido, el exceso desaparece cuando la persona calla.',
    'air':
        'Hay un ruido continuo de ventilación (un extractor real): un soplido parejo, con el tono del motor. Se nota sobre todo en las pausas. La lluvia tendría gotas, pequeños golpes irregulares.',
    'rain':
        'Hay lluvia de fondo: un ruido ancho hecho de muchas gotas irregulares. La ventilación sería un soplido parejo, sin gotas.',
    'wind':
        'El viento golpea el micrófono: ráfagas graves e irregulares que retumban y aparecen y desaparecen, incluso en medio de las palabras. Se evita con un protector peludo. Una voz retumbante también suena grave, pero solo cuando la persona habla y sin ráfagas.',
    'hum_real':
        'Hay un zumbido eléctrico real, muy bajo, que se coló durante la grabación: un tono grave y constante (alrededor de 120 Hz) que se nota en las pausas, cuando nadie habla. Así aparecen en la vida real: sutiles, y hay que buscarlos con audífonos antes de dar una toma por buena. La voz retumbante también suena grave, pero solo cuando la persona habla.',
    'boomy_upper':
        'A la voz le sobran graves (alrededor de 200 Hz): suena retumbante y encajonada, como dentro de una caja o con el micrófono muy pegado a la boca. Los agudos siguen ahí: no es una voz apagada. A diferencia de un ruido, el exceso desaparece cuando la persona calla.',
    'dull':
        'A la voz le faltan agudos: suena apagada, como detrás de una tela o con el micrófono mal orientado. No hay distorsión: el sonido es limpio, solo opaco.',
    'distorted':
        'La voz está saturada: en las sílabas fuertes aparece una aspereza, el sonido "se rompe". Puede ser leve (solo se rompen los picos más fuertes) o tan fuerte que toda la voz suena áspera. Pasa cuando la ganancia de entrada está muy alta. Una voz apagada pierde brillo, pero no se rompe.',
    'clean':
        'La toma está limpia: no hay ruidos debajo y la voz tiene sus graves y agudos naturales. Saber reconocer una toma buena es tan importante como detectar un problema.',
  };

  // (problem, variant, how to make it), per level:
  // * Básico: obvious and audible on a phone speaker. No 60 Hz hum, and the
  //   boomy voice sits around 200 Hz, where a phone still plays.
  // * Intermedio: noises 18-27 LU under the voice, as on a real set.
  // * Profesional: noises about 6 dB lower, gentle EQ, light distortion.
  // The electrical noises go on the old narration (voice_narration_01): low
  // hum and buzz, and high whine and computer noise, whose tempting twin is
  // ventilation, not a boomy voice.
  double lu(double low, double high) => low + _rng.nextDouble() * (high - low);
  List<Float64List> Function(List<Float64List>) electric(
    List<Float64List> Function(int length) make,
    double low,
    double high,
  ) => (v) {
    final noise = make(v[0].length);
    return mixInto(v, noise, levelFor(v, noise, lu(low, high)));
  };
  List<Float64List> Function(List<Float64List>) bed(
    Wav noise,
    double low,
    double high,
  ) =>
      (v) => under(v, noise, lu(low, high));
  List<Float64List> Function(List<Float64List>) eq(
    List<double> Function(Float64List) f,
  ) =>
      (v) => each(v, f);
  List<Float64List> Function(int) humOf(bool buzz) =>
      (n) => hum(n, buzz: buzz);
  List<Float64List> Function(int) whineOf(double f) =>
      (n) => whine(n, f);
  List<Float64List> Function(int) computerOf(int seed) =>
      (n) => computerNoise(n, seed: seed);
  final extractor1m = rec('rec_roomtone_extractor_1m');
  final extractor5cm = rec('rec_roomtone_extractor_5cm');
  final rainRoof = rec('rec_rain_roof');
  final rainCity = load(ambiences[1].path);
  final windMic = rec('rec_wind_mic');
  final problemsByLevel =
      <
        int,
        List<(String, String, List<Float64List> Function(List<Float64List>))>
      >{
        1: [
          ('hum', 'hum_buzz', electric(humOf(true), 12, 14)),
          ('hum', 'hum_whine', electric(whineOf(3150), 13, 15)),
          ('hum', 'hum_computer', electric(computerOf(3), 11, 13)),
          ('boomy', 'boomy_upper', eq((c) => peaking(c, 180, 1.0, 12))),
          ('boomy', 'boomy_upper', eq((c) => peaking(c, 220, 1.0, 12))),
          ('air', 'air', bed(extractor1m, 11, 13)),
          ('air', 'air', bed(extractor5cm, 12, 14)),
          ('rain', 'rain', bed(rainRoof, 10, 12)),
          ('rain', 'rain', bed(rainCity, 11, 13)),
          ('wind', 'wind', bed(windMic, 8, 10)),
          ('wind', 'wind', bed(windMic, 9, 11)),
          ('dull', 'dull', eq((c) => lowpass(lowpass(c, 1500), 1500))),
          ('dull', 'dull', eq((c) => highShelf(c, 2000, -20))),
          ('distorted', 'distorted', eq((c) => saturate(c, 10))),
          ('distorted', 'distorted', eq((c) => hardClip(c, 0.08))),
        ],
        2: [
          ('hum', 'hum', electric(humOf(false), 22, 26)),
          ('hum', 'hum_buzz', electric(humOf(true), 24, 27)),
          ('hum', 'hum_whine', electric(whineOf(3150), 20, 22)),
          ('hum', 'hum_whine', electric(whineOf(4700), 21, 23)),
          ('hum', 'hum_computer', electric(computerOf(3), 18, 20)),
          ('hum', 'hum_computer', electric(computerOf(8), 19, 21)),
          ('boomy', 'boomy', eq((c) => peaking(c, 110, 2.0, 12))),
          ('boomy', 'boomy', eq((c) => peaking(c, 140, 2.0, 12))),
          ('air', 'air', bed(extractor1m, 18, 22)),
          ('air', 'air', bed(extractor5cm, 20, 24)),
          ('rain', 'rain', bed(rainRoof, 18, 22)),
          ('rain', 'rain', bed(rainCity, 20, 23)),
          ('wind', 'wind', bed(windMic, 14, 18)),
          ('wind', 'wind', bed(windMic, 16, 20)),
          ('dull', 'dull', eq((c) => lowpass(lowpass(c, 2500), 2500))),
          ('dull', 'dull', eq((c) => highShelf(c, 3000, -14))),
          ('distorted', 'distorted', eq((c) => saturate(c, 4))),
          ('distorted', 'distorted', eq((c) => saturate(c, 6))),
        ],
        3: [
          ('hum', 'hum', electric(humOf(false), 28, 31)),
          ('hum', 'hum_buzz', electric(humOf(true), 30, 32)),
          ('hum', 'hum_whine', electric(whineOf(4700), 26, 28)),
          ('hum', 'hum_computer', electric(computerOf(8), 24, 26)),
          ('boomy', 'boomy', eq((c) => peaking(c, 120, 2.0, 7))),
          ('boomy', 'boomy', eq((c) => peaking(c, 150, 2.0, 7))),
          ('air', 'air', bed(extractor1m, 25, 28)),
          ('air', 'air', bed(extractor5cm, 26, 29)),
          ('rain', 'rain', bed(rainRoof, 25, 28)),
          ('rain', 'rain', bed(rainCity, 26, 29)),
          ('wind', 'wind', bed(windMic, 21, 24)),
          ('wind', 'wind', bed(windMic, 22, 25)),
          ('dull', 'dull', eq((c) => lowpass(c, 5000))),
          ('dull', 'dull', eq((c) => highShelf(c, 4000, -8))),
          ('distorted', 'distorted', eq((c) => saturate(c, 2))),
          ('distorted', 'distorted', eq((c) => saturate(c, 2.5))),
        ],
      };
  final kinds = twins.keys.toList();
  var takeIndex = 0;
  void takeExercise(
    String correct,
    String path,
    String material, {
    required int level,
    String? variant,
  }) {
    takeIndex++;
    final twin =
        const {'hum_whine': 'air', 'hum_computer': 'air'}[variant] ??
        twins[correct];
    final others = kinds
        .where((id) => id != correct && id != twin && twins[id] != correct)
        .toList();
    final shown = correct == 'clean'
        ? () {
            final a = kinds[_rng.nextInt(kinds.length)];
            final b = twins[a]!;
            final rest = kinds.where((k) => k != a && k != b).toList();
            return [a, b, rest[_rng.nextInt(rest.length)], 'clean'];
          }()
        : [correct, twin!, others[_rng.nextInt(others.length)], 'clean'];
    exercises.add(
      exercise(
        id: 'SD_TAKE_${pad(takeIndex)}',
        drill: 'take',
        path: path,
        intro: 'Una toma de diálogo recién grabada. Escúchala como sonidista.',
        question: '¿Qué le pasa a esta toma?',
        options: [
          for (final id in shown) {'id': id, 'label': takeLabels[id]!},
        ],
        correct: correct,
        explanation: takeExplain[variant ?? correct]!,
        // A phone speaker cannot play a 60 or 120 Hz hum or a boomy
        // 110-150 Hz.
        playback: const {'hum', 'hum_real', 'boomy'}.contains(variant)
            ? 'full'
            : null,
        tip:
            'Escucha las pausas entre frases: lo que sigue sonando cuando nadie habla es ruido; lo que cambia con la voz es la voz misma.',
        material: material,
        level: level,
      ),
    );
  }

  for (final MapEntry(key: level, value: problems) in problemsByLevel.entries) {
    for (final (k, (kind, variant, make)) in problems.indexed) {
      final (material, voice) = kind == 'hum'
          ? voices.first
          : voices[k % voices.length];
      final out = make(copy(voice));
      // An EQ problem keeps the gain of the clean take: the bands it does
      // not touch stay exactly as in the clean take. Evening out the
      // loudness would lower the highs of a boomy voice (it would sound
      // dull) and raise the lows of a dull one (it would sound boomy).
      final eqOnly = kind == 'boomy' || kind == 'dull';
      final target = eqOnly
          ? targetLufs + lufs(out, rate) - lufs(voice, rate)
          : targetLufs;
      takeExercise(
        kind,
        write('take', faded(out, 0.05), target: target),
        material,
        level: level,
        variant: variant,
      );
    }
    // Clean takes come only from voice_narration_01: the condenser
    // narration has a faint real hum (about 120 Hz in the pauses). Three
    // cuts at its pauses (2.8-3.2 s and 7.0-7.2 s): the whole narration,
    // the first two sentences and the last two.
    final narration = voices.first.$2;
    for (final (name, from, to) in [
      ('whole', 0.0, 99.0),
      ('first', 0.0, 7.1),
      ('last', 3.0, 99.0),
    ]) {
      final a = (from * rate).round();
      final b = min((to * rate).round(), narration[0].length);
      takeExercise(
        'clean',
        write(
          'take',
          faded([
            for (final c in narration) Float64List.fromList(c.sublist(a, b)),
          ], 0.05),
          key: 'clean_narration_$name',
        ),
        'voice_narration_01',
        level: level,
      );
    }
    // Profesional: the condenser phrases as they were recorded, with the
    // real hum that slipped in.
    if (level == 3) {
      for (final (material, voice) in voices.skip(1)) {
        takeExercise(
          'hum',
          write('take', faded(copy(voice), 0.05), key: 'real_hum_$material'),
          material,
          level: level,
          variant: 'hum_real',
        );
      }
    }
  }

  // 3 · ¿Cerca o lejos? ───────────────────────────────────────────────────
  // Same narration recorded at three distances with the DJI. Even at the
  // same loudness the distance shows in the room and the background.
  const distanceLabels = {
    'near': 'Cerca: a pocos centímetros',
    'mid': 'A unos 30 cm',
    'far': 'Lejos: a un metro',
  };
  const voiceExplain = {
    'near':
        'El micrófono está muy cerca: la voz suena presente e íntima, con graves llenos (efecto de proximidad) y casi nada de la sala. El fondo queda muy por debajo de la voz.',
    'mid':
        'El micrófono está a unos 30 cm: la voz sigue clara, pero ya se oye algo de la sala al final de las palabras y el fondo sube un poco. Tiene menos graves que de cerca.',
    'far':
        'El micrófono está a un metro: se oye la sala (reflexiones que siguen a cada palabra), la voz pierde graves y presencia, y en las pausas el ruido de fondo está más alto. El volumen está igualado: la distancia se reconoce por el sonido, no por el nivel.',
  };
  const clockExplain = {
    'near':
        'El reloj está cerca del micrófono: cada tic es nítido y seco, con todo su ataque y sus detalles agudos.',
    'far':
        'El reloj está a un metro: cada tic llega más blando, con menos detalle agudo y con la sala sonando detrás. El volumen está igualado: la distancia se reconoce por el sonido, no por el nivel.',
  };
  // A clock is peakier than a voice: this drill sits 3 dB lower so no peak
  // reaches -1 dBFS (no limiter).
  const distanceLufs = -26.0;
  final distanceVoices = {
    'near': phrases(rec('rec_voice_dji_close')),
    'mid': phrases(rec('rec_voice_dji_30cm')),
    'far': phrases(rec('rec_voice_dji_1m')),
  };
  final clocks = {
    'near': clockClips(rec('rec_ticktock_close'), 6),
    'far': clockClips(rec('rec_ticktock_1m'), 6),
  };
  for (final MapEntry(:key, :value) in distanceVoices.entries) {
    report.add('Frases DJI $key: ${value.length}');
  }
  var distanceIndex = 0;
  void distanceExercise({
    required int level,
    required String correct,
    required String path,
    required bool clock,
    required String material,
  }) {
    distanceIndex++;
    final ids = level == 1 ? ['near', 'far'] : ['near', 'mid', 'far'];
    exercises.add(
      exercise(
        id: 'SD_DIST_${pad(distanceIndex)}',
        drill: 'distance',
        // Básico (near or far) is free; Intermedio is Premium.
        access: level == 1 ? 'free' : 'premium',
        path: path,
        intro: clock
            ? 'Un reloj grabado en la misma sala. Escucha cada tic.'
            : 'Una narración grabada en una sala. Escucha la voz y lo que queda detrás.',
        question: clock
            ? '¿A qué distancia está el micrófono del reloj?'
            : '¿A qué distancia está el micrófono de la voz?',
        options: [
          for (final id in ids)
            {
              'id': id,
              'label': level == 1 && id == 'far'
                  ? 'Lejos: a un metro o más'
                  : distanceLabels[id]!,
            },
        ],
        correct: correct,
        explanation: clock ? clockExplain[correct]! : voiceExplain[correct]!,
        tip:
            'Escucha la cola de cada sonido y las pausas: cuanto más lejos, más sala y más fondo, y menos graves y detalle.',
        ordered: true,
        material: material,
        level: level,
      ),
    );
  }

  for (final level in [1, 2]) {
    for (final distance in ['near', 'mid', 'far']) {
      if (level == 1 && distance == 'mid') continue;
      for (final (k, phrase) in distanceVoices[distance]!.indexed) {
        distanceExercise(
          level: level,
          correct: distance,
          path: write(
            'distance',
            faded(copy(phrase), 0.05),
            key: 'voice_${distance}_$k',
            target: distanceLufs,
          ),
          clock: false,
          material:
              'rec_voice_dji_${const {'near': 'close', 'mid': '30cm', 'far': '1m'}[distance]}_${k + 1}',
        );
      }
    }
  }
  for (final distance in ['near', 'far']) {
    for (final (k, clip) in clocks[distance]!.indexed) {
      distanceExercise(
        level: 1,
        correct: distance,
        path: write(
          'distance',
          faded(copy(clip), 0.05),
          key: 'clock_${distance}_$k',
          target: distanceLufs,
        ),
        clock: true,
        material: 'rec_ticktock_$distance',
      );
    }
  }

  // 4 · ¿Qué ajustarías en esta mezcla? ───────────────────────────────────
  const lead = 1.0, tail = 1.5;
  const balance = [
    ('lower', 'Bajar la música', -3.0),
    ('fine', 'Está bien así', -15.0),
    ('raise', 'Subir la música', -26.0),
  ];
  const balanceExplain = {
    'lower':
        'La música está solo 3 dB por debajo de la voz: compite con las palabras y hay que esforzarse para entender. En cine y TV, la música bajo el diálogo suele ir entre 12 y 18 dB por debajo de la voz. Había que bajarla unos 12 dB.',
    'fine':
        'La música está 15 dB por debajo de la voz, dentro del rango habitual en cine y TV (entre 12 y 18 dB por debajo del diálogo): acompaña la escena y la voz se entiende sin esfuerzo.',
    'raise':
        'La música está 26 dB por debajo de la voz: casi desaparece y la escena pierde emoción. En cine y TV suele ir entre 12 y 18 dB por debajo del diálogo. Había que subirla unos 10 dB.',
  };
  var mixIndex = 0;
  final longest = voices.map((v) => v.$2[0].length).reduce(max) / rate;
  for (final piece in musicPieces) {
    final music = load('audio_masters/music/$piece.wav');
    final seconds = music.channels[0].length / rate;
    final need = longest + lead + tail;
    final starts = seconds - need >= 5 ? [0.0, seconds - need] : [0.0];
    for (final start in starts) {
      for (final (id, _, relative) in balance) {
        final (material, voice) = voices[mixIndex % voices.length];
        final voiceLen = voice[0].length;
        final mixLen = voiceLen + ((lead + tail) * rate).round();
        final bed = faded(cut(music, start, mixLen / rate), 0.4);
        final scale = pow(
          10,
          (lufs(voice, rate) + relative - lufs(bed, rate)) / 20,
        ).toDouble();
        final offset = (lead * rate).round();
        final mix = [
          for (var c = 0; c < 2; c++)
            Float64List.fromList([
              for (var i = 0; i < mixLen; i++)
                bed[c][i] * scale +
                    (i >= offset && i - offset < voiceLen
                        ? voice[c][i - offset]
                        : 0.0),
            ]),
        ];
        mixIndex++;
        exercises.add(
          exercise(
            id: 'SD_MIX_${pad(mixIndex)}',
            drill: 'mix',
            path: write('mix', mix),
            intro: 'Diálogo con música de fondo. Escúchalo como editor.',
            question: '¿Qué ajustarías en esta mezcla?',
            options: [
              for (final (oid, label, _) in balance)
                {'id': oid, 'label': label},
            ],
            correct: id,
            explanation: balanceExplain[id]!,
            tip:
                'La voz manda: si tienes que esforzarte para entender una palabra, la música está muy alta. Si la música no se siente, no está aportando.',
            ordered: true,
            material: '$piece+$material',
            // The first five (lower, fine and raise) are free to try.
            access: mixIndex <= 5 ? 'free' : 'premium',
          ),
        );
      }
    }
  }

  // 5 · ¿Natural o comprimida? ────────────────────────────────────────────
  // A clock and a piano are peakier than a voice: this drill (and its
  // reference) sits at -26 LUFS so no peak reaches -1 dBFS (no limiter).
  const compressionLufs = -26.0;
  // Voice, piano, guitar and the clock, so the voice is not the only cue.
  const compressionLabels = [
    ('natural', 'Natural: conserva su dinámica'),
    ('compressed', 'Comprimida: la dinámica está aplastada'),
  ];
  const compressionText = {
    // kind: (intro, natural, compressed)
    'voice': (
      'Una toma de voz. Escucha la diferencia entre sílabas fuertes y suaves.',
      'La voz está natural: las sílabas fuertes y las suaves conservan su diferencia, y las pausas quedan en silencio relativo. Así suena una toma bien grabada antes de mezclar.',
      'La voz está comprimida de más: las sílabas suaves suben y las fuertes bajan, todo queda al mismo nivel y el fondo sube en las pausas. Se siente apretada, sin respiración.',
    ),
    'instrument': (
      'Una frase de instrumento. Escucha los acentos y cómo se apagan las notas.',
      'Está natural: los acentos sobresalen sobre las notas suaves y cada nota se apaga con su caída natural.',
      'Está comprimida de más: los acentos pierden golpe, las notas suaves suben al nivel de las fuertes y las colas se alargan, como si las notas no terminaran de apagarse.',
    ),
    'clock': (
      'Un reloj en una sala. Escucha cada tic y lo que pasa entre uno y otro.',
      'Está natural: cada tic golpea y se apaga rápido, y entre tic y tic la sala queda en silencio relativo.',
      'Está comprimido de más: el tic pierde golpe y entre tic y tic suben la sala y el ruido de fondo. El silencio entre golpes desaparece.',
    ),
  };
  const limitedExplain =
      'Esta toma la aplastó el limitador del micrófono inalámbrico, que actúa solo para evitar la saturación cuando la ganancia está muy alta: la voz pierde dinámica y el fondo sube entre frases. No se rompe, pero ya no se puede "descomprimir".';
  var compressionIndex = 0;
  void compressionExercise(
    String correct,
    String path,
    String material,
    String kind, {
    String? explain,
  }) {
    compressionIndex++;
    final (intro, natural, squeezed) = compressionText[kind]!;
    exercises.add(
      exercise(
        id: 'SD_COMP_${pad(compressionIndex)}',
        drill: 'compression',
        path: path,
        intro: intro,
        question: '¿Está natural o comprimida?',
        options: [
          for (final (oid, label) in compressionLabels)
            {'id': oid, 'label': label},
        ],
        correct: correct,
        explanation: explain ?? (correct == 'natural' ? natural : squeezed),
        tip:
            'No te guíes por el volumen, que está igualado: escucha si los golpes fuertes sobresalen y si el fondo sube cuando el sonido se apaga.',
        ordered: true,
        material: material,
      ),
    );
  }

  // Only material with a clearly natural dynamic (loud moments at least
  // 5.5 dB over the median) and only when the compressor takes away at
  // least 2.5 dB of it, so the answer is objective. The old narration is
  // left out: it already comes processed.
  final dynamicSources = <(String, String, List<Float64List>)>[
    for (final (k, p) in condenser.indexed) ('voice', 'condenser_${k + 1}', p),
    for (final (k, p) in distanceVoices['near']!.indexed)
      ('voice', 'rec_voice_dji_close_${k + 1}', p),
    for (final (k, p) in distanceVoices['mid']!.indexed)
      ('voice', 'rec_voice_dji_30cm_${k + 1}', p),
    for (var k = 1; k <= 3; k++)
      ('instrument', 'rec_piano_dyn_$k', rec('rec_piano_dyn_$k').channels),
    for (var k = 1; k <= 2; k++)
      ('instrument', 'rec_guitar_dyn_$k', rec('rec_guitar_dyn_$k').channels),
    for (final (k, clip) in clocks['near']!.indexed)
      ('clock', 'rec_ticktock_close_${k + 1}', clip),
  ];
  for (final (kind, material, source) in dynamicSources) {
    final squeezed = compress(copy(source));
    final before = spread(source), after = spread(squeezed);
    if (before < 5.5 || before - after < 2.5) {
      report.add(
        'compresión: $material omitida (${before.toStringAsFixed(1)} → '
        '${after.toStringAsFixed(1)} dB)',
      );
      continue;
    }
    compressionExercise(
      'natural',
      write('compression', faded(copy(source), 0.05), target: compressionLufs),
      material,
      kind,
    );
    compressionExercise(
      'compressed',
      write('compression', faded(squeezed, 0.05), target: compressionLufs),
      material,
      kind,
    );
  }
  // The DJI's own limiter, recorded: the same take, natural and limited.
  // A pair goes in only where the limiter took at least 2.5 dB away.
  final djiNatural = phrases(rec('rec_voice_dji_natural'));
  final djiLimited = phrases(rec('rec_voice_dji_limited'));
  for (var k = 0; k < min(djiNatural.length, djiLimited.length); k++) {
    final before = spread(djiNatural[k]), after = spread(djiLimited[k]);
    if (before < 5.5 || before - after < 2.5) {
      report.add(
        'limitador DJI: frase ${k + 1} omitida (${before.toStringAsFixed(1)} '
        '→ ${after.toStringAsFixed(1)} dB)',
      );
      continue;
    }
    compressionExercise(
      'natural',
      write('compression', faded(djiNatural[k], 0.05), target: compressionLufs),
      'rec_voice_dji_natural_${k + 1}',
      'voice',
    );
    compressionExercise(
      'compressed',
      write('compression', faded(djiLimited[k], 0.05), target: compressionLufs),
      'rec_voice_dji_limited_${k + 1}',
      'voice',
      explain: limitedExplain,
    );
  }

  // Guided reference: the same sound natural, moderately compressed (what
  // a normal mix does) and over-compressed, each at the same loudness.
  final guideSources = [
    ('Voz', condenser.first),
    ('Piano', rec('rec_piano_dyn_1').channels),
    ('Reloj', clocks['near']!.first),
  ];
  const guideSteps = [
    (
      'natural',
      'natural',
      'Tal como se grabó: los golpes fuertes sobresalen y los finales se apagan solos.',
    ),
    (
      'moderate',
      'comprimida con moderación',
      'Lo normal en una mezcla: la dinámica se empareja un poco y el sonido gana cuerpo, sin perder vida.',
    ),
    (
      'heavy',
      'sobrecomprimida',
      'Todo queda al mismo nivel: los golpes pierden fuerza, las colas se alargan y el fondo sube en las pausas.',
    ),
  ];
  final guide = <List<double>>[[], []];
  final cues = <Map<String, dynamic>>[];
  for (final (name, source) in guideSources) {
    for (final (step, label, detail) in guideSteps) {
      final audio = switch (step) {
        'moderate' => compress(copy(source), ratio: 3, depth: 9),
        'heavy' => compress(copy(source)),
        _ => copy(source),
      };
      final gain = pow(
        10,
        (compressionLufs - lufs(audio, rate)) / 20,
      ).toDouble();
      final start = guide[0].length / rate;
      for (var c = 0; c < 2; c++) {
        guide[c].addAll([for (final v in faded(audio, 0.05)[c]) v * gain]);
        guide[c].addAll(List<double>.filled((0.9 * rate).round(), 0));
      }
      cues.add({
        'start': double.parse(start.toStringAsFixed(2)),
        'end': double.parse(
          (start + audio[0].length / rate).toStringAsFixed(2),
        ),
        'label': '$name · $label',
        'detail': detail,
      });
    }
  }
  final guidePath = write('reference', [
    for (final c in guide) Float64List.fromList(c),
  ], target: compressionLufs);
  File(referencePath).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert({
      'tracks': [
        {'drill': 'compression', 'audio': guidePath, 'seconds': double.parse((guide[0].length / rate).toStringAsFixed(2)), 'cues': cues},
      ],
    })}\n',
  );

  // 6 · ¿Se nota el corte? ────────────────────────────────────────────────
  const gap = 0.35; // seconds of room tone before the second take speaks
  final backgrounds = <(String, Wav, Wav)>[
    // (name, background, the other noise that may appear)
    ('extractor', rec('rec_roomtone_extractor_1m'), load(ambiences[0].path)),
    ('rain', rec('rec_rain_roof'), rec('rec_roomtone_extractor_1m')),
    ('cafe', load(ambiences[0].path), rec('rec_roomtone_extractor_1m')),
  ];
  const continuityLabels = [
    ('same', 'No: el fondo sigue igual'),
    ('level', 'Sí: el fondo cambia de volumen o desaparece'),
    ('other', 'Sí: aparece otro ruido de fondo'),
    ('mic', 'Sí: cambia el micrófono (el timbre de la voz)'),
  ];
  const continuityExplain = {
    'same':
        'El corte no se nota: el fondo de las dos tomas tiene el mismo tipo de ruido y el mismo nivel, y la voz suena igual. Así se pueden pegar.',
    'level':
        'El corte se nota: el ruido de fondo de la segunda toma está 6 dB más alto o más bajo, y en el corte se oye un salto. Se corrige igualando el fondo o rellenando con room tone, el "silencio" del lugar grabado aparte.',
    'gone':
        'El corte se nota: en la segunda toma el fondo desaparece de golpe y la voz queda "en el vacío". Pasa al pegar una toma de otro lugar o una grabada después. Se corrige rellenando con room tone de la locación.',
    'other':
        'El corte se nota: en la segunda toma aparece otro ruido de fondo (por ejemplo, un extractor que se encendió). Por eso se graba room tone en cada locación: para tapar los cortes con el fondo correcto.',
    'mic':
        'El corte se nota: la frase sigue, pero la segunda parte se grabó con otro micrófono (un condensador de estudio y un inalámbrico DJI). El fondo es el mismo; cambia el timbre de la voz: su cuerpo, su brillo y cuánto de la sala se oye. En edición, las tomas que se pegan deben venir del mismo micrófono.',
  };
  void continuityExercise({
    required String correct,
    required List<Float64List> edit,
    required double cutSeconds,
    required String material,
    String? explain,
  }) {
    final n = exercises.where((e) => e['tags']['drill'] == 'continuity');
    exercises.add(
      exercise(
        id: 'SD_CONT_${pad(n.length + 1)}',
        drill: 'continuity',
        path: write('continuity', faded(edit, 0.05)),
        intro:
            'Una frase partida en dos tomas y pegada en la edición. El corte está cerca del segundo ${cutSeconds.round()}: escucha justo ahí.',
        question: '¿Se nota el corte entre las dos tomas?',
        options: [
          for (final (oid, label) in continuityLabels)
            {'id': oid, 'label': label},
        ],
        correct: correct,
        explanation: continuityExplain[explain ?? correct]!,
        tip:
            'Escucha el ruido que queda detrás y el timbre de la voz, antes y después del corte. ¿Sigue todo igual?',
        ordered: true,
        material: material,
      ),
    );
  }

  final longPhrases = voices.where((v) => v.$2[0].length > 5 * rate).toList();
  for (final (bgIndex, (bgName, bgWav, extraWav)) in backgrounds.indexed) {
    for (final (changeIndex, (correct, change)) in const [
      ('same', 'same1'),
      ('same', 'same2'),
      ('level', 'up'),
      ('level', 'down'),
      ('level', 'gone'),
      ('other', 'added'),
    ].indexed) {
      // The phrase rotates with the background, so a phrase never gives
      // the answer away.
      final (material, voice) =
          longPhrases[(changeIndex + 2 * bgIndex) % longPhrases.length];
      final split = quietestPoint(voice[0], 0.35, 0.65);
      final first = [
        for (final c in voice)
          Float64List.fromList(Float64List.sublistView(c, 0, split)),
      ];
      final second = [
        for (final c in voice)
          Float64List.fromList([
            ...List<double>.filled((gap * rate).round(), 0),
            ...Float64List.sublistView(c, split),
          ]),
      ];
      final total = bgWav.channels[0].length / rate;
      Wav at(double s) => Wav(rate, cut(bgWav, s, total - s));
      final bgA = cut(
        bgWav,
        _rng.nextDouble() *
            (total / 2 - first[0].length / rate).clamp(0, total),
        first[0].length / rate,
      );
      var bgB = cut(
        at(change == 'same2' ? total * 0.5 : total * 0.25),
        0,
        second[0].length / rate,
      );
      // Same level for both takes: 24 LU under the voice.
      final bgLevel = lufs(voice, rate) - 24;
      final scaleA = pow(10, (bgLevel - lufs(bgA, rate)) / 20).toDouble();
      var scaleB = pow(10, (bgLevel - lufs(bgB, rate)) / 20).toDouble();
      if (change == 'up') scaleB *= pow(10, 6 / 20);
      if (change == 'down') scaleB *= pow(10, -6 / 20);
      if (change == 'gone') scaleB = 0;
      if (change == 'added') {
        final extra = cut(extraWav, 3, bgB[0].length / rate);
        final e = pow(10, (bgLevel - 2 - lufs(extra, rate)) / 20).toDouble();
        bgB = [
          for (var c = 0; c < 2; c++)
            Float64List.fromList([
              for (var i = 0; i < bgB[c].length; i++)
                bgB[c][i] * scaleB + extra[c][i] * e,
            ]),
        ];
        scaleB = 1;
      }
      continuityExercise(
        correct: correct,
        edit: splice(mixInto(first, bgA, scaleA), mixInto(second, bgB, scaleB)),
        cutSeconds: first[0].length / rate,
        material: '$bgName+$material',
        explain: change == 'gone' ? 'gone' : null,
      );
    }
  }

  // Microphone change: the narration with the condenser, and from a pause
  // on, the same narration with the DJI (aligned by its loudness contour),
  // over one continuous background. Only the microphone changes.
  final condenserWav = rec('rec_voice_condenser');
  final micPairs = <(String, Wav)>[
    ('rec_voice_dji_close', rec('rec_voice_dji_close')),
    ('rec_voice_dji_30cm', rec('rec_voice_dji_30cm')),
  ];
  var micCount = 0;
  for (final (micName, djiWav) in micPairs) {
    final bc = pauseBounds(condenserWav.channels[0]);
    final bd = pauseBounds(djiWav.channels[0]);
    final map = alignContours(condenserWav.channels[0], djiWav.channels[0]);
    int? snap(int sample) {
      final target = map(sample);
      var best = -1;
      for (final b in bd) {
        if (best < 0 || (b - target).abs() < (best - target).abs()) best = b;
      }
      return (best - target).abs() <= 0.5 * rate ? best : null;
    }

    for (var i = 1; i + 1 < bc.length && micCount < 6; i += 2) {
      final a = bc[i - 1], cutC = bc[i], endC = bc[i + 1];
      final cutD = snap(cutC), endD = snap(endC);
      if (cutD == null || endD == null || endD <= cutD) continue;
      final firstLen = (cutC - a) / rate, secondLen = (endD - cutD) / rate;
      final ratio = secondLen / ((endC - cutC) / rate);
      if (firstLen < 1.5 || secondLen < 1.5 || firstLen + secondLen > 9.5) {
        continue;
      }
      if (ratio < 0.8 || ratio > 1.25) {
        report.add(
          'micrófono: corte ${i + 1} con $micName descartado '
          '(duraciones no coinciden: ${ratio.toStringAsFixed(2)})',
        );
        continue;
      }
      List<Float64List> part(Wav w, int from, int to) => [
        for (final c in w.channels)
          Float64List.fromList(Float64List.sublistView(c, from, to)),
      ];
      final first = part(condenserWav, a, cutC);
      var second = part(djiWav, cutD, endD);
      // Same loudness on both sides: only the timbre changes.
      final k = pow(10, (lufs(first, rate) - lufs(second, rate)) / 20);
      second = [
        for (final c in second)
          Float64List.fromList([for (final v in c) v * k]),
      ];
      final voiceEdit = splice(first, second);
      final bg = cut(
        rec('rec_roomtone_extractor_1m'),
        _rng.nextDouble() * 10,
        voiceEdit[0].length / rate,
      );
      micCount++;
      report.add(
        'micrófono: condensador ${(a / rate).toStringAsFixed(1)}-'
        '${(cutC / rate).toStringAsFixed(1)} s + $micName '
        '${(cutD / rate).toStringAsFixed(1)}-${(endD / rate).toStringAsFixed(1)} s '
        '(escuchar que la frase siga)',
      );
      continuityExercise(
        correct: 'mic',
        edit: mixInto(voiceEdit, bg, levelFor(first, bg, 24)),
        cutSeconds: firstLen,
        material: 'condenser+$micName',
      );
    }
  }

  // ── Catalog ──────────────────────────────────────────────────────────
  final catalog =
      jsonDecode(File(catalogPath).readAsStringSync()) as Map<String, dynamic>;
  final list = (catalog['exercises'] as List).cast<Map<String, dynamic>>();
  list.removeWhere((e) => (e['id'] as String).startsWith(idPrefix));
  list.addAll(exercises);
  File(catalogPath).writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(catalog)}\n',
  );
  final peaks = report.where((line) => line.contains('pico ')).toList();
  final worst = peaks
      .map((line) => double.parse(line.split('pico ')[1].split(' ')[0]))
      .reduce(max);
  stdout.writeln(
    '${exercises.length} ejercicios de Diseño sonoro, ${peaks.length} audios. '
    'Pico máximo: ${worst.toStringAsFixed(1)} dBFS.',
  );
  for (final drill in [
    'ambience',
    'take',
    'distance',
    'mix',
    'compression',
    'continuity',
  ]) {
    final list = exercises.where((e) => (e['tags'] as Map)['drill'] == drill);
    final byLevel = <String, int>{};
    for (final e in list) {
      final level = (e['tags'] as Map)['level'] as String;
      byLevel[level] = (byLevel[level] ?? 0) + 1;
    }
    stdout.writeln('  $drill: ${list.length} $byLevel');
  }
  for (final line in report.where((l) => !l.contains('pico '))) {
    stdout.writeln('  $line');
  }
}

// ── Recordings ──────────────────────────────────────────────────────────

/// Deep copy, so processing one exercise never touches the source.
List<Float64List> copy(List<Float64List> channels) => [
  for (final c in channels) Float64List.fromList(c),
];

/// 20 ms frame levels of [x], in dB.
List<double> frameLevels(Float64List x) {
  final frame = (0.02 * rate).round();
  return [
    for (var i = 0; i + frame <= x.length; i += frame)
      () {
        var e = 0.0;
        for (var j = i; j < i + frame; j++) {
          e += x[j] * x[j];
        }
        return 10 * log(e / frame + 1e-20) / ln10;
      }(),
  ];
}

/// Where a narration can be cut: just before the first word, the middle of
/// every pause of at least 0.25 s, and just after the last word (sample
/// indices). A pause is 30 dB under the loud syllables.
List<int> pauseBounds(Float64List x) {
  final frame = (0.02 * rate).round();
  final db = frameLevels(x);
  final sorted = [...db]..sort();
  final threshold = sorted[(sorted.length * 0.95).floor()] - 30;
  final minRun = (0.25 / 0.02).round();
  final voiced = [
    for (var i = 0; i < db.length; i++)
      if (db[i] > threshold) i,
  ];
  if (voiced.isEmpty) return [];
  final firstVoice = voiced.first * frame;
  final lastVoice = (voiced.last + 1) * frame;
  final bounds = <int>[max(0, firstVoice - (0.3 * rate).round())];
  var run = 0;
  for (var i = 0; i < db.length; i++) {
    if (db[i] <= threshold) {
      run++;
    } else {
      if (run >= minRun && (i - run) * frame > firstVoice) {
        bounds.add((i - run ~/ 2) * frame);
      }
      run = 0;
    }
  }
  bounds.add(min(x.length, lastVoice + (0.4 * rate).round()));
  return bounds;
}

/// Aligns two readings of the same text by their loudness contours (DTW on
/// 20 ms levels, each relative to its loud syllables and floored 40 dB
/// under them). Returns a function from a sample of [a] to the matching
/// sample of [b].
int Function(int) alignContours(Float64List a, Float64List b) {
  List<double> contour(Float64List x) {
    final db = frameLevels(x);
    final sorted = [...db]..sort();
    final top = sorted[(sorted.length * 0.95).floor()];
    return [for (final v in db) max(-40.0, v - top)];
  }

  final ca = contour(a), cb = contour(b);
  final n = ca.length, m = cb.length;
  final cost = Float64List((n + 1) * (m + 1))
    ..fillRange(0, (n + 1) * (m + 1), double.infinity);
  final step = Uint8List((n + 1) * (m + 1));
  cost[0] = 0;
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      final d = (ca[i - 1] - cb[j - 1]).abs();
      final diag = cost[(i - 1) * (m + 1) + j - 1];
      final up = cost[(i - 1) * (m + 1) + j];
      final left = cost[i * (m + 1) + j - 1];
      var best = diag, s = 0;
      if (up < best) {
        best = up;
        s = 1;
      }
      if (left < best) {
        best = left;
        s = 2;
      }
      cost[i * (m + 1) + j] = d + best;
      step[i * (m + 1) + j] = s;
    }
  }
  final match = List<int>.filled(n, 0);
  var i = n, j = m;
  while (i > 0 && j > 0) {
    match[i - 1] = j - 1;
    switch (step[i * (m + 1) + j]) {
      case 0:
        i--;
        j--;
      case 1:
        i--;
      default:
        j--;
    }
  }
  final frame = (0.02 * rate).round();
  return (sample) => match[(sample ~/ frame).clamp(0, n - 1)] * frame;
}

/// A narration cut at its pauses into pieces of [minS] to [maxS] seconds.
/// Each cut falls in the middle of a pause, so every piece starts and ends
/// with a little of the room. A stretch with no pause longer than [maxS]
/// is split at its quietest moment.
List<List<Float64List>> phrases(
  Wav wav, {
  double minS = 4.0,
  double maxS = 8.5,
}) {
  final x = wav.channels[0];
  final bounds = pauseBounds(x);
  if (bounds.isEmpty) return [];
  // Splits a stretch longer than maxS at its quietest moment.
  final fine = <int>[bounds.first];
  for (var k = 1; k < bounds.length; k++) {
    void split(int a, int b) {
      if ((b - a) / rate <= maxS) {
        fine.add(b);
        return;
      }
      final mid = a + quietestPoint(Float64List.sublistView(x, a, b), 0.3, 0.7);
      split(a, mid);
      split(mid, b);
    }

    split(fine.last, bounds[k]);
  }
  final out = <List<Float64List>>[];
  var i = 0;
  while (i < fine.length - 1) {
    var j = i + 1;
    while (j + 1 < fine.length && (fine[j + 1] - fine[i]) / rate <= maxS) {
      j++;
    }
    if ((fine[j] - fine[i]) / rate >= minS) {
      out.add([
        for (final c in wav.channels)
          Float64List.fromList(Float64List.sublistView(c, fine[i], fine[j])),
      ]);
    }
    i = j;
  }
  return out;
}

/// Clips of [seconds] from a steady recording (the clock), back to back,
/// skipping the first and last second.
List<List<Float64List>> clockClips(Wav wav, double seconds) {
  final total = wav.channels[0].length / rate;
  return [
    for (var s = 1.0; s + seconds <= total - 1; s += seconds)
      cut(wav, s, seconds),
  ];
}

/// Gain that puts [noise] [lu] LU under [voice].
double levelFor(List<Float64List> voice, List<Float64List> noise, double lu) =>
    pow(10, (lufs(voice, rate) - lu - lufs(noise, rate)) / 20).toDouble();

/// A heavy, obvious vocal compressor: peak detector (attack 3 ms, release
/// 120 ms), ratio 8:1, threshold 16 dB under the loud syllables. The level
/// is evened out afterwards, like make-up gain.
List<Float64List> compress(
  List<Float64List> channels, {
  double ratio = 8,
  double depth = 16,
}) {
  final x = channels[0];
  final length = x.length;
  final att = exp(-1 / (0.003 * rate));
  final rel = exp(-1 / (0.120 * rate));
  final env = Float64List(length);
  var e = 0.0;
  for (var i = 0; i < length; i++) {
    final v = x[i].abs();
    e = v > e ? att * e + (1 - att) * v : rel * e + (1 - rel) * v;
    env[i] = e;
  }
  final sorted = [for (final v in env) v]..sort();
  final loud = 20 * log(sorted[(length * 0.98).floor()] + 1e-12) / ln10;
  final threshold = loud - depth;
  return [
    for (final c in channels)
      Float64List.fromList([
        for (var i = 0; i < length; i++)
          () {
            final level = 20 * log(env[i] + 1e-12) / ln10;
            final over = level - threshold;
            final reduction = over > 0 ? over * (1 - 1 / ratio) : 0.0;
            return c[i] * pow(10, -reduction / 20);
          }(),
      ]),
  ];
}

/// How far the loud syllables stand over the median, in dB: the 95th minus
/// the 50th percentile of the 100 ms RMS while there is voice. A natural
/// voice gives 8-11 dB; a squeezed one, 3-5 dB.
double spread(List<Float64List> channels) {
  final x = channels[0];
  final win = (0.1 * rate).round();
  final levels = <double>[
    for (var i = 0; i + win <= x.length; i += win)
      () {
        var e = 0.0;
        for (var j = i; j < i + win; j++) {
          e += x[j] * x[j];
        }
        return 10 * log(e / win + 1e-20) / ln10;
      }(),
  ]..sort();
  // Leave out the pauses: windows more than 35 dB under the loudest.
  final voiced = levels.where((l) => l > levels.last - 35).toList();
  return voiced[(voiced.length * 0.95).floor().clamp(0, voiced.length - 1)] -
      voiced[voiced.length ~/ 2];
}

// ── Helpers ─────────────────────────────────────────────────────────────

String pad(int n) => n.toString().padLeft(2, '0');

/// Reads a master as 48 kHz stereo. Other rates go through ffmpeg (soxr)
/// into a temporary file.
Wav loadAt48k(String path) {
  var wav = readWav(path);
  if (wav.rate != rate) {
    final tmp = '${Directory.systemTemp.path}/sd_${path.hashCode}.wav';
    final result = Process.runSync('ffmpeg', [
      '-v', 'error', '-y', '-i', path, //
      '-af', 'aresample=resampler=soxr:precision=28',
      '-ar', '$rate', '-c:a', 'pcm_s24le', tmp,
    ]);
    if (result.exitCode != 0) {
      stderr.writeln('ffmpeg no pudo convertir $path: ${result.stderr}');
      exit(1);
    }
    wav = readWav(tmp);
    File(tmp).deleteSync();
  }
  final channels = wav.channels.length == 1
      ? [wav.channels[0], Float64List.fromList(wav.channels[0])]
      : wav.channels.sublist(0, 2);
  return Wav(rate, channels);
}

/// [seconds] of [wav] from [start], as new stereo buffers.
List<Float64List> cut(Wav wav, double start, double seconds) {
  final length = wav.channels[0].length;
  final n = (seconds * rate).round();
  final int from = (start * rate).round().clamp(0, max(0, length - n));
  return [
    for (final c in wav.channels)
      Float64List.fromList([
        for (var i = 0; i < n; i++) from + i < length ? c[from + i] : 0.0,
      ]),
  ];
}

/// Raised-cosine fade in and out of [seconds].
List<Float64List> faded(List<Float64List> channels, double seconds) {
  final f = (seconds * rate).round();
  for (final c in channels) {
    final m = min(f, c.length ~/ 2);
    for (var i = 0; i < m; i++) {
      final g = 0.5 - 0.5 * cos(pi * i / m);
      c[i] *= g;
      c[c.length - 1 - i] *= g;
    }
  }
  return channels;
}

/// A faded clip of [wav] near [start] whose peak stays under -1 dBFS once
/// at the target loudness: an ambience can hide a loud hit (a car, a
/// thunder). Moves the start 2 s at a time until one fits; null if none
/// does (no limiter: it would change the sound).
List<Float64List>? safeClip(Wav wav, double start, double seconds) {
  final total = wav.channels[0].length / rate;
  for (var attempt = 0; attempt < 20; attempt++) {
    var s = start + 2.0 * attempt;
    if (s + seconds > total) s = max(0, s - (total - seconds));
    final candidate = faded(cut(wav, s, seconds), 0.3);
    final gain = pow(10, (targetLufs - lufs(candidate, rate)) / 20);
    var peak = 0.0;
    for (final c in candidate) {
      for (final v in c) {
        peak = max(peak, v.abs());
      }
    }
    if (20 * log(peak * gain) / ln10 <= -1.2) return candidate;
  }
  return null;
}

/// Mains hum: 60 Hz and its harmonics. [buzz] adds strong odd harmonics,
/// like a dimmer or a bad ground.
List<Float64List> hum(int length, {required bool buzz}) {
  final harmonics = buzz
      ? const [1.0, 0.5, 0.7, 0.3, 0.5, 0.2, 0.35, 0.1, 0.25]
      : const [1.0, 0.45, 0.2, 0.1, 0.05];
  final x = Float64List(length);
  for (var i = 0; i < length; i++) {
    final t = i / rate;
    var v = 0.0;
    for (var h = 0; h < harmonics.length; h++) {
      v += harmonics[h] * sin(2 * pi * 60 * (h + 1) * t);
    }
    x[i] = v;
  }
  return [x, Float64List.fromList(x)];
}

/// Coil whine: a high tone at [freq] with its octave, drifting a little,
/// like a power supply or a charger under load.
List<Float64List> whine(int length, double freq) {
  final x = Float64List(length);
  var phase = 0.0;
  for (var i = 0; i < length; i++) {
    final t = i / rate;
    final f = freq + 12 * sin(2 * pi * 0.25 * t);
    phase += 2 * pi * f / rate;
    x[i] = sin(phase) + 0.25 * sin(2 * phase) + 0.1 * sin(3 * phase);
  }
  return [x, Float64List.fromList(x)];
}

/// Computer noise through the audio line: bursts of hiss between 2 and
/// 9 kHz that follow the activity, clicks, a steady 5.2 kHz whine and a
/// faint 120 Hz: energy spread over the whole spectrum.
List<Float64List> computerNoise(int length, {required int seed}) {
  final rng = Random(seed);
  final hiss = Float64List(length);
  for (var i = 0; i < length; i++) {
    hiss[i] = rng.nextDouble() * 2 - 1;
  }
  final band = lowpass(highpass(highpass(hiss, 2000), 2000), 9000);
  final x = Float64List(length);
  var gate = 0.0, target = 0.0, next = 0;
  for (var i = 0; i < length; i++) {
    if (i >= next) {
      target = rng.nextDouble() < 0.45 ? 0.3 + 0.7 * rng.nextDouble() : 0.05;
      next = i + ((0.01 + 0.08 * rng.nextDouble()) * rate).round();
    }
    gate += (target - gate) * 0.01;
    final t = i / rate;
    final click = rng.nextDouble() < 0.0004
        ? (rng.nextDouble() * 2 - 1) * 4
        : 0;
    x[i] =
        band[i] * gate +
        click +
        0.08 * sin(2 * pi * 5200 * t) +
        0.05 * sin(2 * pi * 120 * t);
  }
  return [x, Float64List.fromList(x)];
}

/// Air conditioning: pink noise darkened above ~1.5 kHz, a slow airflow
/// sway and a faint motor tone at 120 Hz.
List<Float64List> airConditioner(int length, {required int seed}) {
  final rng = Random(seed);
  List<double> channel() {
    var b0 = 0.0, b1 = 0.0, b2 = 0.0;
    final x = Float64List(length);
    for (var i = 0; i < length; i++) {
      final w = rng.nextDouble() * 2 - 1;
      b0 = 0.99765 * b0 + w * 0.0990460;
      b1 = 0.96300 * b1 + w * 0.2965164;
      b2 = 0.57000 * b2 + w * 1.0526913;
      final t = i / rate;
      final sway = 1 + 0.08 * sin(2 * pi * 0.3 * t + seed);
      x[i] =
          (b0 + b1 + b2 + w * 0.1848) * sway +
          0.02 * sin(2 * pi * 120 * t) +
          0.008 * sin(2 * pi * 240 * t);
    }
    return lowpass(x, 1500);
  }

  return [Float64List.fromList(channel()), Float64List.fromList(channel())];
}

/// Hard clipping at [fraction] of the peak: strong, obvious distortion.
List<double> hardClip(Float64List x, double fraction) {
  var peak = 0.0;
  for (final v in x) {
    peak = max(peak, v.abs());
  }
  final limit = peak * fraction;
  return [for (final v in x) v.clamp(-limit, limit).toDouble()];
}

/// Soft saturation (tanh) with [drive]; the level is evened out later.
List<double> saturate(Float64List x, double drive) {
  var peak = 0.0;
  for (final v in x) {
    peak = max(peak, v.abs());
  }
  final k = drive / peak;
  return [for (final v in x) _tanh(v * k)];
}

double _tanh(double v) {
  final e = exp(2 * v);
  return (e - 1) / (e + 1);
}

/// RBJ biquads.
List<double> peaking(Float64List x, double f, double q, double gainDb) {
  final a = pow(10, gainDb / 40).toDouble();
  final w = 2 * pi * f / rate;
  final alpha = sin(w) / (2 * q);
  final c = cos(w);
  final d0 = 1 + alpha / a;
  return runSection(x, [
    (1 + alpha * a) / d0,
    -2 * c / d0,
    (1 - alpha * a) / d0,
    -2 * c / d0,
    (1 - alpha / a) / d0,
  ]);
}

Float64List highpass(List<double> input, double f) {
  final x = input is Float64List ? input : Float64List.fromList(input);
  final w = 2 * pi * f / rate;
  final alpha = sin(w) / (2 * sqrt1_2);
  final c = cos(w);
  final d0 = 1 + alpha;
  return runSection(x, [
    (1 + c) / 2 / d0,
    -(1 + c) / d0,
    (1 + c) / 2 / d0,
    -2 * c / d0,
    (1 - alpha) / d0,
  ]);
}

Float64List lowpass(List<double> input, double f) {
  final x = input is Float64List ? input : Float64List.fromList(input);
  final w = 2 * pi * f / rate;
  final alpha = sin(w) / (2 * sqrt1_2);
  final c = cos(w);
  final d0 = 1 + alpha;
  return runSection(x, [
    (1 - c) / 2 / d0,
    (1 - c) / d0,
    (1 - c) / 2 / d0,
    -2 * c / d0,
    (1 - alpha) / d0,
  ]);
}

List<double> highShelf(Float64List x, double f, double gainDb) {
  final a = pow(10, gainDb / 40).toDouble();
  final w = 2 * pi * f / rate;
  final c = cos(w), s = sin(w);
  final alpha = s / 2 * sqrt(2);
  final r = 2 * sqrt(a) * alpha;
  final b0 = a * ((a + 1) + (a - 1) * c + r);
  final b1 = -2 * a * ((a - 1) + (a + 1) * c);
  final b2 = a * ((a + 1) + (a - 1) * c - r);
  final d0 = (a + 1) - (a - 1) * c + r;
  final d1 = 2 * ((a - 1) - (a + 1) * c);
  final d2 = (a + 1) - (a - 1) * c - r;
  return runSection(x, [b0 / d0, b1 / d0, b2 / d0, d1 / d0, d2 / d0]);
}

/// Sample index of the quietest 120 ms between [from] and [to] (fractions
/// of the length): a pause where the voice can be cut in two takes.
int quietestPoint(Float64List x, double from, double to) {
  final win = (0.12 * rate).round();
  final start = (x.length * from).round();
  final end = (x.length * to).round();
  var best = start;
  var bestEnergy = double.infinity;
  for (var i = start; i + win < end; i += win ~/ 4) {
    var e = 0.0;
    for (var j = i; j < i + win; j++) {
      e += x[j] * x[j];
    }
    if (e < bestEnergy) {
      bestEnergy = e;
      best = i + win ~/ 2;
    }
  }
  return best;
}

List<Float64List> mixInto(
  List<Float64List> voice,
  List<Float64List> background,
  double scale,
) => [
  for (var c = 0; c < 2; c++)
    Float64List.fromList([
      for (var i = 0; i < voice[c].length; i++)
        voice[c][i] + background[c][i] * scale,
    ]),
];

/// Butt splice of two takes with a 10 ms crossfade, like an edit.
List<Float64List> splice(List<Float64List> a, List<Float64List> b) {
  final x = (0.010 * rate).round();
  return [
    for (var c = 0; c < 2; c++)
      Float64List.fromList([
        ...Float64List.sublistView(a[c], 0, a[c].length - x),
        for (var i = 0; i < x; i++)
          a[c][a[c].length - x + i] * (1 - i / x) + b[c][i] * (i / x),
        ...Float64List.sublistView(b[c], x),
      ]),
  ];
}
