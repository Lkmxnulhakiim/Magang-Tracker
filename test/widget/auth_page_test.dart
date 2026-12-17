import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magtra/features/auth/presentation/auth_page.dart';

void main() {
  group('AuthPage UI & Form', () {
    testWidgets('renders login view by default and switches to register',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: AuthPage()),
      );

      // Cek tombol awal Masuk
      expect(find.text('Masuk'), findsWidgets);
      expect(find.text('Belum punya akun?  '), findsOneWidget);
      expect(find.text('Daftar'), findsOneWidget);

      // Tekan tombol pindah ke mode daftar
      await tester.ensureVisible(find.text('Daftar'));
      await tester.tap(find.text('Daftar'));
      await tester.pumpAndSettle();

      // Cek apakah form berubah ke Daftar
      expect(find.text('Buat akun baru'), findsOneWidget);
      expect(find.text('Sudah punya akun?  '), findsOneWidget);
    });

    testWidgets('shows validation errors when submitting empty form',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: AuthPage()),
      );

      // Cari tombol aksi submit (Masuk)
      final submitButton = find.widgetWithText(FilledButton, 'Masuk');
      expect(submitButton, findsOneWidget);

      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pump();

      // Validasi Form TextFormField memunculkan pesan error wajib diisi
      expect(find.text('Masukkan email yang valid.'), findsOneWidget);
      expect(find.text('Password minimal 6 karakter.'), findsOneWidget);
    });
  });
}
