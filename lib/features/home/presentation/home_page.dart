import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/backend_service.dart';
import '../../admin/presentation/admin_page.dart';
import 'company_application_page.dart';
import 'perusahaan_applications_page.dart';
import '../../jobs/presentation/job_detail_page.dart';
import '../../logbook/presentation/logbook_page.dart';
import 'support_page.dart';
import 'about_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.user});
  final User user;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;
  Map<String, dynamic>? _profile;
  Object? _profileError;

  @override
  void initState() {
    super.initState();
    unawaited(LogbookPhotoRecovery.ensureRetrieved());
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    try {
      // Beri waktu singkat jika dokumen profil baru saja dibuat setelah registrasi.
      for (var attempt = 0; attempt < 4; attempt++) {
        final data = await BackendService.getUserProfile(widget.user.uid);
        if (data != null) {
          if (!mounted) {
            return;
          }
          setState(() {
            _profile = data;
            _profileError = null;
          });
          return;
        }
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
      if (mounted) {
        setState(() => _profile = <String, dynamic>{});
      }
    } catch (error) {
      if (mounted) {
        setState(() => _profileError = error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_profileError != null) {
      return Scaffold(body: _ProfileLoadError(onRetry: _loadProfile));
    }
    if (_profile == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_profile!.isEmpty || _profile!['role'] == null) {
      return Scaffold(
          body: _ProfileSetupPage(user: widget.user, onSaved: _loadProfile));
    }
    final role = (_profile!['role'] ?? 'mahasiswa').toString();
    final bool isAdmin = role == 'admin';
    final bool isCompany = role == 'perusahaan';

    final pages = isAdmin
        ? [
            _AdminDashboardPage(user: widget.user, profile: _profile!),
            const AdminPage(),
          ]
        : isCompany
            ? [
                _OverviewPage(
                    profile: _profile!,
                    role: role,
                    uid: widget.user.uid,
                    accountStatus: (_profile!['status'] ?? '').toString(),
                    onOpenApplications: () => setState(() => _index = 1)),
                PerusahaanApplicationsPage(uid: widget.user.uid),
                _ChatPage(uid: widget.user.uid),
                _ProfilePage(
                    user: widget.user,
                    profile: _profile!,
                    onProfileChanged: _loadProfile),
              ]
            : [
                _OverviewPage(
                    profile: _profile!,
                    role: role,
                    uid: widget.user.uid,
                    accountStatus: (_profile!['status'] ?? '').toString(),
                    onOpenApplications: () => setState(() => _index = 1)),
                _ApplicationsPage(uid: widget.user.uid),
                LogbookPage(
                  role: role,
                  uid: widget.user.uid,
                  profile: _profile!,
                  onOpenProfile: () => setState(() => _index = 4),
                ),
                _ChatPage(uid: widget.user.uid),
                _ProfilePage(
                    user: widget.user,
                    profile: _profile!,
                    onProfileChanged: _loadProfile),
              ];

    final destinations = isAdmin
        ? const [
            NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard_rounded),
                label: 'Dashboard'),
            NavigationDestination(
                icon: Icon(Icons.admin_panel_settings_outlined),
                selectedIcon: Icon(Icons.admin_panel_settings),
                label: 'Kelola'),
          ]
        : isCompany
            ? const [
                NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Beranda'),
                NavigationDestination(
                    icon: Icon(Icons.people_outline),
                    selectedIcon: Icon(Icons.people),
                    label: 'Pelamar'),
                NavigationDestination(
                    icon: Icon(Icons.chat_bubble_outline),
                    selectedIcon: Icon(Icons.chat_bubble),
                    label: 'Chat'),
                NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person),
                    label: 'Profil'),
              ]
            : const [
                NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: 'Beranda'),
                NavigationDestination(
                    icon: Icon(Icons.work_outline_rounded),
                    selectedIcon: Icon(Icons.work_rounded),
                    label: 'Lamaran'),
                NavigationDestination(
                    icon: Icon(Icons.menu_book_outlined),
                    selectedIcon: Icon(Icons.menu_book_rounded),
                    label: 'Logbook'),
                NavigationDestination(
                    icon: Icon(Icons.chat_bubble_outline),
                    selectedIcon: Icon(Icons.chat_bubble),
                    label: 'Chat'),
                NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person),
                    label: 'Profil'),
              ];

    // Pastikan index tidak out of bounds saat beralih role
    final safeIndex = _index >= pages.length ? 0 : _index;

    return Scaffold(
      body: pages[safeIndex],
      bottomNavigationBar: isAdmin
          ? NavigationBarTheme(
              data: NavigationBarThemeData(
                indicatorColor: const Color(0xFFD8E9FF),
                iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
                    color: states.contains(WidgetState.selected)
                        ? const Color(0xFF0B1C30)
                        : const Color(0xFF657187))),
                labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
                    fontSize: 11,
                    fontWeight: states.contains(WidgetState.selected)
                        ? FontWeight.w800
                        : FontWeight.w500,
                    color: states.contains(WidgetState.selected)
                        ? const Color(0xFF0B1C30)
                        : const Color(0xFF657187))),
              ),
              child: NavigationBar(
                selectedIndex: safeIndex,
                onDestinationSelected: (i) => setState(() => _index = i),
                destinations: destinations,
              ),
            )
          : NavigationBar(
              selectedIndex: safeIndex,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: destinations,
            ),
    );
  }
}

class _AdminDashboardPage extends StatelessWidget {
  const _AdminDashboardPage({required this.user, required this.profile});

  final User user;
  final Map<String, dynamic> profile;

  @override
  Widget build(BuildContext context) {
    final name = (profile['name'] ?? 'Admin').toString().trim();
    return ListView(
      padding: EdgeInsets.fromLTRB(18, 16 + MediaQuery.of(context).padding.top, 18, 28),
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4D6),
                borderRadius: BorderRadius.circular(20),
              ),
              child: CircleAvatar(
                radius: 26,
                backgroundColor: const Color(0xFFFFE7A3),
                child: Text(name.isEmpty ? 'A' : name[0].toUpperCase(),
                    style: const TextStyle(
                        color: Color(0xFF172B4D), fontWeight: FontWeight.w900, fontSize: 18)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  const Text('Welcome Back',
                      style: TextStyle(
                          color: Color(0xFF85858D),
                          fontSize: 13,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 2),
                  Text(name,
                      style: const TextStyle(
                          color: Color(0xFF172B4D),
                          fontSize: 20,
                          fontWeight: FontWeight.w800)),
                ])),
            IconButton(
              onPressed: () => _confirmSignOut(context),
              icon: const Icon(Icons.logout_rounded),
              style: IconButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF172B4D),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFB923), Color(0xFFF5A623)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFFB923).withValues(alpha: 0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(children: [
            const Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('Dashboard\nAdministrator',
                      style: TextStyle(
                          color: Color(0xFF172B4D),
                          fontSize: 22,
                          height: 1.2,
                          fontWeight: FontWeight.w900)),
                  SizedBox(height: 8),
                  Text('Kelola verifikasi, lowongan, dan pengguna.',
                      style: TextStyle(
                          color: Color(0xFF172B4D),
                          fontSize: 13,
                          height: 1.3,
                          fontWeight: FontWeight.w500)),
                ])),
            const SizedBox(width: 12),
            const SizedBox(width: 12),
            Image.asset('assets/images/fox_excited.png',
                height: 100, width: 80, fit: BoxFit.contain),
          ]),
        ),
        const SizedBox(height: 24),
        Text('Ringkasan Platform',
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: BackendService.db
              .collection('users')
              .where('status', isEqualTo: 'pending_verification')
              .snapshots(),
          builder: (context, snapshot) => _StatCard(
            label: 'Akun menunggu verifikasi',
            value: snapshot.hasData ? '${snapshot.data!.docs.length}' : '-',
            icon: Icons.pending_actions_outlined,
          ),
        ),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: BackendService.db.collection('jobs').snapshots(),
          builder: (context, snapshot) => _StatCard(
            label: 'Total lowongan',
            value: snapshot.hasData ? '${snapshot.data!.docs.length}' : '-',
            icon: Icons.work_outline_rounded,
          ),
        ),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: BackendService.db.collection('users').snapshots(),
          builder: (context, snapshot) => _StatCard(
            label: 'Total pengguna',
            value: snapshot.hasData ? '${snapshot.data!.docs.length}' : '-',
            icon: Icons.people_outline_rounded,
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Gunakan menu Panel Admin untuk verifikasi akun, moderasi lowongan, dan kelola pengguna.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFF657187), fontSize: 12),
        ),
      ],
    );
  }
}

class _ProfileLoadError extends StatelessWidget {
  const _ProfileLoadError({required this.onRetry});
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, size: 52),
            const SizedBox(height: 14),
            const Text('Profil belum bisa dimuat',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text(
                'Periksa koneksi internet dan aturan akses Firestore, lalu coba lagi.',
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi')),
          ]),
        ),
      );
}

class _ProfileSetupPage extends StatefulWidget {
  const _ProfileSetupPage({required this.user, required this.onSaved});
  final User user;
  final Future<void> Function() onSaved;

