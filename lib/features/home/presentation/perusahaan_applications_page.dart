import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../../../core/services/backend_service.dart';

class _ApplicantChatPage extends StatefulWidget {
  const _ApplicantChatPage({required this.uid, required this.chatId, required this.title});
  final String uid;
  final String chatId;
  final String title;

  @override
  State<_ApplicantChatPage> createState() => _ApplicantChatPageState();
}

class _ApplicantChatPageState extends State<_ApplicantChatPage> {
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
            SnackBar(content: Text('Pesan gagal dikirim: $error')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stream = BackendService.db
        .collection('chats')
        .doc(widget.chatId)
        .collection('messages')
        .snapshots();
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: Column(children: [
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: stream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text('Pesan tidak dapat dimuat: ${snapshot.error}'));
              }
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final docs = [...snapshot.data!.docs]..sort((a, b) {
                final at = a.data()['createdAt'];
                final bt = b.data()['createdAt'];
                final am = at is Timestamp ? at.millisecondsSinceEpoch : 0;
                final bm = bt is Timestamp ? bt.millisecondsSinceEpoch : 0;
                return am.compareTo(bm);
              });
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
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: mine ? const Color(0xFF0B1C30) : const Color(0xFFE8F1FF),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text((data['text'] ?? '').toString(),
                          style: TextStyle(color: mine ? Colors.white : const Color(0xFF0B1C30))),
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
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  decoration: const InputDecoration(hintText: 'Tulis pesan'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(onPressed: _sending ? null : _send, icon: const Icon(Icons.send)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class PerusahaanApplicationsPage extends StatelessWidget {
  final String uid;
  const PerusahaanApplicationsPage({super.key, required this.uid});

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

  String _formatDate(dynamic value) {
    DateTime? date;
    if (value is Timestamp) {
      date = value.toDate();
    } else if (value is DateTime) {
      date = value;
    }
    if (date == null) return '-';
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Pelamar')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: BackendService.db
            .collection('applications')
            .where('ownerId', isEqualTo: uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Center(child: Text('Belum ada pelamar.'));

          return ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data();
              final status = (data['status'] ?? '-').toString();
              final waitingCompletion = status == 'menunggu_konfirmasi_selesai';
              return Card(
                margin: const EdgeInsets.only(bottom: 9),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  title: Text(data['studentName'] ?? 'Pelamar', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    '${data['posisi'] ?? data['position'] ?? '-'} · Status: ${_statusLabel(status)}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: waitingCompletion ? const Color(0xFF5B3CC4) : null,
                          fontWeight: waitingCompletion ? FontWeight.w600 : null,
                        ),
                  ),
                  onTap: () => _showApplicant(context, doc),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (waitingCompletion)
                        const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: Icon(
                            Icons.hourglass_top_rounded,
                            color: Color(0xFF5B3CC4),
                            size: 20,
                          ),
                        ),
                      IconButton(
                        tooltip: 'Chat pelamar',
                        icon: const Icon(Icons.chat_outlined),
                        onPressed: () => _openChat(context, doc),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _updateStatus(
      DocumentReference<Map<String, dynamic>> ref,
      String status, {
      required BuildContext context,
    }) async {
    try {
      await ref.update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (context.mounted) {
        final message = status == 'rejected'
            ? 'Lamaran ditolak.'
            : status == 'selesai'
                ? 'Magang dikonfirmasi selesai.'
                : 'Lamaran diterima.';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal mengubah status: $error')));
      }
    }
  }

  Future<void> _confirmCompletion(
    BuildContext context,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final studentName = (doc.data()['studentName'] ?? 'Mahasiswa').toString();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Konfirmasi Magang Selesai?'),
        content: Text(
          'Konfirmasi bahwa $studentName telah menyelesaikan program magang. Status akan berubah menjadi Selesai.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Konfirmasi Selesai'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await doc.reference.update({
        'status': 'selesai',
        'completedAt': FieldValue.serverTimestamp(),
        'completedBy': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Magang berhasil dikonfirmasi selesai.')),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengkonfirmasi selesai: $error')),
        );
      }
    }
  }

  Future<void> _showApplicant(
      BuildContext context, QueryDocumentSnapshot<Map<String, dynamic>> doc) async {
    final data = doc.data();
    final status = (data['status'] ?? 'menunggu').toString();
    final date = data['interviewAt'];
    final isPendingReview =
        status == 'menunggu' || status == 'submitted' || status == 'reviewing';
    final isAccepted = status == 'accepted' || status == 'diterima';
    final isWaitingCompletion = status == 'menunggu_konfirmasi_selesai';
    final isCompleted = status == 'selesai';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text((data['studentName'] ?? 'Pelamar').toString(),
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text('Posisi: ${data['posisi'] ?? data['position'] ?? '-'}'),
              Text('NIM: ${data['nim'] ?? '-'}'),
              Text('Program studi: ${data['programStudi'] ?? '-'}'),
              Text('Angkatan: ${data['angkatan'] ?? '-'}'),
              Text('Telepon: ${data['phone'] ?? '-'}'),
              Text('Status: ${_statusLabel(status)}'),
              if (data['completionRequestedAt'] != null)
                Text('Diajukan selesai: ${_formatDate(data['completionRequestedAt'])}'),
              if ((data['completionNote'] ?? '').toString().trim().isNotEmpty)
                Text('Catatan mahasiswa: ${data['completionNote']}'),
              if (data['completedAt'] != null)
                Text('Dikonfirmasi selesai: ${_formatDate(data['completedAt'])}'),
              if (data['cvUrl'] != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _openCv(
                    context,
                    data['cvUrl'].toString(),
                    data['studentName']?.toString(),
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Buka CV'),
                ),
              ],
              if (date is Timestamp)
                Text('Interview: ${date.toDate()}'),
              if (isAccepted) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _scheduleInterview(context, doc),
                  icon: const Icon(Icons.event_outlined),
                  label: const Text('Tentukan jadwal interview'),
                ),
              ],
              if (isWaitingCompletion) ...[
                const SizedBox(height: 12),
                Container(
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
                          'Mahasiswa menyatakan magang telah selesai. Silakan konfirmasi jika sudah sesuai.',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () async {
                    Navigator.pop(sheetContext);
                    await _confirmCompletion(context, doc);
                  },
                  icon: const Icon(Icons.verified_outlined),
                  label: const Text('Konfirmasi Magang Selesai'),
                ),
              ],
              if (isCompleted) ...[
                const SizedBox(height: 12),
                Container(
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
                          'Magang telah dikonfirmasi selesai.',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (isPendingReview) ...[
                const SizedBox(height: 16),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await _updateStatus(doc.reference, 'rejected', context: context);
                        if (sheetContext.mounted) Navigator.pop(sheetContext);
                      },
                      icon: const Icon(Icons.close),
                      label: const Text('Tolak'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        await _updateStatus(doc.reference, 'accepted', context: context);
                        if (sheetContext.mounted) Navigator.pop(sheetContext);
                        if (context.mounted) await _scheduleInterview(context, doc);
                      },
                      icon: const Icon(Icons.check),
                      label: const Text('Terima'),
                    ),
                  ),
                ]),
              ],
              const SizedBox(height: 8),
              if (isAccepted || isWaitingCompletion || isCompleted)
                OutlinedButton.icon(
                  onPressed: () => _openChat(context, doc),
                  icon: const Icon(Icons.chat_outlined),
                  label: const Text('Chat pelamar'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _openCv(BuildContext context, String path, [String? applicantName]) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _CvViewerPage(
          title: applicantName != null && applicantName.isNotEmpty
              ? 'CV - $applicantName'
              : 'CV Pelamar',
          path: path,
        ),
      ),
    );
  }

