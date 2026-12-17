import 'package:flutter_test/flutter_test.dart';
import 'package:magtra/core/config/app_config.dart';

void main() {
  group('AppConfig', () {
    test('exposes Supabase endpoint and publishable key', () {
      expect(AppConfig.supabaseUrl, startsWith('https://'));
      expect(AppConfig.supabasePublishableKey, startsWith('sb_publishable_'));
    });

    test('exposes Firebase project identifiers', () {
      expect(AppConfig.firebaseProjectId, isNotEmpty);
      expect(AppConfig.firebaseAuthDomain, contains('.firebaseapp.com'));
      expect(AppConfig.firebaseApiKey, isNotEmpty);
      expect(AppConfig.firebaseMessagingSenderId, matches(RegExp(r'^\d+$')));
      expect(AppConfig.firebaseWebAppId, contains(':web:'));
    });
  });
}