  @override
  State<_ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<_ProfileSetupPage> {
  late final TextEditingController _name = TextEditingController(
    text: widget.user.displayName ?? '',
  );
  String _role = 'mahasiswa';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Nama lengkap wajib diisi.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await BackendService.createUserProfile(
        user: widget.user,
        name: _name.text.trim(),
        role: _role,
      );
      await widget.onSaved();
    } catch (error) {
      if (mounted) {
        setState(
            () => _error = 'Profil gagal disimpan. Periksa aturan Firestore.');
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.person_add_alt_1_rounded, size: 54),
                  const SizedBox(height: 16),
                  Text('Lengkapi profil MagangTracker',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 8),
                  const Text(
                      'Akun ini belum memiliki dokumen profil di Firestore. Lengkapi data berikut untuk melanjutkan.',
                      textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  TextField(
                      controller: _name,
                      decoration:
                          const InputDecoration(labelText: 'Nama lengkap')),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _role,
                    decoration:
                        const InputDecoration(labelText: 'Daftar sebagai'),
                    items: const [
                      DropdownMenuItem(
                          value: 'mahasiswa', child: Text('Mahasiswa')),
                      DropdownMenuItem(
                          value: 'perusahaan',
                          child: Text('Penyedia lowongan')),
                    ],
                    onChanged: _saving
                        ? null
                        : (value) =>
                            setState(() => _role = value ?? 'mahasiswa'),
                  ),
                  const SizedBox(height: 8),
                  Text('Email: ${widget.user.email ?? '-'}',
                      style: Theme.of(context).textTheme.bodySmall),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const CircularProgressIndicator()
                        : const Text('Simpan profil'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                      onPressed: _saving
                          ? null
                          : () => _confirmSignOut(context),
                      child: const Text('Keluar')),
                ]),
          ),
        ),
      );
}

Future<void> _confirmSignOut(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Keluar dari akun?'),
      content: const Text(
          'Apakah Anda yakin ingin keluar dari akun MagangTracker?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Keluar'),
        ),
      ],
    ),
  );
  if (confirmed == true) {
    await FirebaseAuth.instance.signOut();
  }
}

class _FirestoreErrorPanel extends StatelessWidget {
  const _FirestoreErrorPanel(
      {required this.title, required this.message, this.onRetry});
  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_outline_rounded, size: 48),
            const SizedBox(height: 14),
            Text(title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Muat ulang')),
            ],
          ]),
        ),
      );
}

class _CompanyDashboardPage extends StatelessWidget {
  const _CompanyDashboardPage({
    required this.name,
    required this.uid,
    required this.accountStatus,
    required this.profile,
  });

  final String name;
  final String uid;
  final String accountStatus;
  final Map<String, dynamic> profile;

  @override
  Widget build(BuildContext context) {
    final isVerified = accountStatus == 'verified';
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 50, 18, 28),
      children: [
        // Header dengan greeting
        Row(children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4D6),
              borderRadius: BorderRadius.circular(20),
            ),
            child: CircleAvatar(
              radius: 26,
              backgroundColor: const Color(0xFFFFE7A3),
              child: Text(name.isEmpty ? 'P' : name[0].toUpperCase(),
                  style: const TextStyle(
                      color: Color(0xFF172B4D), fontWeight: FontWeight.w900, fontSize: 18)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                const Text('Welcome Back',
                    style: TextStyle(
                        color: Color(0xFF85858D),
                        fontSize: 13,
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(name,
                    style: const TextStyle(
                        color: Color(0xFF172B4D),
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
              ])),
        ]),
        const SizedBox(height: 20),

        // Banner dengan maskot
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFB923), Color(0xFFF5A623)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFFB923).withValues(alpha: 0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  const Text('Kelola\nRekrutmen!',
                      style: TextStyle(
                          color: Color(0xFF172B4D),
                          fontSize: 22,
                          height: 1.2,
                          fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  const Text('Pantau lowongan dan proses pelamar.',
                      style: TextStyle(
                          color: Color(0xFF172B4D),
                          fontSize: 13,
                          height: 1.3,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: isVerified
                        ? () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => _JobsPage(
                                      role: 'perusahaan',
                                      uid: uid,
                                      accountStatus: accountStatus,
                                      publisherName: name,
                                      companyProfile: profile,
                                    )))
                        : null,
                    icon: const Icon(Icons.add_business_outlined, size: 18),
                    label: const Text('Pasang Lowongan'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF172B4D),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      elevation: 0,
                    ),
                  ),
                ])),
            const SizedBox(width: 12),
            Image.asset('assets/images/fox_excited.png', height: 120, width: 100, fit: BoxFit.contain),
          ]),
        ),
        if (!isVerified) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(
              color: Color(0xFFFFF5D6),
              borderRadius: BorderRadius.all(Radius.circular(16)),
            ),
            child: const Row(children: [
              Icon(Icons.info_outline, color: Color(0xFFF5A623)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                    'Akun belum terverifikasi. Anda dapat memasang lowongan setelah admin menyetujui akun.',
                    style: TextStyle(fontSize: 13)),
              ),
            ]),
          ),
        ],
        const SizedBox(height: 24),

        // Section Stats
        const Row(children: [
          Icon(Icons.bar_chart_rounded, color: Color(0xFFF5A623), size: 24),
          SizedBox(width: 6),
          Text('Ringkasan',
              style: TextStyle(
                  color: Color(0xFF172B4D),
                  fontSize: 20,
                  fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 14),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: BackendService.db
              .collection('jobs')
              .where('ownerId', isEqualTo: uid)
              .snapshots(),
          builder: (context, snapshot) => _StatCard(
            label: 'Lowongan saya',
            value: snapshot.hasData ? '${snapshot.data!.docs.length}' : '-',
            icon: Icons.work_outline_rounded,
          ),
        ),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: BackendService.db
              .collection('applications')
              .where('ownerId', isEqualTo: uid)
              .snapshots(),
          builder: (context, snapshot) => _StatCard(
            label: 'Total pelamar',
            value: snapshot.hasData ? '${snapshot.data!.docs.length}' : '-',
            icon: Icons.people_outline_rounded,
          ),
        ),
      ],
    );
  }
}

class _OverviewPage extends StatelessWidget {
  const _OverviewPage(
      {required this.profile,
      required this.role,
      required this.uid,
      required this.accountStatus,
      required this.onOpenApplications});
  final Map<String, dynamic> profile;
  final String role;
  final String uid;
  final String accountStatus;
  final VoidCallback onOpenApplications;