  Future<void> _scheduleInterview(
      BuildContext context, QueryDocumentSnapshot<Map<String, dynamic>> doc) async {
    final existing = doc.data()['interviewAt'];
    final existingDate = existing is Timestamp ? existing.toDate() : null;
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: existingDate ?? DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (pickedDate == null || !context.mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: existingDate == null
          ? const TimeOfDay(hour: 9, minute: 0)
          : TimeOfDay.fromDateTime(existingDate),
    );
    if (pickedTime == null) return;

    final interviewAt = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    await doc.reference.update({
      'interviewAt': Timestamp.fromDate(interviewAt),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Interview dijadwalkan: ${interviewAt.day}/${interviewAt.month}/${interviewAt.year} ${pickedTime.format(context)}')),
      );
    }
  }

  Future<void> _openChat(
      BuildContext context, QueryDocumentSnapshot<Map<String, dynamic>> doc) async {
    final data = doc.data();
    final studentId = (data['studentId'] ?? data['uid'] ?? '').toString();
    if (studentId.isEmpty) return;
    final chatId = '${uid}_$studentId';
    final ref = BackendService.db.collection('chats').doc(chatId);
    var studentName = (data['studentName'] ??
            data['name'] ??
            data['studentEmail'] ??
            'Mahasiswa')
        .toString();
    final companyName = (data['companyName'] ?? data['company'] ?? 'Perusahaan')
        .toString();
    await ref.set({
      'participantIds': [uid, studentId],
      'titleByUid': {uid: studentName, studentId: companyName},
      'lastMessage': 'Percakapan dimulai',
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if (context.mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _ApplicantChatPage(
            uid: uid,
            chatId: chatId,
            title: studentName,
          ),
        ),
      );
    }
  }
}

class _CvViewerPage extends StatelessWidget {
  const _CvViewerPage({required this.title, required this.path});

  final String title;
  final String path;

  Future<Uint8List> _loadPdf() async {
    if (path.startsWith('http')) {
      final client = HttpClient();
      final request = await client.getUrl(Uri.parse(path));
      final response = await request.close();
      if (response.statusCode != 200) {
        throw Exception('Gagal mengunduh PDF (HTTP ${response.statusCode})');
      }
      return await consolidateHttpClientResponseBytes(response);
    }

    try {
      return await BackendService.supabase.storage
          .from('dokumen-magang')
          .download(path);
    } catch (_) {
      final url = BackendService.supabase.storage
          .from('dokumen-magang')
          .getPublicUrl(path);
      final client = HttpClient();
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close();
      if (response.statusCode != 200) {
        throw Exception('Gagal mengunduh PDF (HTTP ${response.statusCode})');
      }
      return await consolidateHttpClientResponseBytes(response);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: PdfPreview(
        build: (format) => _loadPdf(),
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
        pdfFileName: 'cv.pdf',
      ),
    );
  }
}
