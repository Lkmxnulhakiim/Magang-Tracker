import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/services/backend_service.dart';

class AdminPage extends StatelessWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 72,
          title: const Text('Panel Administrator'),
          bottom: const TabBar(
            isScrollable: false,
            padding: EdgeInsets.symmetric(horizontal: 8),
            labelStyle: TextStyle(fontWeight: FontWeight.w700),
            unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w500),
            tabs: [
              Tab(icon: Icon(Icons.verified_user_outlined, size: 22), text: 'Verifikasi'),
              Tab(icon: Icon(Icons.work_outline, size: 22), text: 'Moderasi'),
              Tab(icon: Icon(Icons.people_outline, size: 22), text: 'Pengguna'),
            ],
          ),
        ),
        body: Container(
          color: const Color(0xFFF8F9FF),
          child: const TabBarView(
            children: [
              _VerificationTab(),
              _ModerationTab(),
              _UserTab(),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminErrorPanel extends StatelessWidget {
  const _AdminErrorPanel({required this.message, this.error});

  final String message;
  final Object? error;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 48, color: Colors.redAccent),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(error.toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ],
        ),
      ),
    );
  }
}

class _VerificationTab extends StatefulWidget {
  const _VerificationTab();
  @override
  State<_VerificationTab> createState() => _VerificationTabState();
}

class _VerificationTabState extends State<_VerificationTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: BackendService.db
          .collection('users')
          .where('status', isEqualTo: 'pending_verification')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _AdminErrorPanel(
            message: 'Error akses Verifikasi',
            error: snapshot.error,
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(child: Text('Tidak ada akun menunggu verifikasi.'));
        }
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final doc = docs[i];
            final data = doc.data();
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: const CircleAvatar(
                  radius: 22,
                  backgroundColor: Color(0xFFEBF3FF),
                  child: Icon(
                    Icons.business_outlined,
                    color: Color(0xFF0B1C30),
                  ),
                ),
                title: Text(data['name'] ?? 'Tanpa Nama',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(data['email'] ?? '-'),
                trailing: IconButton(
                  icon: const Icon(Icons.check_circle_outline, color: Colors.green),
                  onPressed: () =>
                      doc.reference.update({'status': 'verified'}),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ModerationTab extends StatefulWidget {
  const _ModerationTab();
  @override
  State<_ModerationTab> createState() => _ModerationTabState();
}

class _ModerationTabState extends State<_ModerationTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: BackendService.db.collection('jobs').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _AdminErrorPanel(message: 'Error Moderasi', error: snapshot.error);
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snapshot.data!.docs;
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final d = docs[i].data();
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                title: Text(d['title'] ?? '-', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('Status: ${d['status'] ?? 'pending'}'),
                trailing: Switch(
                  activeThumbColor: const Color(0xFFF5A623),
                  value: d['status'] == 'published',
                  onChanged: (v) => docs[i].reference.update({'status': v ? 'published' : 'archived'}),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _UserTab extends StatefulWidget {
  const _UserTab();
  @override
  State<_UserTab> createState() => _UserTabState();
}

class _UserTabState extends State<_UserTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: BackendService.db.collection('users').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _AdminErrorPanel(message: 'Error User', error: snapshot.error);
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snapshot.data!.docs;
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final d = docs[i].data();
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFE8F1FF),
                  child: Text(
                    (d['name'] ?? 'U')[0].toUpperCase(),
                    style: const TextStyle(color: Color(0xFF0B1C30), fontWeight: FontWeight.bold),
                  ),
                ),
                title: Text(d['name'] ?? '-', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(d['role'] ?? '-'),
              ),
            );
          },
        );
      },
    );
  }
}