  @override
  Widget build(BuildContext context) {
    final name = (profile['name'] ?? 'Pengguna').toString();
    final firstName = name.trim().split(' ').first;

    // Tampilan khusus untuk Administrator: Simpel & fokus ke metrik sistem
    if (role == 'admin') {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PANEL KONTROL SISTEM',
                      style: TextStyle(
                        color: Color(0xFF8792A5),
                        fontSize: 11,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Halo, $firstName',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                    const Text('Selamat bertugas mengelola platform MagangTracker.'),
                  ],
                ),
              ),
              CircleAvatar(
                radius: 26,
                backgroundColor: const Color(0xFFFFE7A3),
                child: Text(
                  name.isEmpty ? 'A' : name[0].toUpperCase(),
                  style: const TextStyle(
                      color: Color(0xFF172B4D), fontWeight: FontWeight.w900, fontSize: 18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text('Status Platform', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 16),
          // 1. Akun Menunggu Verifikasi
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: BackendService.db
                .collection('users')
                .where('status', isEqualTo: 'pending_verification')
                .snapshots(),
            builder: (context, snapshot) {
              final count = snapshot.data?.docs.length ?? 0;
              return _StatCard(
                label: 'Akun menunggu verifikasi',
                value: snapshot.hasData ? '$count' : '—',
                icon: Icons.pending_actions_outlined,
              );
            },
          ),
          const SizedBox(height: 10),
          // 2. Lowongan Aktif
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: BackendService.db.collection('jobs').snapshots(),
            builder: (context, snapshot) {
              final count = snapshot.data?.docs.length ?? 0;
              return _StatCard(
                label: 'Total lowongan terdaftar',
                value: snapshot.hasData ? '$count' : '—',
                icon: Icons.work_outline_rounded,
              );
            },
          ),
          const SizedBox(height: 10),
          // 3. Total Pengguna
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: BackendService.db.collection('users').snapshots(),
            builder: (context, snapshot) {
              final count = snapshot.data?.docs.length ?? 0;
              return _StatCard(
                label: 'Total pengguna terdaftar',
                value: snapshot.hasData ? '$count' : '—',
                icon: Icons.people_outline_rounded,
              );
            },
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F4FF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFD8E4FF)),
            ),
            child: const Row(
              children: [
                Icon(Icons.shield_outlined, color: Color(0xFF005380)),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Gunakan tab Admin pada navigasi bawah untuk memproses verifikasi, moderasi lowongan, atau mengelola pengguna.',
                    style: TextStyle(color: Color(0xFF334A60), fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (role == 'perusahaan') {
      return _CompanyDashboardPage(
        name: name,
        uid: uid,
        accountStatus: accountStatus,
        profile: profile,
      );
    }

    final isStudent = role == 'mahasiswa';
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 50, 18, 28),
      children: [
        // Header dengan greeting
        Row(children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4D6),
              borderRadius: BorderRadius.circular(20),
            ),
            child: CircleAvatar(
              radius: 26,
              backgroundColor: const Color(0xFFFFE7A3),
              child: Text(name.isEmpty ? 'U' : name[0].toUpperCase(),
                  style: const TextStyle(
                      color: Color(0xFF172B4D), fontWeight: FontWeight.w900, fontSize: 18)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                const Text('Welcome Back',
                    style: TextStyle(
                        color: Color(0xFF85858D),
                        fontSize: 13,
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(name,
                    style: const TextStyle(
                        color: Color(0xFF172B4D),
                        fontSize: 20,
                        fontWeight: FontWeight.w800)),
              ])),
        ]),
        const SizedBox(height: 20),

        // Search bar
        GestureDetector(
          onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => _JobsPage(
                        role: role,
                        uid: uid,
                        accountStatus: accountStatus,
                        publisherName: name,
                      ))),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(children: [
              Icon(Icons.search, color: Colors.grey[400]),
              const SizedBox(width: 12),
              Text('Cari lowongan magang...',
                  style: TextStyle(color: Colors.grey[400], fontSize: 15)),
            ]),
          ),
        ),
        const SizedBox(height: 20),

        // Banner dengan maskot
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFB923), Color(0xFFF5A623)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFFB923).withValues(alpha: 0.3),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(children: [
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  const Text('Track Your\nMagang Progress!',
                      style: TextStyle(
                          color: Color(0xFF172B4D),
                          fontSize: 22,
                          height: 1.2,
                          fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  const Text('Stay organized,\nachieve more!',
                      style: TextStyle(
                          color: Color(0xFF172B4D),
                          fontSize: 13,
                          height: 1.3,
                          fontWeight: FontWeight.w500)),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => _JobsPage(
                                  role: role,
                                  uid: uid,
                                  accountStatus: accountStatus,
                                  publisherName: name,
                                ))),
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    label: const Text('View Details'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF172B4D),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      elevation: 0,
                    ),
                  ),
                ])),
            const SizedBox(width: 12),
            Image.asset('assets/images/fox_excited.png', height: 120, width: 100, fit: BoxFit.contain),
          ]),
        ),
        const SizedBox(height: 24),

        // Section Recommended dengan See All
        Row(children: [
          const Icon(Icons.local_fire_department, color: Color(0xFFF5A623), size: 24),
          const SizedBox(width: 6),
          const Text('Recommended',
              style: TextStyle(
                  color: Color(0xFF172B4D),
                  fontSize: 20,
                  fontWeight: FontWeight.w800)),
          const Spacer(),
          TextButton(
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => _JobsPage(
                          role: role,
                          uid: uid,
                          accountStatus: accountStatus,
                          publisherName: name,
                        ))),
            child: const Row(children: [
              Text('See All'),
              SizedBox(width: 4),
              Icon(Icons.arrow_forward, size: 16),
            ]),
          ),
        ]),
        const SizedBox(height: 14),

        // Stats cards
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: BackendService.db
              .collection('jobs')
              .where('status', isEqualTo: 'published')
              .snapshots(),
          builder: (context, snapshot) {
            final count = snapshot.data?.docs.length ?? 0;
            return _StatCard(
                label: 'Lowongan tersedia',
                value: snapshot.hasData ? '$count' : '—',
                icon: Icons.work_outline_rounded);
          },
        ),
        const SizedBox(height: 10),
        if (isStudent)
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: BackendService.db
                .collection('applications')
                .where('studentId', isEqualTo: profile['uid'])
                .snapshots(),
            builder: (context, snapshot) => _StatCard(
                label: 'Lamaran saya',
                value: snapshot.hasData ? '${snapshot.data!.docs.length}' : '—',
                icon: Icons.assignment_outlined),
          ),
        if (role == 'perusahaan') ...[
          const SizedBox(height: 10),
          const _StatCard(
              label: 'Kelola rekrutmen',
              value: 'Penyedia',
              icon: Icons.business_outlined),
        ],
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard(
      {required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4D6),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 28, color: const Color(0xFFFFB923)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        color: Color(0xFF85858D),
                        fontSize: 13,
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 4),
                Text(value,
                    style: const TextStyle(
                        color: Color(0xFF172B4D),
                        fontSize: 24,
                        fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ]),
      );
}

class _JobsPage extends StatelessWidget {
  const _JobsPage({
    required this.role,
    required this.uid,
    required this.accountStatus,
    required this.publisherName,
    this.companyProfile = const <String, dynamic>{},
  });
  final String role;
  final String uid;
  final String accountStatus;
  final String publisherName;
  final Map<String, dynamic> companyProfile;

  List<String> _splitLines(String value) => value
      .split(RegExp(r'[\n•;]'))
      .map((item) => item.trim())
      .where((item) => item.isNotEmpty)
      .toList();

