# MagangTracker — Implementasi Awal Backend

Project Flutter untuk pengelolaan magang dengan tiga role: mahasiswa, perusahaan/penyedia, dan admin.

## Integrasi yang disiapkan

- Firebase Authentication: email/password, verifikasi email, reset password.
- Cloud Firestore: profil, lowongan, lamaran, dan logbook.
- Supabase Storage: bucket privat `dokumen-magang` (policy dan instruksi tersedia).
- UI: login/registrasi, dashboard, daftar lowongan, detail lowongan, lamaran mahasiswa, logbook dasar, chat ringkas, direktori perusahaan, dan profil.
- Detail lowongan: tab deskripsi/kualifikasi, informasi periode/deadline/uang saku jika tersedia, simpan lowongan, laporkan lowongan, dan kirim lamaran.

## Konfigurasi Firebase Android

Paket ini sudah menyertakan runner Android, `android/app/google-services.json`, dan `lib/firebase_options.dart` untuk aplikasi Android pada project `magang-tracker-01`. Package name Android pada Gradle adalah `com.example.magang_tracker`.


```bash
dart pub global activate flutterfire_cli
npm install -g firebase-tools
firebase login
flutterfire configure --project=magang-tracker-01 --platforms=android
```

## Menjalankan

```bash
flutter pub get
flutter analyze
flutter run
```



