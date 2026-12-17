# Firestore rules MagangTracker

Aturan akses berada di `backend/firestore/firestore.rules` dan sudah didaftarkan pada `firebase.json`.

## Publikasikan aturan ke Firebase

Jalankan dari folder utama project (folder yang berisi `firebase.json`):

```bash
firebase login
firebase use magang-tracker-01
firebase deploy --only firestore:rules
```

Jika Firebase CLI belum terpasang:

```bash
npm install -g firebase-tools
```

Pastikan akun Firebase yang digunakan memiliki akses ke project `magang-tracker-01`. Jangan mengganti rules dengan `allow read, write: if true` karena itu membuka seluruh database.

## Struktur akses saat ini

- `users/{uid}`: pengguna dapat membaca dan memperbarui profil miliknya; admin dengan custom claim `admin=true` dapat mengelola profil.
- `jobs`: pengguna yang login dapat membaca lowongan berstatus `published`; penyedia dapat membuat dan mengelola lowongan miliknya.
- `applications`: mahasiswa dapat membuat dan membaca lamaran miliknya; pemilik lowongan dapat membaca serta memperbarui status seleksi lamaran lowongan; mahasiswa hanya dapat membatalkan pengajuan direktori saat status `menunggu`.
- `logbooks`: mahasiswa hanya dapat mengelola logbook miliknya.
- `chats`: hanya peserta percakapan yang dapat mengakses chat.
- `notifications`: pengguna hanya dapat membaca notifikasi miliknya.

Catatan: admin harus diberi custom claim melalui proses tepercaya (Admin SDK/Cloud Functions). Memilih peran admin dari aplikasi publik tidak diizinkan.

## Koleksi detail lowongan

Halaman detail menggunakan dua koleksi tambahan:

- `savedJobs`: mahasiswa dapat menyimpan/menghapus lowongan miliknya sendiri. Query harus dibatasi dengan `where('userId', isEqualTo: uid)`.
- `jobReports`: pengguna yang login dapat mengirim laporan untuk lowongan yang ada. Pengguna hanya dapat membaca laporan miliknya; admin dengan custom claim `admin=true` dapat membaca dan memoderasi semua laporan.

Setelah memperbarui rules untuk kedua koleksi tersebut, deploy ulang:

```bash
firebase deploy --only firestore:rules
```


Pengajuan dari Direktori Perusahaan menggunakan koleksi `applications` yang sama dengan lamaran lowongan. Dokumen pengajuan direktori memuat `uid`, `studentId`, `companyId`, `companyName`, `posisi`, `tanggalMulai`, `tanggalSelesai`, `motivasi`, `cvUrl` (path privat atau null), `status: menunggu`, dan `createdAt`. Detail perubahan dan langkah uji ada di `docs/CAMERA_AND_COMPANY_APPLICATION_FIX.md`.