  Future<void> _createJob(BuildContext context) async {
    final title = TextEditingController();
    final company = TextEditingController(
        text: (companyProfile['name'] ?? publisherName).toString());
    final location = TextEditingController(
        text: (companyProfile['address'] ?? '').toString());
    final description = TextEditingController();
    final companyDescription = TextEditingController(
        text: (companyProfile['description'] ?? '').toString());
    final period = TextEditingController();
    final allowance = TextEditingController();
    final responsibilities = TextEditingController();
    final requirements = TextEditingController();
    final benefits = TextEditingController();
    final mentorName = TextEditingController();
    final mentorRole = TextEditingController();
    DateTime? deadline;
    var workMode = 'On-site';
    var type = 'Magang';

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Container(
          height: MediaQuery.of(sheetContext).size.height * 0.9,
          decoration: const BoxDecoration(
            color: Color(0xFFFFFBF2),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F1FF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.work_outline_rounded,
                          color: Color(0xFF0B1C30)),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pasang Lowongan',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0B1C30),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Buat lowongan magang atau kerja praktik baru',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(sheetContext, false),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: Theme(
                  data: Theme.of(sheetContext).copyWith(
                    inputDecorationTheme: const InputDecorationTheme(
                      filled: true,
                      fillColor: Color(0xFFE8F1FF),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                        borderSide: BorderSide(color: Color(0xFFC9D8F0)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                        borderSide: BorderSide(color: Color(0xFFFFB923), width: 2),
                      ),
                      hintStyle: TextStyle(color: Colors.grey, fontSize: 14),
                    ),
                  ),
                  child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Informasi Utama',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0B1C30),
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text('Posisi *',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: title,
                              decoration: const InputDecoration(
                                hintText: 'Contoh: Flutter Developer Intern',
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text('Nama Perusahaan *',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: company,
                              decoration: const InputDecoration(
                                hintText: 'Nama perusahaan',
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text('Lokasi Penempatan *',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: location,
                              decoration: const InputDecoration(
                                hintText: 'Kota atau alamat penempatan',
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text('Jenis Program',
                                          style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13)),
                                      const SizedBox(height: 6),
                                      DropdownButtonFormField<String>(
                                        initialValue: type,
                                        items: const [
                                          DropdownMenuItem(
                                              value: 'Magang',
                                              child: Text('Magang')),
                                          DropdownMenuItem(
                                              value: 'Kerja Praktik',
                                              child: Text('Kerja Praktik')),
                                          DropdownMenuItem(
                                              value: 'Internship',
                                              child: Text('Internship')),
                                        ],
                                        onChanged: (value) => setSheetState(
                                            () => type = value ?? 'Magang'),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text('Mode Kerja',
                                          style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              fontSize: 13)),
                                      const SizedBox(height: 6),
                                      DropdownButtonFormField<String>(
                                        initialValue: workMode,
                                        items: const [
                                          DropdownMenuItem(
                                              value: 'On-site',
                                              child: Text('On-site')),
                                          DropdownMenuItem(
                                              value: 'Hybrid',
                                              child: Text('Hybrid')),
                                          DropdownMenuItem(
                                              value: 'Remote',
                                              child: Text('Remote')),
                                        ],
                                        onChanged: (value) => setSheetState(
                                            () => workMode =
                                                value ?? 'On-site'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            const Text('Periode Magang',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: period,
                              decoration: const InputDecoration(
                                hintText: 'Contoh: 3 Bulan / 6 Bulan',
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text('Batas Lamaran',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: sheetContext,
                                  initialDate: deadline ??
                                      DateTime.now()
                                          .add(const Duration(days: 30)),
                                  firstDate: DateTime.now(),
                                  lastDate: DateTime.now()
                                      .add(const Duration(days: 730)),
                                );
                                if (picked != null) {
                                  setSheetState(() => deadline = picked);
                                }
                              },
                              icon: const Icon(Icons.event_outlined),
                              label: Text(deadline == null
                                  ? 'Pilih batas lamaran (opsional)'
                                  : 'Batas: ${deadline!.day.toString().padLeft(2, '0')}/${deadline!.month.toString().padLeft(2, '0')}/${deadline!.year}'),
                            ),
                            const SizedBox(height: 14),
                            const Text('Uang Saku / Kompensasi',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: allowance,
                              decoration: const InputDecoration(
                                hintText: 'Contoh: Rp 1.500.000 / bulan (opsional)',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Detail Pekerjaan & Persyaratan',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0B1C30),
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text('Deskripsi Pekerjaan *',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: description,
                              minLines: 3,
                              maxLines: 5,
                              decoration: const InputDecoration(
                                hintText: 'Jelaskan peran dan tugas magang secara ringkas...',
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text('Tanggung Jawab Utama',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: responsibilities,
                              minLines: 2,
                              maxLines: 4,
                              decoration: const InputDecoration(
                                hintText: 'Satu poin per baris',
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text('Syarat & Kualifikasi',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: requirements,
                              minLines: 2,
                              maxLines: 4,
                              decoration: const InputDecoration(
                                hintText: 'Satu syarat per baris',
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text('Benefit',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: benefits,
                              minLines: 2,
                              maxLines: 4,
                              decoration: const InputDecoration(
                                hintText: 'Satu benefit per baris',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Informasi Perusahaan & Mentor',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0B1C30),
                              ),
                            ),
                            const SizedBox(height: 16),
                            const Text('Tentang Perusahaan',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: companyDescription,
                              minLines: 2,
                              maxLines: 4,
                              decoration: const InputDecoration(
                                hintText: 'Deskripsi singkat perusahaan (opsional)',
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text('Nama Mentor / PIC',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: mentorName,
                              decoration: const InputDecoration(
                                hintText: 'Nama lengkap mentor (opsional)',
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text('Jabatan Mentor / PIC',
                                style: TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 13)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: mentorRole,
                              decoration: const InputDecoration(
                                hintText: 'Contoh: Lead Engineer (opsional)',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('* Wajib diisi',
                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheetContext, false),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(sheetContext, true),
                        child: const Text('Terbitkan'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (ok != true) {
      return;
    }
    if (title.text.trim().isEmpty ||
        company.text.trim().isEmpty ||
        location.text.trim().isEmpty ||
        description.text.trim().isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Posisi, perusahaan, lokasi, dan deskripsi wajib diisi.')),
        );
      }
      return;
    }

    try {
      await BackendService.db.collection('jobs').add({
        'title': title.text.trim(),
        'companyName': company.text.trim(),
        'location': location.text.trim(),
        'description': description.text.trim(),
        'companyDescription': companyDescription.text.trim(),
        'type': type,
        'workMode': workMode,
        'internshipPeriod': period.text.trim(),
        'applicationDeadline':
            deadline == null ? null : Timestamp.fromDate(deadline!),
        'allowance': allowance.text.trim(),
        'responsibilities': _splitLines(responsibilities.text),
        'requirements': _splitLines(requirements.text),
        'benefits': _splitLines(benefits.text),
        'mentorName': mentorName.text.trim(),
        'mentorRole': mentorRole.text.trim(),
        'postedByName': publisherName,
        'postedByRole': {
              'perusahaan': 'Penyedia Magang',
              'admin': 'Administrator',
            }[role] ??
            role,
        'companyVerified': role == 'perusahaan' && accountStatus == 'verified',
        'ownerId': uid,
        'ownerRole': role,
        'status': 'published',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lowongan berhasil diterbitkan.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Lowongan belum dapat diterbitkan. Pastikan akun penyedia sudah diverifikasi.')),
        );
      }
    }
  }

  Future<bool> _apply(
    String jobId,
    String studentId,
    String jobTitle,
    String? cvPath,
    String companyName,
    String ownerId,
  ) async {
    // Query dibatasi ke lamaran milik mahasiswa agar sesuai dengan Firestore Rules.
    // Query berdasarkan jobId saja akan ditolak karena mahasiswa tidak boleh membaca
    // lamaran milik mahasiswa lain.
    final existing = await BackendService.db
        .collection('applications')
        .where('studentId', isEqualTo: studentId)
        .get();
    if (existing.docs.any((doc) => doc.data()['jobId'] == jobId)) {
      return false;
    }
    final studentProfile =
        await BackendService.users.doc(studentId).get();
    final studentData = studentProfile.data() ?? const <String, dynamic>{};
    final studentName = (studentData['name'] ?? 'Mahasiswa').toString();
    await BackendService.db.collection('applications').add({
      'jobId': jobId,
      'studentName': studentName,
      'studentEmail': studentData['email'] ?? '',
      'nim': studentData['nim'] ?? '',
      'programStudi': studentData['programStudi'] ?? '',
      'angkatan': studentData['angkatan'] ?? '',
      'phone': studentData['phone'] ?? '',
      'jobTitle': jobTitle,
      'companyName': companyName,
      'cvUrl': cvPath,
      'ownerId': ownerId,
      'studentId': studentId,
      'uid': studentId,
      'status': 'submitted',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final canPost = role == 'admin' ||
        (role == 'perusahaan' && accountStatus == 'verified');
    final waitingVerification = !canPost && role == 'perusahaan';

    final jobsQuery = role == 'perusahaan'
        ? BackendService.db
            .collection('jobs')
            .where('ownerId', isEqualTo: uid)
        : BackendService.db
            .collection('jobs')
            .where('status', isEqualTo: 'published');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cari Lowongan'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: jobsQuery.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const _FirestoreErrorPanel(
              title: 'Lowongan belum dapat dimuat',
              message:
                  'Data lowongan belum dapat dibaca. Pastikan akun sudah masuk dan Firestore Rules terbaru sudah dipublikasikan.',
              onRetry: null,
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data!.docs;
          if (docs.isEmpty && role == 'mahasiswa') {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.work_outline_rounded,
                        size: 52, color: Color(0xFF8A97AA)),
                    SizedBox(height: 12),
                    Text('Belum ada lowongan tersedia',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    SizedBox(height: 6),
                    Text(
                        'Lowongan yang diterbitkan penyedia akan muncul di halaman ini.',
                        textAlign: TextAlign.center),
                  ],
                ),
              ),
            );
          }

          final extraItem = waitingVerification || (docs.isEmpty && canPost);
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 96),
            itemCount: docs.length + (extraItem ? 1 : 0),
            itemBuilder: (context, index) {
              if (extraItem && index == 0) {
                if (waitingVerification) {
                  return const Card(
                    color: Color(0xFFFFF5D6),
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Row(children: [
                        Icon(Icons.hourglass_top_rounded,
                            color: Color(0xFF805900)),
                        SizedBox(width: 12),
                        Expanded(
                            child: Text(
                                'Akun penyedia sedang menunggu verifikasi admin. Setelah terverifikasi, Anda dapat memasang lowongan.')),
                      ]),
                    ),
                  );
                }
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(18),
                    child: Text(
                        'Belum ada lowongan yang diterbitkan. Gunakan tombol tambah untuk membuat lowongan pertama.'),
                  ),
                );
              }

              final docIndex = index - (extraItem ? 1 : 0);
              if (docIndex < 0 || docIndex >= docs.length) {
                return const SizedBox.shrink();
              }
              final doc = docs[docIndex];
              final data = doc.data();
              final jobTitle = (data['title'] ?? 'Posisi').toString();
              final companyName =
                  (data['companyName'] ?? 'Perusahaan').toString();
              final ownerId = (data['ownerId'] ?? '').toString();
              final location =
                  (data['location'] ?? 'Lokasi tidak dicantumkan').toString();
              final description = (data['description'] ?? '').toString();
              final mode = (data['workMode'] ?? '').toString();
              final period = (data['internshipPeriod'] ?? '').toString();

              return Card(
                clipBehavior: Clip.antiAlias,
                margin: const EdgeInsets.only(bottom: 12),
                child: InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => JobDetailPage(
                        jobId: doc.id,
                        job: data,
                        uid: uid,
                        role: role,
                        onApply: (cvPath) => _apply(
                          doc.id,
                          uid,
                          jobTitle,
                          cvPath,
                          companyName,
                          ownerId,
                        ),
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFFD8E9FF),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.apartment_rounded,
                                  color: Color(0xFF005380), size: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(companyName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall),
                                  const SizedBox(height: 3),
                                  Text(jobTitle,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium),
                                ],
                              ),
                            ),
                            if (role == 'perusahaan' && ownerId == uid)
                              PopupMenuButton<String>(
                                onSelected: (action) async {
                                  try {
                                    if (action == 'toggle') {
                                      await doc.reference.update({
                                        'status': data['status'] == 'archived'
                                            ? 'published'
                                            : 'archived',
                                        'updatedAt': FieldValue.serverTimestamp(),
                                      });
                                    } else if (action == 'delete') {
                                      final confirmed = await showDialog<bool>(
                                        context: context,
                                        builder: (dialogContext) => AlertDialog(
                                          title: const Text('Hapus lowongan?'),
                                          content: Text('Lowongan "$jobTitle" akan dihapus permanen.'),
                                          actions: [
                                            TextButton(
                                              onPressed: () => Navigator.pop(dialogContext, false),
                                              child: const Text('Batal'),
                                            ),
                                            FilledButton(
                                              onPressed: () => Navigator.pop(dialogContext, true),
                                              child: const Text('Hapus'),
                                            ),
                                          ],
                                        ),
                                      );
                                      if (confirmed == true) {
                                        await doc.reference.delete();
                                      }
                                    }
                                  } catch (error) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text('Aksi gagal: $error')),
                                      );
                                    }
                                  }
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'toggle',
                                    child: Text(data['status'] == 'archived'
                                        ? 'Pulihkan lowongan'
                                        : 'Arsipkan lowongan'),
                                  ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Hapus lowongan'),
                                  ),
                                ],
                              )
                            else
                              const Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                        if (data['status'] == 'archived')
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'Diarsipkan',
                              style: TextStyle(
                                  color: Colors.orange,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12),
                            ),
                          ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 7,
                          runSpacing: 7,
                          children: [
                            _JobTag(
                                icon: Icons.location_on_outlined,
                                label: location),
                            if (mode.isNotEmpty)
                              _JobTag(
                                  icon: Icons.laptop_mac_outlined, label: mode),
                            if (period.isNotEmpty)
                              _JobTag(
                                  icon: Icons.schedule_outlined, label: period),
                          ],
                        ),
                        if (description.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                        const SizedBox(height: 12),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            'Lihat detail lowongan  →',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: canPost
          ? FloatingActionButton.extended(
              onPressed: () => _createJob(context),
              icon: const Icon(Icons.add),
              label: const Text('Pasang lowongan'),
            )
          : null,
    );
  }
}

class _JobTag extends StatelessWidget {
  const _JobTag({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFF2F5FB),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: const Color(0xFF545F73)),
            const SizedBox(width: 4),
            Text(label,
                style: const TextStyle(fontSize: 10, color: Color(0xFF545F73))),
          ],
        ),
      );
}

class _ApplicationsPage extends StatefulWidget {
  const _ApplicationsPage({required this.uid});
  final String uid;

  @override
  State<_ApplicationsPage> createState() => _ApplicationsPageState();
}

class _ApplicationsPageState extends State<_ApplicationsPage> {
  bool _cancelling = false;
  bool _submittingCompletion = false;

  String _statusLabel(String status) =>
      {
        'menunggu': 'Menunggu',
        'submitted': 'Terkirim',
        'reviewing': 'Sedang ditinjau',
        'accepted': 'Diterima',
        'diterima': 'Diterima',
        'menunggu_konfirmasi_selesai': 'Menunggu Konfirmasi Selesai',
        'selesai': 'Selesai',
        'rejected': 'Ditolak',
        'ditolak': 'Ditolak',
        'dibatalkan': 'Dibatalkan',
      }[status] ??
      status;

  DateTime? _date(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return value is String ? DateTime.tryParse(value) : null;
  }

  String _dateText(dynamic value) {
    final date = _date(value);
    if (date == null) {
      return 'Belum ditentukan';
    }
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _cancel(QueryDocumentSnapshot<Map<String, dynamic>> doc) async {
    if (_cancelling || doc.data()['status'] != 'menunggu') {
      return;
    }
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
              title: const Text('Batalkan pengajuan?'),
              content: const Text(
                  'Pengajuan hanya dapat dibatalkan selama status masih Menunggu.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Kembali')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Batalkan')),
              ],
            ));
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() => _cancelling = true);
    try {
      await doc.reference.update({
        'status': 'dibatalkan',
        'cancelledAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pengajuan berhasil dibatalkan.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal membatalkan pengajuan: $error')));
      }
    } finally {
      if (mounted) {
        setState(() => _cancelling = false);
      }
    }
  }

  Future<void> _requestCompletion(
      QueryDocumentSnapshot<Map<String, dynamic>> doc) async {
    final status = (doc.data()['status'] ?? '').toString();
    if (_submittingCompletion || (status != 'accepted' && status != 'diterima')) {
      return;
    }
    final noteController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Nyatakan Magang Selesai?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Status pengajuan akan berubah menjadi Menunggu Konfirmasi Selesai hingga perusahaan mengkonfirmasinya.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Catatan penyelesaian (opsional)',
                hintText: 'Contoh: Seluruh tugas dan laporan akhir sudah diserahkan.',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
    final note = noteController.text.trim();
    noteController.dispose();
    if (confirmed != true || !mounted) {
      return;
    }
    setState(() => _submittingCompletion = true);
    try {
      await doc.reference.update({
        'status': 'menunggu_konfirmasi_selesai',
        'completionRequestedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        if (note.isNotEmpty) 'completionNote': note,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pengajuan penyelesaian magang dikirim ke perusahaan.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengirim pengajuan selesai: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _submittingCompletion = false);
      }
    }
  }

  void _showDetail(
    Map<String, dynamic> data, {
    QueryDocumentSnapshot<Map<String, dynamic>>? doc,
  }) {
    final status = (data['status'] ?? '').toString();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
          child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1FF),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        (data['companyName'] ?? data['jobTitle'] ?? 'Detail Lamaran')
                            .toString(),
                        style: const TextStyle(
                            fontSize: 19, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(
                      (data['posisi'] ?? data['position'] ?? data['jobTitle'] ?? '-')
                          .toString(),
                      style: const TextStyle(color: Color(0xFF465A72)),
                    ),
                    const SizedBox(height: 10),
                    _ApplicationStatusPill(
                        status: (data['status'] ?? '').toString()),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text('Data Lamaran',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              _ApplicationDetailLine(
                  label: 'Posisi',
                  value: (data['posisi'] ??
                          data['position'] ??
                          data['jobTitle'] ??
                          '-')
                      .toString()),
              _ApplicationDetailLine(
                  label: 'Status',
                  value: _statusLabel((data['status'] ?? '').toString())),
              _ApplicationDetailLine(
                  label: 'Nama',
                  value: (data['studentName'] ?? '-').toString()),
              _ApplicationDetailLine(
                  label: 'NIM', value: (data['nim'] ?? '-').toString()),
              _ApplicationDetailLine(
                  label: 'Program studi',
                  value: (data['programStudi'] ?? '-').toString()),
              _ApplicationDetailLine(
                  label: 'Angkatan',
                  value: (data['angkatan'] ?? '-').toString()),
              _ApplicationDetailLine(
                  label: 'Telepon', value: (data['phone'] ?? '-').toString()),
              _ApplicationDetailLine(
                  label: 'Tanggal mulai',
                  value: _dateText(data['tanggalMulai'])),
              _ApplicationDetailLine(
                  label: 'Tanggal selesai',
                  value: _dateText(data['tanggalSelesai'])),
              _ApplicationDetailLine(
                  label: 'Motivasi',
                  value: (data['motivasi'] ?? '-').toString()),
              _ApplicationDetailLine(
                  label: 'CV',
                  value: data['cvUrl'] == null
                      ? 'Tidak dilampirkan'
                      : 'CV tersimpan secara privat'),
              if (data['completionRequestedAt'] != null)
                _ApplicationDetailLine(
                  label: 'Diajukan selesai',
                  value: _dateText(data['completionRequestedAt']),
                ),
              if ((data['completionNote'] ?? '').toString().trim().isNotEmpty)
                _ApplicationDetailLine(
                  label: 'Catatan penyelesaian',
                  value: data['completionNote'].toString(),
                ),
              if (data['completedAt'] != null)
                _ApplicationDetailLine(
                  label: 'Dikonfirmasi selesai',
                  value: _dateText(data['completedAt']),
                ),
              if (status == 'menunggu_konfirmasi_selesai') ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3EEFF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.hourglass_top_rounded, color: Color(0xFF5B3CC4)),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Menunggu perusahaan mengkonfirmasi penyelesaian magang Anda.',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (status == 'selesai') ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6F4EA),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.verified_outlined, color: Color(0xFF087A59)),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Magang telah dikonfirmasi selesai oleh perusahaan.',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if ((status == 'accepted' || status == 'diterima') && doc != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _submittingCompletion
                        ? null
                        : () {
                            Navigator.pop(sheetContext);
                            _requestCompletion(doc);
                          },
                    icon: const Icon(Icons.task_alt),
                    label: const Text('Nyatakan Magang Selesai'),
                  ),
                ),
              ],
            ]),
      )),
    );
  }

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: BackendService.db
            .collection('applications')
            .where('studentId', isEqualTo: widget.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(
                child: Text(
                    'Lamaran belum dapat dimuat. Periksa koneksi dan akses Firestore.'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = [...snapshot.data!.docs]..sort((a, b) {
              final ad = a.data()['createdAt'];
              final bd = b.data()['createdAt'];
              final at = ad is Timestamp ? ad.millisecondsSinceEpoch : 0;
              final bt = bd is Timestamp ? bd.millisecondsSinceEpoch : 0;
              return bt.compareTo(at);
            });
          if (docs.isEmpty) {
            final topInset = MediaQuery.of(context).padding.top;
            return SafeArea(
                top: false,
                child: Center(
                    child: Padding(
                        padding: EdgeInsets.only(
                            top: 36 + topInset,
                            left: 28,
                            bottom: 28,
                            right: 28),
                        child: const Column(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.assignment_outlined,
                              size: 52, color: Color(0xFF8A97AA)),
                          SizedBox(height: 12),
                          Text('Belum ada lamaran',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w700)),
                          SizedBox(height: 6),
                          Text(
                              'Pengajuan dari lowongan dan direktori perusahaan akan tampil di sini.',
                              textAlign: TextAlign.center),
                        ]))));
          }
          return ListView(
              padding: EdgeInsets.fromLTRB(16, 24 + MediaQuery.of(context).padding.top, 16, 16),
              children: [
            const Text('Lamaran Saya',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ...docs.map((doc) {
              final d = doc.data();
              final status = (d['status'] ?? 'submitted').toString();
              final title =
                  (d['companyName'] ?? d['jobTitle'] ?? 'Lamaran magang')
                      .toString();
              final subtitle = d['companyId'] != null
                  ? '${d['posisi'] ?? d['position'] ?? '-'} · ${_statusLabel(status)}\n${_dateText(d['tanggalMulai'])} – ${_dateText(d['tanggalSelesai'])}'
                  : 'Status: ${_statusLabel(status)}';
              return Card(
                  child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.work_outline)),
                title: Text(title),
                subtitle: Text(subtitle,
                    maxLines: 2, overflow: TextOverflow.ellipsis),
                isThreeLine: true,
                trailing: status == 'menunggu'
                    ? IconButton(
                        tooltip: 'Batalkan pengajuan',
                        onPressed: _cancelling ? null : () => _cancel(doc),
                        icon: const Icon(Icons.cancel_outlined,
                            color: Colors.redAccent))
                    : const Icon(Icons.chevron_right),
                onTap: () => _showDetail(d, doc: doc),
              ));
            }),
            if (_cancelling || _submittingCompletion) const LinearProgressIndicator(),
          ]);
        },
      );
}

