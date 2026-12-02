import 'package:ear_trainer/core/audio/listening_device.dart';
import 'package:ear_trainer/core/audio/listening_prompt.dart';
import 'package:ear_trainer/core/session/mock_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the chip asks where to listen and remembers it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await MockSession.load();
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ListeningDeviceChip())),
    );
    expect(find.text('¿Dónde vas a escuchar?'), findsOneWidget);

    await tester.tap(find.byType(InkWell));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Altavoz del celular'));
    await tester.pumpAndSettle();

    expect(ListeningDevice.current, ListeningDevice.phone);
    expect(find.text('Escuchando en: Celular'), findsOneWidget);
    expect(find.textContaining('se abren más ejercicios'), findsOneWidget);
  });
}
