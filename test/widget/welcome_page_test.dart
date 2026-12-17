import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magtra/features/auth/presentation/welcome_page.dart';

void main() {
  group('WelcomePage', () {
    testWidgets('renders app identity and foundation notice',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: WelcomePage()),
      );

      expect(find.text('MagangTracker'), findsOneWidget);
      expect(
        find.text('Satu tempat untuk mencari peluang magang, mengelola proses seleksi, dan mencatat perjalanan magang.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Fondasi project dibuat'),
        findsOneWidget,
      );
    });
  });
}