class _ApplicationStatusPill extends StatelessWidget {
  const _ApplicationStatusPill({required this.status});
  final String status;

  String _label(String value) =>
      {
        'menunggu': 'Menunggu',
        'submitted': 'Terkirim',
        'reviewing': 'Sedang ditinjau',
        'accepted': 'Diterima',
        'diterima': 'Diterima',
        'menunggu_konfirmasi_selesai': 'Menunggu Konfirmasi Selesai',
        'selesai': 'Selesai',
        'rejected': 'Ditolak',
        'ditolak': 'Ditolak',
        'dibatalkan': 'Dibatalkan',
      }[value] ??
      (value.isEmpty ? 'Menunggu' : value);

  @override
  Widget build(BuildContext context) {
    final accepted = status == 'accepted' || status == 'diterima';
    final completed = status == 'selesai';
    final pendingCompletion = status == 'menunggu_konfirmasi_selesai';
    final rejected = status == 'rejected' || status == 'ditolak';
    final color = completed
        ? const Color(0xFF0A66C2)
        : accepted
            ? const Color(0xFF087A59)
            : pendingCompletion
                ? const Color(0xFF5B3CC4)
                : rejected
                    ? const Color(0xFFB3261E)
                    : const Color(0xFF805900);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _label(status),
        style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12),
      ),
    );
  }
}

