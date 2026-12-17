import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magtra/features/home/presentation/about_page.dart';

void main() {
  group('AboutPage', () {
    testWidgets('shows app identity, version, and feature list',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: AboutPage()),
      );

      expect(find.text('Tentang MagangTracker'), findsOneWidget);
      expect(find.text('MagangTracker'), findsOneWidget);
      expect(find.text('Versi 1.0.0'), findsOneWidget);
      expect(find.text('Tentang Aplikasi'), findsOneWidget);
      expect(find.text('Fitur Utama'), findsOneWidget);
      expect(find.text('Manajemen lamaran magang'), findsOneWidget);
      expect(find.text('Check-in dan logbook harian'), findsOneWidget);
      expect(find.text('Verifikasi alumni'), findsNothing);

      await tester.scrollUntilVisible(
        find.textContaining('Universitas Maritim Raja Ali Haji'),
        200,
      );
      expect(
          find.textContaining('Universitas Maritim Raja Ali Haji'),
          findsOneWidget);
    });
  });
}
