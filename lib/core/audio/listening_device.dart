import 'package:flutter/material.dart';

import '../../features/exercises/models/exercise.dart';
import '../session/mock_session.dart';

/// Where the listener plays the exercises. A phone speaker barely plays
/// anything under ~250 Hz, so exercises whose answer lives down there are
/// left out on a phone; headphones and monitors get them all.
enum ListeningDevice {
  phone('Altavoz del celular', 'Celular', Icons.smartphone_rounded),
  headphones('Audífonos', 'Audífonos', Icons.headphones_rounded),
  monitors('Monitores de estudio', 'Monitores', Icons.speaker_rounded);

  const ListeningDevice(this.label, this.short, this.icon);

  final String label;
  final String short;
  final IconData icon;

  /// The device chosen, or null until the listener is asked.
  static ListeningDevice? get current {
    final saved = MockSession.listeningDevice;
    for (final device in values) {
      if (device.name == saved) return device;
    }
    return null;
  }

  /// Below this, a phone speaker plays almost nothing.
  static const phoneLowLimitHz = 250.0;

  /// Whether [exercise] needs headphones or monitors to be heard: its
  /// answer lives in the deep lows. `tags.playback: full` marks it
  /// explicitly (e.g. a 60 Hz hum or a boomy voice in Diseño sonoro).
  static bool needsFullRange(Exercise exercise) {
    final tags = exercise.tags;
    if (tags['playback'] == 'full') return true;
    final frequency = double.tryParse(tags['frequency'] ?? tags['base'] ?? '');
    if (frequency == null || frequency >= phoneLowLimitHz) return false;
    return switch (exercise.type) {
      'tone_frequency' || 'tone_compare' => true,
      // Cutting lows the speaker cannot play changes nothing it can play.
      'eq_band' when tags['source'] == 'filter' => tags['kind'] == 'hpf',
      'eq_band' => true,
      _ => false,
    };
  }

  /// Whether [exercise] can be heard on the current device. Before the
  /// listener chooses, everything is allowed.
  static bool allows(Exercise exercise) =>
      current != ListeningDevice.phone || !needsFullRange(exercise);
}