class _ApplicationDetailLine extends StatelessWidget {
  const _ApplicationDetailLine({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: const TextStyle(fontSize: 11, color: Color(0xFF657187))),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ]),
      );
}

class _ChatPage extends StatefulWidget {
  const _ChatPage({required this.uid});
  final String uid;

  @override
  State<_ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<_ChatPage> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<Map<String, String>> _companyNames() async {
    final snapshot = await BackendService.db
        .collection('applications')
        .where('studentId', isEqualTo: widget.uid)
        .get();
    return {
      for (final doc in snapshot.docs)
        if ((doc.data()['ownerId'] ?? '').toString().isNotEmpty)
          doc.data()['ownerId'].toString():
              (doc.data()['companyName'] ?? 'Perusahaan').toString(),
    };
  }

  @override
  Widget build(BuildContext context) =>
      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: BackendService.db
            .collection('chats')
            .where('participantIds', arrayContains: widget.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Chat belum dapat dimuat: ${snapshot.error}'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final allDocs = snapshot.data!.docs;
          return FutureBuilder<Map<String, String>>(
            future: _companyNames(),
            builder: (context, namesSnapshot) {
              final companyNames = namesSnapshot.data ?? const <String, String>{};
              final filteredDocs = allDocs.where((doc) {
                final d = doc.data();
                final participants = (d['participantIds'] as List? ?? const [])
                    .map((item) => item.toString())
                    .toList();
                final otherUid = participants.firstWhere((id) => id != widget.uid, orElse: () => '');
                final titleByUid = d['titleByUid'];
                final storedTitle = titleByUid is Map ? titleByUid[widget.uid]?.toString() : null;
                final chatTitle = storedTitle?.isNotEmpty == true ? storedTitle! : companyNames[otherUid] ?? 'Perusahaan';
                return chatTitle.toLowerCase().contains(_searchQuery.toLowerCase());
              }).toList();

              return Column(
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, 16 + MediaQuery.of(context).padding.top, 16, 8),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) => setState(() => _searchQuery = val),
                      decoration: const InputDecoration(
                        hintText: 'Cari chat...',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(12))),
                        contentPadding: EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                      ),
                    ),
                  ),
                  Expanded(
                    child: filteredDocs.isEmpty
                        ? const Center(child: Text('Tidak ada percakapan ditemukan.'))
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: filteredDocs.length,
                            itemBuilder: (context, index) {
                              final doc = filteredDocs[index];
                              final d = doc.data();
                              final participants = (d['participantIds'] as List? ?? const [])
                                  .map((item) => item.toString())
                                  .toList();
                              final otherUid = participants.firstWhere(
                                (id) => id != widget.uid,
                                orElse: () => '',
                              );
                              final titleByUid = d['titleByUid'];
                              final storedTitle = titleByUid is Map
                                  ? titleByUid[widget.uid]?.toString()
                                  : null;
                              final chatTitle = storedTitle?.isNotEmpty == true
                                  ? storedTitle!
                                  : companyNames[otherUid] ?? 'Perusahaan';
                              return Card(
                                child: ListTile(
                                  leading: _ChatAvatar(uid: otherUid),
                                  title: Text(chatTitle),
                                  subtitle: Text(
                                      (d['lastMessage'] ?? 'Mulai percakapan').toString()),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => _ChatRoomPage(
                                        uid: widget.uid,
                                        chatId: doc.id,
                                        title: chatTitle,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          );
        },
      );
}

class _ChatAvatar extends StatefulWidget {
  final String uid;
  const _ChatAvatar({required this.uid});

  @override
  State<_ChatAvatar> createState() => _ChatAvatarState();
}

class _ChatAvatarState extends State<_ChatAvatar> {
  late Future<DocumentSnapshot<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = BackendService.db.collection('users').doc(widget.uid).get();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const CircleAvatar(child: Icon(Icons.business_outlined));
        }
        final data = snapshot.data!.data();
        final photoUrl = data?['photoUrl'];
        final photoPath = data?['photoPath'];
        if (photoUrl != null && photoUrl.toString().isNotEmpty) {
          return CircleAvatar(backgroundImage: NetworkImage(photoUrl.toString()));
        }
        if (photoPath != null && photoPath.toString().isNotEmpty) {
          final url = BackendService.supabase.storage
              .from('dokumen-magang')
              .getPublicUrl(photoPath.toString());
          return CircleAvatar(backgroundImage: NetworkImage(url));
        }
        return const CircleAvatar(child: Icon(Icons.business_outlined));
      },
    );
  }
}

class _ChatRoomPage extends StatefulWidget {
  const _ChatRoomPage({required this.uid, required this.chatId, required this.title});

  final String uid;
  final String chatId;
  final String title;

  @override
  State<_ChatRoomPage> createState() => _ChatRoomPageState();
}

class _ChatRoomPageState extends State<_ChatRoomPage> {
  final _controller = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final chat = BackendService.db.collection('chats').doc(widget.chatId);
      await chat.collection('messages').add({
        'senderId': widget.uid,
        'text': text,
        'createdAt': FieldValue.serverTimestamp(),
      });
      await chat.update({
        'lastMessage': text,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _controller.clear();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pesan gagal dikirim: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = BackendService.db
        .collection('chats')
        .doc(widget.chatId)
        .collection('messages');
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: messages.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Pesan tidak dapat dimuat: ${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = [...snapshot.data!.docs]..sort((a, b) {
                  final at = a.data()['createdAt'];
                  final bt = b.data()['createdAt'];
                  final am = at is Timestamp ? at.millisecondsSinceEpoch : 0;
                  final bm = bt is Timestamp ? bt.millisecondsSinceEpoch : 0;
                  return am.compareTo(bm);
                });
                if (docs.isEmpty) {
                  return const Center(child: Text('Belum ada pesan.'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data();
                    final mine = data['senderId'] == widget.uid;
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: mine ? const Color(0xFF0B1C30) : const Color(0xFFE8F1FF),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          (data['text'] ?? '').toString(),
                          style: TextStyle(color: mine ? Colors.white : const Color(0xFF0B1C30)),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(hintText: 'Tulis pesan'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfilePage extends StatefulWidget {
  const _ProfilePage(
      {required this.user,
      required this.profile,
      required this.onProfileChanged});
  final User user;
  final Map<String, dynamic> profile;
  final Future<void> Function() onProfileChanged;

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> with WidgetsBindingObserver {
  bool _saving = false;
  late bool _emailVerified;
  bool _checkingVerification = false;

  @override
  void initState() {
    super.initState();
    _emailVerified = widget.user.emailVerified;
    WidgetsBinding.instance.addObserver(this);
    if (!_emailVerified) {
      unawaited(_refreshVerificationStatus(silent: true));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_emailVerified) {
      unawaited(_refreshVerificationStatus(silent: true));
    }
  }

  Future<void> _refreshVerificationStatus({bool silent = false}) async {
    if (_checkingVerification) return;
    if (!silent && mounted) {
      setState(() => _checkingVerification = true);
    }
    try {
      await FirebaseAuth.instance.currentUser?.reload();
      final verified =
          FirebaseAuth.instance.currentUser?.emailVerified ?? false;
      if (verified && !_emailVerified) {
        try {
          await BackendService.users.doc(widget.user.uid).update({
            'emailVerified': true,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } catch (_) {}
      }
      if (mounted) {
        setState(() => _emailVerified = verified);
        if (!silent) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                verified
                    ? 'Email berhasil diverifikasi.'
                    : 'Email masih belum terverifikasi. Pastikan Anda sudah klik link di email.',
              ),
            ),
          );
        }
      }
    } catch (_) {
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Gagal memeriksa status verifikasi email.')),
        );
      }
    } finally {
      if (!silent && mounted) {
        setState(() => _checkingVerification = false);
      }
    }
  }

  Future<void> _editProfile() async {
    final role = (widget.profile['role'] ?? 'mahasiswa').toString();
    final isAdmin = role == 'admin';

    final name =
        TextEditingController(text: (widget.profile['name'] ?? '').toString());
    final nim =
        TextEditingController(text: (widget.profile['nim'] ?? '').toString());
    final program = TextEditingController(
        text: (widget.profile['programStudi'] ?? '').toString());
    final angkatan = TextEditingController(
        text: (widget.profile['angkatan'] ?? '').toString());
    final phone =
        TextEditingController(text: (widget.profile['phone'] ?? '').toString());
    final field = TextEditingController(
        text: (widget.profile['field'] ?? '').toString());
    final address = TextEditingController(
        text: (widget.profile['address'] ?? '').toString());
    final description = TextEditingController(
        text: (widget.profile['description'] ?? '').toString());
    final internships = TextEditingController(
        text: (widget.profile['internships'] is List
                ? (widget.profile['internships'] as List).join(', ')
                : widget.profile['internships'] ?? '')
            .toString());

    String? newPhotoPath = widget.profile['photoUrl'] ?? widget.profile['photoPath'];
    bool uploadingPhoto = false;

    // Warna tema tombol & aksen (Admin = Navy Blue, User lain = Primary Amber)
    final themeColor = isAdmin ? const Color(0xFF0B1C30) : Theme.of(context).colorScheme.primary;
    final btnTextColor = isAdmin ? Colors.white : const Color(0xFF172B4D);

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 8, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  isAdmin ? 'Edit Profil Admin' : 'Edit Profil',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: isAdmin ? const Color(0xFF0B1C30) : null,
                      ),
                ),
                if (!isAdmin) ...[
                  const SizedBox(height: 20),
                  Center(
                    child: Stack(
                      children: [
                        _ProfileImage(
                          path: newPhotoPath,
                          radius: 50,
                          name: name.text,
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: CircleAvatar(
                            backgroundColor: themeColor,
                            radius: 18,
                            child: uploadingPhoto
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: Colors.white))
                                : IconButton(
                                    icon: const Icon(Icons.camera_alt,
                                        size: 18, color: Colors.white),
                                    onPressed: () async {
                                      final picker = ImagePicker();
                                      final image = await picker.pickImage(
                                          source: ImageSource.gallery,
                                          imageQuality: 50);
                                      if (image != null) {
                                        setModalState(() => uploadingPhoto = true);
                                        try {
                                          final bytes = await image.readAsBytes();
                                          final path = await BackendService
                                              .uploadPrivateFile(
                                            path:
                                                '${widget.user.uid}/profile/avatar.jpg',
                                            bytes: bytes,
                                            contentType: 'image/jpeg',
                                          );
                                          setModalState(() {
                                            newPhotoPath = path;
                                          });
                                        } catch (e) {
                                          if (ctx.mounted) {
                                            ScaffoldMessenger.of(ctx).showSnackBar(
                                                SnackBar(content: Text('Gagal upload: $e')));
                                          }
                                        } finally {
                                          setModalState(() => uploadingPhoto = false);
                                        }
                                      }
                                    },
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (!isAdmin) const SizedBox(height: 24),
                if (isAdmin)
                  const Center(
                    child: Icon(Icons.shield_rounded,
                        size: 56, color: Color(0xFF0B1C30)),
                  ),
                if (isAdmin) const SizedBox(height: 18),
                if (isAdmin) const SizedBox(height: 6),
                const SizedBox(height: 24),
                TextField(
                    controller: name,
                    decoration: InputDecoration(
                      labelText: isAdmin ? 'Nama Admin' : 'Nama Lengkap',
                      focusedBorder: isAdmin
                          ? OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                  color: Color(0xFF0B1C30), width: 1.8),
                            )
                          : null,
                    )),
                if (!isAdmin && role == 'mahasiswa') ...[
                  const SizedBox(height: 12),
                  TextField(
                      controller: nim,
                      decoration: const InputDecoration(labelText: 'NIM')),
                  const SizedBox(height: 12),
                  TextField(
                      controller: program,
                      decoration:
                          const InputDecoration(labelText: 'Program Studi')),
                  const SizedBox(height: 12),
                  TextField(
                      controller: angkatan,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Angkatan')),
                ],
                if (!isAdmin && role == 'perusahaan') ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: field,
                    decoration: const InputDecoration(labelText: 'Bidang'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: address,
                    minLines: 2,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Alamat'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: description,
                    minLines: 3,
                    maxLines: 5,
                    decoration: const InputDecoration(labelText: 'Deskripsi'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: internships,
                    minLines: 2,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Potensi Bidang Magang',
                      hintText: 'Contoh: Network Engineer, IT Support',
                    ),
                  ),
                ],
                if (!isAdmin && role != 'perusahaan') ...[
                  const SizedBox(height: 12),
                  TextField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(labelText: 'Nomor Telepon')),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: themeColor,
                    foregroundColor: btnTextColor,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: uploadingPhoto ? null : () => Navigator.pop(ctx, true),
                  child: const Text(
                    'Simpan Perubahan',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (ok != true) return;

    setState(() => _saving = true);
    try {
      final updates = <String, dynamic>{
        'name': name.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (!isAdmin) {
        updates['photoPath'] = newPhotoPath;
      } else {
        updates['photoPath'] = FieldValue.delete();
        updates['photoUrl'] = FieldValue.delete();
      }
      if (!isAdmin && role == 'perusahaan') {
        updates['field'] = field.text.trim();
        updates['address'] = address.text.trim();
        updates['description'] = description.text.trim();
        updates['internships'] = internships.text
            .split(',')
            .map((item) => item.trim())
            .where((item) => item.isNotEmpty)
            .toList();
      } else if (!isAdmin) {
        updates['nim'] = nim.text.trim();
        updates['programStudi'] = program.text.trim();
        updates['angkatan'] = angkatan.text.trim();
        updates['phone'] = phone.text.trim();
      }
      await BackendService.users.doc(widget.user.uid).update(updates);
      await widget.onProfileChanged();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profil berhasil diperbarui.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal memperbarui profil.')));
      }
    } finally {
      name.dispose();
      nim.dispose();
      program.dispose();
      angkatan.dispose();
      phone.dispose();
      field.dispose();
      address.dispose();
      description.dispose();
      internships.dispose();
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name =
        (widget.profile['name'] ?? widget.user.displayName ?? 'Pengguna')
            .toString()
            .trim();
    final role = (widget.profile['role'] ?? 'mahasiswa').toString();
    final isAdmin = role == 'admin';
    final roleLabel = {
          'mahasiswa': 'Mahasiswa',
          'perusahaan': 'Penyedia Lowongan',
          'admin': 'Administrator'
        }[role] ??
        'Pengguna';
    final status = (widget.profile['status'] ?? '').toString();
    final statusLabel = {
          'active': 'Aktif',
          'pending_verification': 'Menunggu verifikasi',
          'verified': 'Terverifikasi',
          'suspended': 'Ditangguhkan'
        }[status] ??
        'Belum ditentukan';

    return ListView(
      padding: EdgeInsets.fromLTRB(18, 16 + MediaQuery.of(context).padding.top, 18, 28),
      children: [
        Text(isAdmin ? 'Profil Administrator' : 'Profil',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: isAdmin ? const Color(0xFF0B1C30) : null,
                )),
        const SizedBox(height: 10),
        Card(
            color: isAdmin ? const Color(0xFFF6F9FF) : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: isAdmin ? const Color(0xFFC7DCFF) : const Color(0xFFEBEEF4),
                width: isAdmin ? 1.4 : 1.0,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                if (isAdmin)
                  const Icon(Icons.shield_rounded,
                      size: 58, color: Color(0xFF0B1C30))
                else
                  _ProfileImage(
                    path: widget.profile['photoPath'] ?? widget.profile['photoUrl'],
                    name: name,
                    radius: 42,
                  ),
                const SizedBox(height: 12),
                Text(name.isEmpty ? (isAdmin ? 'Admin' : 'Pengguna') : name,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: isAdmin ? const Color(0xFF0B1C30) : null,
                        )),
                const SizedBox(height: 4),
                Text(widget.user.email ?? '-', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                if (isAdmin)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0B1C30),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.shield_rounded, size: 15, color: Colors.white),
                        SizedBox(width: 6),
                        Text(
                          'Administrator Sistem',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(
                      child: Chip(
                          avatar: const Icon(Icons.school_outlined, size: 16),
                          label: Text(roleLabel)),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Chip(
                          avatar: const Icon(Icons.verified_user_outlined, size: 16),
                          label: Text(statusLabel)),
                    ),
                  ]),
                if (!isAdmin) ...[
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                      onPressed: _saving ? null : _editProfile,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit profil')),
                ],
              ]),
            )),
        if (role == 'mahasiswa') ...[
          const SizedBox(height: 16),
          Text('Informasi pribadi',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Card(
              child: Column(children: [
            _ProfileInfoTile(
                icon: Icons.badge_outlined,
                title: 'NIM',
                value: (widget.profile['nim'] ?? 'Belum diisi').toString()),
            const Divider(height: 1, indent: 56),
            _ProfileInfoTile(
                icon: Icons.menu_book_outlined,
                title: 'Program studi',
                value:
                    (widget.profile['programStudi'] ?? 'Belum diisi').toString()),
            const Divider(height: 1, indent: 56),
            _ProfileInfoTile(
                icon: Icons.calendar_month_outlined,
                title: 'Angkatan',
                value: (widget.profile['angkatan'] ?? 'Belum diisi').toString()),
            const Divider(height: 1, indent: 56),
            _ProfileInfoTile(
                icon: Icons.phone_outlined,
                title: 'Nomor telepon',
                value: (widget.profile['phone'] ?? 'Belum diisi').toString()),
          ])),
        ],
        if (!_emailVerified && role != 'admin') ...[
          const SizedBox(height: 12),
          Card(
              child: ListTile(
            leading: const Icon(Icons.mark_email_unread_outlined),
            title: const Text('Email belum diverifikasi'),
            subtitle:
                const Text('Verifikasi email untuk menjaga keamanan akun.'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(
                  onPressed: _checkingVerification
                      ? null
                      : () => _refreshVerificationStatus(),
                  child: Text(_checkingVerification ? '...' : 'Cek'),
                ),
                TextButton(
                  onPressed: () async {
                    await FirebaseAuth.instance.currentUser
                        ?.sendEmailVerification();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Email verifikasi telah dikirim.')));
                    }
                  },
                  child: const Text('Kirim'),
                ),
              ],
            ),
          )),
        ],
        const SizedBox(height: 18),
        Card(
            child: Column(children: [
          ListTile(
              leading: const Icon(Icons.help_outline),
              title: const Text('Bantuan & dukungan'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const SupportPage(),
                    ),
                  )),
          const Divider(height: 1),
          ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Tentang MagangTracker'),
              subtitle: const Text('Universitas Maritim Raja Ali Haji'),
              onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AboutPage(),
                    ),
                  )),
        ])),
        const SizedBox(height: 18),
        FilledButton.icon(
            onPressed: () => _confirmSignOut(context),
            style: isAdmin
                ? FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0B1C30),
                    foregroundColor: Colors.white,
                  )
                : null,
            icon: const Icon(Icons.logout),
            label: const Text('Keluar dari akun')),
      ],
    );
  }
}

class _ProfileImage extends StatelessWidget {
  const _ProfileImage({this.path, this.radius = 42, this.name = ''});
  final String? path;
  final double radius;
  final String name;

  @override
  Widget build(BuildContext context) {
    if (path == null || path!.isEmpty) {
      final initial = name.isEmpty ? 'U' : name.substring(0, 1).toUpperCase();
      return CircleAvatar(
        radius: radius,
        backgroundColor: const Color(0xFFFFE5A8),
        child: Text(initial,
            style: TextStyle(
                fontSize: radius * 0.7,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF0B1C30))),
      );
    }
    return FutureBuilder<String>(
        future: BackendService.supabase.storage
            .from('dokumen-magang')
            .createSignedUrl(path!, 3600),
        builder: (context, snap) {
          if (snap.hasData) {
            return CircleAvatar(
              radius: radius,
              backgroundImage: NetworkImage(snap.data!),
            );
          }
          return CircleAvatar(radius: radius, child: const CircularProgressIndicator());
        });
  }
}

class _ProfileInfoTile extends StatelessWidget {
  const _ProfileInfoTile(
      {required this.icon, required this.title, required this.value});
  final IconData icon;
  final String title;
  final String value;
  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon, color: const Color(0xFF005380)),
        title: Text(title, style: Theme.of(context).textTheme.bodySmall),
        subtitle:
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
      );
}

class _CompanyDirectoryPage extends StatefulWidget {
  const _CompanyDirectoryPage(
      {required this.uid,
      required this.profile,
      required this.onOpenApplications});
  final String uid;
  final Map<String, dynamic> profile;
  final VoidCallback onOpenApplications;
  @override
  State<_CompanyDirectoryPage> createState() => _CompanyDirectoryPageState();
}

class _CompanyDirectoryPageState extends State<_CompanyDirectoryPage> {
  final _search = TextEditingController();
  String _query = '';
  String _selectedField = 'Semua bidang';
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _companies =
      BackendService.db
          .collection('users')
          .where('role', isEqualTo: 'perusahaan')
          .where('status', isEqualTo: 'verified')
          .snapshots();
  late Future<QuerySnapshot<Map<String, dynamic>>> _myApplications;

  @override
  void initState() {
    super.initState();
    _reloadApplications();
  }

  void _reloadApplications() {
    _myApplications = BackendService.db
        .collection('applications')
        .where('studentId', isEqualTo: widget.uid)
        .get();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _statusLabel(String status) =>
      {
        'menunggu': 'Menunggu',
        'submitted': 'Terkirim',
        'reviewing': 'Ditinjau',
        'accepted': 'Diterima',
        'diterima': 'Diterima',
        'menunggu_konfirmasi_selesai': 'Menunggu Konfirmasi Selesai',
        'selesai': 'Selesai',
        'rejected': 'Ditolak',
        'ditolak': 'Ditolak',
        'dibatalkan': 'Dibatalkan',
      }[status] ??
      status;

  Future<void> _apply(Map<String, dynamic> company) async {
    final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
            builder: (_) => CompanyApplicationPage(
                  uid: widget.uid,
                  profile: widget.profile,
                  company: company,
                )));
    if (!mounted) {
      return;
    }
    if (result == true) {
      final messenger = ScaffoldMessenger.of(context);
      setState(_reloadApplications);
      Navigator.of(context).pop();
      widget.onOpenApplications();
      messenger.showSnackBar(
          const SnackBar(content: Text('Pengajuan magang berhasil dikirim.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(title: const Text('Direktori Perusahaan')),
        body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: _companies,
          builder: (context, companySnapshot) {
            if (companySnapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: Text(
                    'Data perusahaan gagal dimuat: ${companySnapshot.error}',
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            if (!companySnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final companies = companySnapshot.data!.docs.map((d) => d.data()).toList();
            final internshipFields = <String>{
              'Semua bidang',
              ...companies.expand((c) => (c['internships'] as List? ?? const [])
                  .map((item) => item.toString())),
            }.toList()
              ..sort();
            final filtered = companies.where((c) {
              final internships =
                  (c['internships'] as List? ?? const []).join(' ');
              final textMatch =
                  '${c['name']} ${c['field']} ${c['address']} $internships'
                      .toLowerCase()
                      .contains(_query);
              final companyInternships = (c['internships'] as List? ?? const [])
                  .map((item) => item.toString())
                  .toList();
              final fieldMatch = _selectedField == 'Semua bidang' ||
                  companyInternships.contains(_selectedField);
              return textMatch && fieldMatch;
            }).toList();
            return FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
              future: _myApplications,
              builder: (context, applicationSnapshot) {
                final statusByCompany = <String, String>{};
                for (final doc
                    in applicationSnapshot.data?.docs ?? const []) {
                  final data = doc.data();
                  final companyId = data['companyId']?.toString();
                  final status = data['status']?.toString() ?? '';
                  if (companyId != null && status != 'dibatalkan') {
                    statusByCompany[companyId] = status;
                  }
                }
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    const Text(
                        'Pilih perusahaan untuk melihat potensi bidang magang.'),
                  const SizedBox(height: 14),
                  TextField(
                      controller: _search,
                      onChanged: (v) =>
                          setState(() => _query = v.toLowerCase()),
                      decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Cari nama, bidang, atau lokasi')),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedField,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Filter potensi bidang magang'),
                    items: internshipFields
                        .map((field) => DropdownMenuItem(
                            value: field,
                            child:
                                Text(field, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (value) => setState(
                        () => _selectedField = value ?? 'Semua bidang'),
                  ),
                  const SizedBox(height: 12),
                  Text('${filtered.length} perusahaan ditemukan',
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 8),
                  ...filtered.map((c) {
                    final companyId = c['uid'].toString();
                    final status = statusByCompany[companyId];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 9),
                      child: ExpansionTile(
                        leading: const CircleAvatar(
                            backgroundColor: Color(0xFFEAF1FF),
                            child: Icon(Icons.apartment_rounded,
                                color: Color(0xFF005380))),
                        title: Text(c['name'].toString(),
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(c['field']?.toString() ?? '-',
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        childrenPadding:
                            const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        children: [
                          if (c['description'] != null)
                            Align(
                                alignment: Alignment.centerLeft,
                                child: Text(c['description'].toString())),
                          const SizedBox(height: 8),
                          Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.location_on_outlined,
                                    size: 18),
                                const SizedBox(width: 6),
                                Expanded(child: Text(c['address']?.toString() ?? 'Alamat belum diisi'))
                              ]),
                          const SizedBox(height: 8),
                          if (c['internships'] != null && (c['internships'] as List).isNotEmpty)
                            Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                    'Potensi bidang magang: ${(c['internships'] as List).join(', ')}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600))),
                          if (c['phone'] != null)
                            Align(
                                alignment: Alignment.centerLeft,
                                child: Text('Telepon: ${c['phone']}')),
                          const SizedBox(height: 12),
                          if (applicationSnapshot.hasError)
                            const Text(
                                'Status pengajuan belum dapat diperiksa. Periksa akses Firestore.')
                          else if (status != null)
                            Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                    color: const Color(0xFFFFF3D6),
                                    borderRadius: BorderRadius.circular(12)),
                                child: Text(
                                    'Status pengajuan: ${_statusLabel(status)}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800)))
                          else
                            SizedBox(
                                width: double.infinity,
                                child: FilledButton.icon(
                                  onPressed:
                                      applicationSnapshot.connectionState ==
                                              ConnectionState.waiting
                                          ? null
                                          : () => _apply(c),
                                  icon: const Icon(Icons.send_rounded),
                                  label: const Text('Ajukan magang'),
                                )),
                        ],
                      ),
                    );
                  }),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
