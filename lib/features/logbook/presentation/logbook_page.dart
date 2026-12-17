import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/services/backend_service.dart';

const Color _navy = Color(0xFF0B1C30);
const Color _blue = Color(0xFF005380);
const Color _canvas = Color(0xFFF8F9FF);
const Color _paleBlue = Color(0xFFEAF0FF);

/// Mengambil data kamera yang dikembalikan Android setelah Activity dipulihkan.
/// Future dibagi agar pemanggilan dari HomePage dan form tidak saling berlomba.
class LogbookPhotoRecovery {
  static final ImagePicker _picker = ImagePicker();
  static Future<void>? _recoveryFuture;
  static final List<XFile> pendingPhotos = [];
  static String? errorMessage;

  static Future<void> ensureRetrieved() {
    return _recoveryFuture ??= _retrieve();
  }

  static Future<void> _retrieve() async {
    try {
      final response = await _picker.retrieveLostData();
      if (response.isEmpty) {
        return;
      }
      if (response.exception != null) {
        errorMessage = response.exception.toString();
        return;
      }
      pendingPhotos.addAll(response.files ?? const <XFile>[]);
    } catch (error) {
      errorMessage = error.toString();
    }
  }

  static List<XFile> takePhotos() {
    final photos = List<XFile>.from(pendingPhotos);
    pendingPhotos.clear();
    return photos;
  }
}

class LogbookPage extends StatefulWidget {
  const LogbookPage({
    super.key,
    required this.role,
    required this.uid,
    required this.profile,
    required this.onOpenProfile,
  });

  final String role;
  final String uid;
  final Map<String, dynamic> profile;
  final VoidCallback onOpenProfile;

  @override
  State<LogbookPage> createState() => _LogbookPageState();
}

class _LogbookPageState extends State<LogbookPage> {
  bool _busy = false;
  bool _showHistory = false;
  DateTime? _filterDate;

  CollectionReference<Map<String, dynamic>> get _collection =>
      BackendService.db.collection('logbooks');

  @override
  Widget build(BuildContext context) {
    if (widget.role != 'mahasiswa') {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book_outlined, size: 48, color: _blue),
              SizedBox(height: 12),
              Text(
                'Logbook tersedia untuk akun mahasiswa.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return SafeArea(
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream:
            _collection.where('studentId', isEqualTo: widget.uid).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _LogbookError(
              message: _friendlyError(snapshot.error),
              onRetry: () => setState(() {}),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = [...snapshot.data!.docs]..sort(_compareNewestFirst);
          final todayDoc = _findTodayDocument(docs);
          final visibleDocs = _filteredDocuments(docs);
          final attendanceByDate = _attendanceByDate(docs);

          return _showHistory
              ? _buildHistory(visibleDocs, attendanceByDate)
              : _buildHome(docs, todayDoc, attendanceByDate);
        },
      ),
    );
  }

  Widget _buildHome(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    QueryDocumentSnapshot<Map<String, dynamic>>? todayDoc,
    Map<String, Map<String, dynamic>> attendanceByDate,
  ) {
    final todayData = todayDoc?.data();
    final isCheckedIn = todayData?['checkInAt'] != null;
    final isCheckedOut = todayData?['checkOutAt'] != null;
    final locationText = _locationText(todayData);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        _buildHeader(),
        const SizedBox(height: 16),
        _buildAttendanceCard(
          isCheckedIn: isCheckedIn,
          isCheckedOut: isCheckedOut,
          locationText: locationText,
          todayData: todayData,
        ),
        const SizedBox(height: 24),
        _buildRecentActivityHeader(),
        if (docs.isEmpty)
          const _EmptyLogbookCard()
        else
          ...docs.take(5).map((doc) {
            final synced = _withSyncedAttendance(doc.data(), attendanceByDate);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _LogbookEntryCard(
                data: synced,
                onTap: () => _showEntryDetail(doc, synced),
              ),
            );
          }),
        const SizedBox(height: 12),
        _buildGuideCard(),
      ],
    );
  }

  Widget _buildHeader() {
    final name = (widget.profile['name'] ?? 'Mahasiswa').toString().trim();
    final firstName = name.isEmpty ? 'Mahasiswa' : name.split(' ').first;
    final today = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'MAHASISWA MAGANG',
                    style: TextStyle(
                      color: _blue.withValues(alpha: .85),
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Hai, $firstName! ',
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: widget.onOpenProfile,
              icon: const CircleAvatar(
                radius: 20,
                backgroundColor: Color(0xFFFFE9BD),
                child: Icon(Icons.person_outline, color: _navy, size: 22),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _Pill(
          icon: Icons.calendar_today_outlined,
          text: '${today.day} ${_monthName(today.month)} ${today.year}',
          background: _paleBlue,
          foreground: _navy,
        ),
      ],
    );
  }

  Widget _buildRecentActivityHeader() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Aktivitas Terakhir',
              style: TextStyle(
                color: _navy,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: () => setState(() => _showHistory = true),
            icon: const Icon(Icons.history_rounded, size: 18),
            label: const Text('Semua Riwayat'),
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
          ),
        ],
      ),
    );
  }

  Widget _buildGuideCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _paleBlue.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _paleBlue),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: _blue),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Alur Presensi & Logbook',
                  style: TextStyle(
                    color: _navy,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  '1. Aktifkan GPS lalu tekan Presensi Masuk.\n'
                  '2. Jangan lupa tekan Presensi Pulang saat jam magang selesai.\n'
                  '3. Presensi tetap bisa dilakukan tanpa mengisi logbook.\n'
                  '4. Kamu dapat membuat beberapa logbook dalam satu hari.',
                  style: TextStyle(
                      color: Color(0xFF58657A), fontSize: 11, height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceCard({
    required bool isCheckedIn,
    required bool isCheckedOut,
    required String locationText,
    required Map<String, dynamic>? todayData,
  }) {
    final statusText = !isCheckedIn
        ? 'Belum presensi'
        : isCheckedOut
            ? 'Presensi lengkap'
            : 'Belum pulang';
    final statusBackground = !isCheckedIn
        ? const Color(0xFFF1F4F9)
        : isCheckedOut
            ? const Color(0xFFE1F7EE)
            : const Color(0xFFFFE9BD);
    final statusColor = !isCheckedIn
        ? const Color(0xFF58657A)
        : isCheckedOut
            ? const Color(0xFF087A59)
            : const Color(0xFF8B5A00);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isCheckedIn && !isCheckedOut
              ? const Color(0xFFF2C97D)
              : const Color(0xFFEBEEF4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE9BD),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.my_location_rounded,
                    color: _navy, size: 19),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Presensi Harian & Lokasi',
                  style: TextStyle(
                    color: _navy,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _Pill(
                icon: isCheckedOut ? Icons.check_circle : Icons.circle,
                text: statusText,
                background: statusBackground,
                foreground: statusColor,
              ),
            ],
          ),
          if (isCheckedIn && !isCheckedOut) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4DC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF2C97D)),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.notifications_active_outlined,
                      color: Color(0xFF8B5A00), size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Jangan lupa tekan Presensi Pulang saat jam magang sudah selesai.',
                      style: TextStyle(
                        color: Color(0xFF6B4500),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F4FF),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Row(
              children: [
                const Icon(Icons.location_on_outlined, color: _blue, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Lokasi perangkat',
                        style: TextStyle(
                          color: _navy,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        locationText,
                        style: const TextStyle(
                            color: Color(0xFF58657A), fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (isCheckedIn && todayData != null) ...[
            Row(
              children: [
                Expanded(
                    child: _TimeTile(
                        label: 'Masuk',
                        value: _timeText(todayData['checkInAt']))),
                const SizedBox(width: 10),
                Expanded(
                    child: _TimeTile(
                        label: 'Pulang',
                        value: _timeText(todayData['checkOutAt']))),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (_busy) ...[
            const LinearProgressIndicator(minHeight: 3),
            const SizedBox(height: 8),
          ],
          SizedBox(
            width: double.infinity,
            child: !isCheckedIn
                ? FilledButton.icon(
                    onPressed: _busy ? null : _checkIn,
                    icon: const Icon(Icons.fingerprint),
                    label: const Text('Presensi Masuk Sekarang'),
                  )
                : !isCheckedOut
                    ? FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF8B5A00),
                        ),
                        onPressed: _busy ? null : _checkOut,
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Presensi Pulang Sekarang'),
                      )
                    : FilledButton.icon(
                        onPressed: null,
                        icon: const Icon(Icons.check_circle_outline),
                        label: const Text('Presensi Hari Ini Selesai'),
                      ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _openLogbookForm,
              icon: const Icon(Icons.edit_note_rounded, size: 18),
              label: const Text('Tambah Logbook Hari Ini (Opsional)'),
            ),
          ),
          const SizedBox(height: 8),
          const Center(
            child: Text(
              'Presensi tetap tercatat meski belum mengisi logbook.',
              style: TextStyle(fontSize: 11, color: Color(0xFF657187)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistory(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    Map<String, Map<String, dynamic>> attendanceByDate,
  ) {
    final title = _filterDate == null
        ? 'Riwayat Logbook'
        : 'Riwayat ${_formatDate(_filterDate!)}';
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(
            children: [
              IconButton(
                onPressed: () => setState(() {
                  _showHistory = false;
                  _filterDate = null;
                }),
                icon: const Icon(Icons.arrow_back_rounded, color: _navy),
              ),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: _navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Filter tanggal',
                onPressed: _pickHistoryDate,
                icon: const Icon(Icons.calendar_month_outlined),
              ),
              IconButton(
                tooltip: 'Ekspor PDF',
                onPressed: _busy ? null : _choosePdfPeriod,
                icon: const Icon(Icons.picture_as_pdf_outlined),
              ),
            ],
          ),
        ),
        if (_filterDate != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                avatar: const Icon(Icons.close, size: 16),
                label: const Text('Hapus filter tanggal'),
                onPressed: () => setState(() => _filterDate = null),
              ),
            ),
          ),
        Expanded(
          child: docs.isEmpty
              ? const _EmptyLogbookCard(
                  title: 'Belum ada catatan pada periode ini',
                  message:
                      'Catatan logbook yang kamu simpan akan muncul di sini.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final synced =
                        _withSyncedAttendance(doc.data(), attendanceByDate);
                    return _LogbookEntryCard(
                      data: synced,
                      onTap: () => _showEntryDetail(doc, synced),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _busy ? null : _choosePdfPeriod,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Ekspor Laporan PDF'),
            ),
          ),
        ),
      ],
    );
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _filteredDocuments(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    if (_filterDate == null) {
      return docs;
    }
    return docs.where((doc) {
      final date = _documentDate(doc.data());
      return date != null && _sameDay(date, _filterDate!);
    }).toList();
  }

  QueryDocumentSnapshot<Map<String, dynamic>>? _findTodayDocument(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final today = DateTime.now();
    final todayKey = _dateKey(today);
    for (final doc in docs) {
      final data = doc.data();
      if (doc.id == '${widget.uid}_$todayKey' && data['checkInAt'] != null) {
        return doc;
      }
    }
    for (final doc in docs) {
      final data = doc.data();
      if (data['logDate'] == todayKey && data['checkInAt'] != null) {
        return doc;
      }
      final checkIn = _timestampDate(data['checkInAt']);
      if (checkIn != null && _sameDay(checkIn, today)) {
        return doc;
      }
    }
    return null;
  }

  Future<Position> _currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw Exception('Aktifkan layanan lokasi/GPS terlebih dahulu.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      throw Exception(
          'Izin lokasi ditolak permanen. Aktifkan melalui Pengaturan aplikasi.');
    }
    if (permission == LocationPermission.denied) {
      throw Exception('Izin lokasi belum diberikan.');
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    );
  }

  Future<void> _checkIn() async {
    setState(() => _busy = true);
    try {
      final position = await _currentPosition();
      final today = DateTime.now();
      final dateKey = _dateKey(today);
      final query =
          await _collection.where('studentId', isEqualTo: widget.uid).get();
      final todayDocs = query.docs.where((doc) {
        final data = doc.data();
        if (data['logDate'] == dateKey) {
          return true;
        }
        final checkIn = _timestampDate(data['checkInAt']);
        return checkIn != null && _sameDay(checkIn, today);
      }).toList();

      final alreadyCheckedIn = todayDocs.any((doc) {
        final data = doc.data();
        return data['checkInAt'] != null;
      });
      if (alreadyCheckedIn) {
        throw Exception('Presensi masuk hari ini sudah tercatat.');
      }

      final nowTimestamp = FieldValue.serverTimestamp();
      if (todayDocs.isEmpty) {
        final ref = _collection.doc(
            '${widget.uid}_${dateKey}_${DateTime.now().millisecondsSinceEpoch}');
        await ref.set({
          'studentId': widget.uid,
          'logDate': dateKey,
          'title': 'Logbook Harian',
          'status': 'open',
          'checkInAt': nowTimestamp,
          'checkInLatitude': position.latitude,
          'checkInLongitude': position.longitude,
          'createdAt': nowTimestamp,
          'updatedAt': nowTimestamp,
        });
      } else {
        final batch = BackendService.db.batch();
        for (final doc in todayDocs) {
          batch.set(
            doc.reference,
            {
              'status': doc.data()['checkOutAt'] != null ? 'completed' : 'open',
              'checkInAt': nowTimestamp,
              'checkInLatitude': position.latitude,
              'checkInLongitude': position.longitude,
              'updatedAt': nowTimestamp,
            },
            SetOptions(merge: true),
          );
        }
        await batch.commit();
      }
      _showMessage(
        'Presensi masuk berhasil dicatat. Jangan lupa presensi pulang saat selesai.',
      );
    } catch (error) {
      _showMessage(_cleanError(error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _checkOut() async {
    setState(() => _busy = true);
    try {
      final position = await _currentPosition();
      final today = DateTime.now();
      final dateKey = _dateKey(today);
      final query =
          await _collection.where('studentId', isEqualTo: widget.uid).get();
      final todayDocs = query.docs.where((doc) {
        final data = doc.data();
        if (data['logDate'] == dateKey) {
          return true;
        }
        final checkIn = _timestampDate(data['checkInAt']);
        return checkIn != null && _sameDay(checkIn, today);
      }).toList();

      Map<String, dynamic>? checkInSource;
      for (final doc in todayDocs) {
        if (doc.data()['checkInAt'] != null) {
          checkInSource = doc.data();
          break;
        }
      }
      if (checkInSource == null) {
        throw Exception('Belum ada presensi masuk aktif hari ini.');
      }

      final pendingDocs = todayDocs
          .where((doc) => doc.data()['checkOutAt'] == null)
          .toList();
      if (pendingDocs.isEmpty) {
        throw Exception('Presensi pulang hari ini sudah tercatat.');
      }

      final nowTimestamp = FieldValue.serverTimestamp();
      final batch = BackendService.db.batch();
      for (final doc in pendingDocs) {
        final data = doc.data();
        final update = <String, dynamic>{
          'checkOutAt': nowTimestamp,
          'checkOutLatitude': position.latitude,
          'checkOutLongitude': position.longitude,
          'status': 'completed',
          'updatedAt': nowTimestamp,
        };
        if (data['checkInAt'] == null) {
          update['checkInAt'] = checkInSource['checkInAt'];
          if (checkInSource['checkInLatitude'] != null) {
            update['checkInLatitude'] = checkInSource['checkInLatitude'];
          }
          if (checkInSource['checkInLongitude'] != null) {
            update['checkInLongitude'] = checkInSource['checkInLongitude'];
          }
        }
        batch.set(doc.reference, update, SetOptions(merge: true));
      }
      await batch.commit();
      _showMessage('Presensi pulang berhasil dicatat.');
    } catch (error) {
      _showMessage(_cleanError(error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _openLogbookForm() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => LogbookFormPage(
          uid: widget.uid,
          profile: widget.profile,
        ),
      ),
    );
    if (saved == true && mounted) {
      _showMessage('Catatan logbook berhasil disimpan.');
    }
  }

  Future<void> _pickHistoryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _filterDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: 'Pilih tanggal logbook',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null && mounted) {
      setState(() {
        _filterDate = picked;
        _showHistory = true;
      });
    }
  }

  Future<void> _choosePdfPeriod() async {
    final period = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Ekspor laporan logbook',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w800, color: _navy),
              ),
              const SizedBox(height: 8),
              const Text(
                  'Pilih periode laporan yang ingin disimpan sebagai PDF.'),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(context, 'week'),
                icon: const Icon(Icons.date_range_outlined),
                label: const Text('Laporan Mingguan'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => Navigator.pop(context, 'month'),
                icon: const Icon(Icons.calendar_month_outlined),
                label: const Text('Laporan Bulanan'),
              ),
            ],
          ),
        ),
      ),
    );
    if (period != null) {
      await _exportPdf(period);
    }
  }

  Future<void> _exportPdf(String period) async {
    setState(() => _busy = true);
    try {
      final snapshot =
          await _collection.where('studentId', isEqualTo: widget.uid).get();
      final now = DateTime.now();
      final start = period == 'week'
          ? DateTime(now.year, now.month, now.day)
              .subtract(Duration(days: now.weekday - 1))
          : DateTime(now.year, now.month);
      final end = period == 'week'
          ? start.add(const Duration(days: 7))
          : DateTime(now.year, now.month + 1);
      final allDocs = snapshot.docs.toList()..sort(_compareNewestFirst);
      final attendanceByDate = _attendanceByDate(allDocs);
      final entries = allDocs.where((doc) {
        final date = _documentDate(doc.data());
        return date != null && !date.isBefore(start) && date.isBefore(end);
      }).toList();

      if (entries.isEmpty) {
        throw Exception('Tidak ada catatan logbook pada periode yang dipilih.');
      }

      final name = (widget.profile['name'] ?? 'Mahasiswa').toString();
      final profileCompany = (widget.profile['internshipCompany'] ??
              widget.profile['companyName'] ??
              '')
          .toString()
          .trim();
      final profilePosition =
          (widget.profile['internshipPosition'] ?? '').toString().trim();
      final pdf = pw.Document();

      // Prepare table data
      final tableData = entries.map((doc) {
        final data = _withSyncedAttendance(doc.data(), attendanceByDate);
        final date = _documentDate(data) ?? start;
        final checkIn = _timeText(data['checkInAt']);
        final checkOut = _timeText(data['checkOutAt']);
        final activity = (data['activity'] ?? data['description'] ?? '')
            .toString()
            .trim();
        final challenges = (data['challenges'] ?? '').toString().trim();
        final reflection = (data['reflection'] ?? '').toString().trim();
        final photos = data['photoPaths'] is List
            ? (data['photoPaths'] as List).length
            : (data['photoPath'] == null ? 0 : 1);

        return [
          _formatDate(date),
          '$checkIn - $checkOut',
          activity.isEmpty ? 'Presensi saja' : activity,
          challenges.isEmpty ? '-' : challenges,
          reflection.isEmpty ? '-' : reflection,
          '$photos foto',
        ];
      }).toList();

      pdf.addPage(
        pw.MultiPage(
          build: (context) => [
            // Header section with blue background
            pw.Container(
              padding: const pw.EdgeInsets.all(16),
              decoration: const pw.BoxDecoration(
                color: PdfColors.blue50,
                borderRadius: pw.BorderRadius.all(pw.Radius.circular(8)),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Laporan Logbook MagangTracker',
                    style: const pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.blue900,
                    ),
                  ),
                  pw.SizedBox(height: 8),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('Mahasiswa: $name',
                              style: const pw.TextStyle(fontSize: 10)),
                          pw.Text('UID: ${widget.uid}',
                              style: const pw.TextStyle(fontSize: 10)),
                          if (profileCompany.isNotEmpty)
                            pw.Text('Tempat Magang: $profileCompany',
                                style: const pw.TextStyle(fontSize: 10)),
                          if (profilePosition.isNotEmpty)
                            pw.Text('Posisi: $profilePosition',
                                style: const pw.TextStyle(fontSize: 10)),
                        ],
                      ),
                      pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text('Periode Laporan:',
                              style: const pw.TextStyle(
                                  fontSize: 9, fontWeight: pw.FontWeight.bold)),
                          pw.Text(
                            '${_formatDate(start)} s/d',
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                          pw.Text(
                            _formatDate(end.subtract(const Duration(days: 1))),
                            style: const pw.TextStyle(fontSize: 9),
                          ),
                          pw.SizedBox(height: 4),
                          pw.Text('Total: ${entries.length} hari',
                              style: const pw.TextStyle(
                                  fontSize: 9, fontWeight: pw.FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 16),

            // Table
            pw.Table(
              border: pw.TableBorder.all(
                color: PdfColors.grey400,
                width: 0.5,
              ),
              columnWidths: {
                0: const pw.FixedColumnWidth(60),  // Tanggal
                1: const pw.FixedColumnWidth(70),  // Presensi
                2: const pw.FlexColumnWidth(2),    // Kegiatan
                3: const pw.FlexColumnWidth(1.5),  // Kendala
                4: const pw.FlexColumnWidth(1.5),  // Hasil Belajar
                5: const pw.FixedColumnWidth(45),  // Dokumentasi
              },
              children: [
                // Header row
                pw.TableRow(
                  decoration: const pw.BoxDecoration(
                    color: PdfColors.blue900,
                  ),
                  children: [
                    _buildTableHeader('Tanggal'),
                    _buildTableHeader('Presensi'),
                    _buildTableHeader('Kegiatan'),
                    _buildTableHeader('Kendala'),
                    _buildTableHeader('Hasil Belajar'),
                    _buildTableHeader('Dok'),
                  ],
                ),
                // Data rows
                ...tableData.map((row) {
                  return pw.TableRow(
                    children: row.map((cell) => _buildTableCell(cell)).toList(),
                  );
                }),
              ],
            ),

            // Footer
            pw.SizedBox(height: 16),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: const pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
              ),
              child: pw.Text(
                'Dokumen ini dibuat otomatis oleh MagangTracker pada ${_formatDate(now)}',
                style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                textAlign: pw.TextAlign.center,
              ),
            ),
          ],
        ),
      );
      final fileName = period == 'week'
          ? 'logbook-mingguan-${_dateKey(now)}.pdf'
          : 'logbook-bulanan-${now.year}-${now.month.toString().padLeft(2, '0')}.pdf';
      await Printing.sharePdf(bytes: await pdf.save(), filename: fileName);
    } catch (error) {
      _showMessage(_cleanError(error));
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  void _showEntryDetail(
    QueryDocumentSnapshot<Map<String, dynamic>> doc, [
    Map<String, dynamic>? syncedData,
  ]) {
    final data = syncedData ?? doc.data();
    final date = _documentDate(data) ?? DateTime.now();
    final company = (data['companyName'] ?? '').toString().trim();
    final activity =
        (data['activity'] ?? data['description'] ?? '').toString().trim();
    final challenges = (data['challenges'] ?? '').toString().trim();
    final reflection = (data['reflection'] ?? '').toString().trim();
    final photoPaths = _photoPaths(data);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .72,
        maxChildSize: .94,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            Row(children: [
              Expanded(
                child: Text(
                  _formatDate(date),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800, color: _navy),
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (action) async {
                  if (action == 'edit') {
                    Navigator.pop(context);
                    final saved = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => LogbookFormPage(
                          uid: widget.uid,
                          profile: widget.profile,
                          existingDoc: doc,
                        ),
                      ),
                    );
                    if (saved == true) {
                      _showMessage('Logbook berhasil diperbarui.');
                    }
                  } else if (action == 'delete') {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Hapus logbook?'),
                        content: const Text(
                            'Catatan ini akan dihapus secara permanen.'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('Batal')),
                          FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Hapus')),
                        ],
                      ),
                    );
                    if (ok == true && context.mounted) {
                      Navigator.pop(context);
                      await doc.reference.delete();
                      _showMessage('Catatan logbook telah dihapus.');
                    }
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: ListTile(
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Edit'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      leading: Icon(Icons.delete_outline, color: Colors.red),
                      title: Text('Hapus', style: TextStyle(color: Colors.red)),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ]),
            const SizedBox(height: 14),
            if (company.isNotEmpty)
              _DetailSection(title: 'Tempat Magang', value: company),
            _DetailSection(
              title: 'Kegiatan',
              value: activity.isEmpty
                  ? 'Tidak diisi (presensi saja)'
                  : activity,
            ),
            if (challenges.isNotEmpty)
              _DetailSection(title: 'Kendala / Hambatan', value: challenges),
            if (reflection.isNotEmpty)
              _DetailSection(
                  title: 'Hasil Belajar & Refleksi', value: reflection),
            const SizedBox(height: 8),
            Text('Presensi masuk: ${_timeText(data['checkInAt'])}'),
            Text('Presensi pulang: ${_timeText(data['checkOutAt'])}'),
            const SizedBox(height: 14),
            if (photoPaths.isNotEmpty) ...[
              const Text('Dokumentasi',
                  style: TextStyle(fontWeight: FontWeight.w800, color: _navy)),
              const SizedBox(height: 8),
              SizedBox(
                height: 110,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: photoPaths.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) => GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => _FullPhotoPage(path: photoPaths[index]),
                      ),
                    ),
                    child: _PrivatePhotoThumb(path: photoPaths[index]),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Map<String, Map<String, dynamic>> _attendanceByDate(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final byDate = <String, Map<String, dynamic>>{};
    for (final doc in docs) {
      final data = doc.data();
      final date = _documentDate(data);
      if (date == null) {
        continue;
      }
      final key = _dateKey(date);
      final current = byDate.putIfAbsent(key, () => <String, dynamic>{});
      if (current['checkInAt'] == null && data['checkInAt'] != null) {
        current['checkInAt'] = data['checkInAt'];
        current['checkInLatitude'] = data['checkInLatitude'];
        current['checkInLongitude'] = data['checkInLongitude'];
      }
      if (current['checkOutAt'] == null && data['checkOutAt'] != null) {
        current['checkOutAt'] = data['checkOutAt'];
        current['checkOutLatitude'] = data['checkOutLatitude'];
        current['checkOutLongitude'] = data['checkOutLongitude'];
      }
    }
    return byDate;
  }

  Map<String, dynamic> _withSyncedAttendance(
    Map<String, dynamic> data,
    Map<String, Map<String, dynamic>> attendanceByDate,
  ) {
    final date = _documentDate(data);
    if (date == null) {
      return data;
    }
    final synced = attendanceByDate[_dateKey(date)];
    if (synced == null) {
      return data;
    }
    final merged = Map<String, dynamic>.from(data);
    if (merged['checkInAt'] == null && synced['checkInAt'] != null) {
      merged['checkInAt'] = synced['checkInAt'];
      merged['checkInLatitude'] = synced['checkInLatitude'];
      merged['checkInLongitude'] = synced['checkInLongitude'];
    }
    if (merged['checkOutAt'] == null && synced['checkOutAt'] != null) {
      merged['checkOutAt'] = synced['checkOutAt'];
      merged['checkOutLatitude'] = synced['checkOutLatitude'];
      merged['checkOutLongitude'] = synced['checkOutLongitude'];
    }
    if (merged['checkOutAt'] != null) {
      merged['status'] = 'completed';
    } else if (merged['checkInAt'] != null &&
        (merged['status'] == null || merged['status'] == 'draft')) {
      merged['status'] = 'checked_in';
    }
    return merged;
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class LogbookFormPage extends StatefulWidget {
  const LogbookFormPage({
    super.key,
    required this.uid,
    required this.profile,
    this.existingDoc,
  });

  final String uid;
  final Map<String, dynamic> profile;
  final QueryDocumentSnapshot<Map<String, dynamic>>? existingDoc;

  @override
  State<LogbookFormPage> createState() => _LogbookFormPageState();
}

class _LogbookFormPageState extends State<LogbookFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _companyController = TextEditingController();
  final _activityController = TextEditingController();
  final _challengesController = TextEditingController();
  final _reflectionController = TextEditingController();
  final _picker = ImagePicker();

  final List<XFile> _photos = [];
  final List<String> _existingPhotoPaths = [];
  bool _loading = true;
  bool _saving = false;
  bool _processingPhotos = false;
  Position? _position;
  Map<String, dynamic>? _existingData;
  Map<String, dynamic>? _todayAttendance;
  DocumentReference<Map<String, dynamic>>? _documentRef;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    _initializeForm();
  }

  Future<void> _initializeForm() async {
    await _loadExistingEntry();
    if (!mounted) {
      return;
    }
    await _recoverLostCameraData();
  }

  Future<void> _recoverLostCameraData() async {
    try {
      await LogbookPhotoRecovery.ensureRetrieved();
      if (!mounted) {
        return;
      }
      final recovered = LogbookPhotoRecovery.takePhotos();
      if (LogbookPhotoRecovery.errorMessage != null) {
        _showMessage(
            'Foto dari kamera tidak dapat dipulihkan: ${LogbookPhotoRecovery.errorMessage}');
        LogbookPhotoRecovery.errorMessage = null;
      }
      final valid = <XFile>[];
      final remaining = (5 - _existingPhotoPaths.length - _photos.length)
          .clamp(0, 5);
      for (final file in recovered) {
        if (valid.length >= remaining) {
          break;
        }
        if (file.path.isNotEmpty && await File(file.path).exists()) {
          valid.add(file);
        }
        if (!mounted) {
          return;
        }
      }
      if (valid.isNotEmpty) {
        setState(() {
          _photos.addAll(valid);
          _processingPhotos = false;
        });
        if (_documentRef != null) {
          await _documentRef!.set({
            'cameraRecoveryPending': false,
            'updatedAt': FieldValue.serverTimestamp()
          }, SetOptions(merge: true));
          if (!mounted) {
            return;
          }
        }
        _showMessage('${valid.length} foto berhasil dipulihkan dari kamera.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Pemulihan foto gagal: ${_cleanError(error)}');
      }
    } finally {
      if (mounted && _processingPhotos) {
        setState(() => _processingPhotos = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _companyController.dispose();
    _activityController.dispose();
    _challengesController.dispose();
    _reflectionController.dispose();
    super.dispose();
  }

  String _defaultCompanyName() {
    return (widget.profile['internshipCompany'] ??
            widget.profile['companyName'] ??
            '')
        .toString()
        .trim();
  }

  Future<void> _loadExistingEntry() async {
    if (widget.existingDoc != null) {
      _documentRef = widget.existingDoc!.reference;
      _existingData = widget.existingDoc!.data();
      _existingPhotoPaths
        ..clear()
        ..addAll(_photoPaths(_existingData!));
      _loading = false;
      final existingCompany =
          (_existingData!['companyName'] ?? '').toString().trim();
      _companyController.text =
          existingCompany.isEmpty ? _defaultCompanyName() : existingCompany;
      _activityController.text =
          (_existingData!['activity'] ?? _existingData!['description'] ?? '')
              .toString();
      _challengesController.text =
          (_existingData!['challenges'] ?? '').toString();
      _reflectionController.text =
          (_existingData!['reflection'] ?? '').toString();
      return;
    }

    try {
      _documentRef = null;
      _existingData = null;
      _companyController.text = _defaultCompanyName();

      final applications = await BackendService.db
          .collection('applications')
          .where('studentId', isEqualTo: widget.uid)
          .get();
      final accepted = applications.docs.where((doc) {
        final status = (doc.data()['status'] ?? '').toString().toLowerCase();
        return status == 'accepted' ||
            status == 'diterima' ||
            status == 'menunggu_konfirmasi_selesai';
      }).toList()
        ..sort((a, b) {
          final aDate = _timestampDate(a.data()['updatedAt']) ??
              _timestampDate(a.data()['createdAt']) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          final bDate = _timestampDate(b.data()['updatedAt']) ??
              _timestampDate(b.data()['createdAt']) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          return bDate.compareTo(aDate);
        });
      if (accepted.isNotEmpty) {
        final company = (accepted.first.data()['companyName'] ?? '')
            .toString()
            .trim();
        if (company.isNotEmpty) {
          _companyController.text = company;
        }
      }

      _todayAttendance = await _fetchTodayAttendance(_dateKey(DateTime.now()));
    } catch (_) {
      // Form tetap dapat digunakan; proses simpan akan menampilkan error jika akses ditolak.
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<Map<String, dynamic>?> _fetchTodayAttendance(String dateKey) async {
    try {
      final snapshot = await BackendService.db
          .collection('logbooks')
          .where('studentId', isEqualTo: widget.uid)
          .get();
      final today = DateTime.now();
      Map<String, dynamic>? best;
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final isToday = data['logDate'] == dateKey ||
            (_timestampDate(data['checkInAt']) != null &&
                _sameDay(_timestampDate(data['checkInAt'])!, today));
        if (!isToday) {
          continue;
        }
        if (data['checkOutAt'] != null) {
          return data;
        }
        if (data['checkInAt'] != null) {
          best = data;
        }
      }
      return best;
    } catch (_) {
      return null;
    }
  }

  Future<void> _captureLocation() async {
    setState(() => _locationError = null);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Aktifkan GPS terlebih dahulu.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        throw Exception('Izin lokasi belum diberikan.');
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings:
            const LocationSettings(accuracy: LocationAccuracy.high),
      );
      if (mounted) {
        setState(() => _position = position);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _locationError = _cleanError(error));
      }
    }
  }

  Future<void> _persistCameraRecoveryDraft() async {
    final today = DateTime.now();
    final dateKey = _dateKey(today);
    _documentRef ??= BackendService.db.collection('logbooks').doc(
        '${widget.uid}_${dateKey}_${DateTime.now().millisecondsSinceEpoch}');
    await _documentRef!.set({
      'studentId': widget.uid,
      'logDate': dateKey,
      'title': 'Logbook Harian',
      'activity': _activityController.text.trim(),
      'description': _activityController.text.trim(),
      'challenges': _challengesController.text.trim(),
      'reflection': _reflectionController.text.trim(),
      'journalStatus': 'draft',
      'cameraRecoveryPending': true,
      'updatedAt': FieldValue.serverTimestamp(),
      if (_existingData == null) 'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    if (!mounted) {
      return;
    }
    _existingData = {
      ...?_existingData,
      'studentId': widget.uid,
      'logDate': dateKey,
      'activity': _activityController.text.trim(),
      'challenges': _challengesController.text.trim(),
      'reflection': _reflectionController.text.trim(),
      'journalStatus': 'draft',
    };
  }

  int get _totalPhotoCount => _existingPhotoPaths.length + _photos.length;

  Future<void> _pickCamera() async {
    if (_totalPhotoCount >= 5 || _processingPhotos || _saving) {
      return;
    }
    setState(() => _processingPhotos = true);
    try {
      await _persistCameraRecoveryDraft();
      if (!mounted) {
        return;
      }
      final photo = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 70,
        maxWidth: 1280,
        maxHeight: 1280,
      );
      if (!mounted) {
        return;
      }
      if (photo != null &&
          photo.path.isNotEmpty &&
          await File(photo.path).exists()) {
        if (!mounted) {
          return;
        }
        setState(() => _photos.add(photo));
      }
      if (_documentRef != null) {
        await _documentRef!.set({
          'cameraRecoveryPending': false,
          'updatedAt': FieldValue.serverTimestamp()
        }, SetOptions(merge: true));
        if (!mounted) {
          return;
        }
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Tidak dapat mengambil foto: ${_cleanError(error)}');
      }
    } finally {
      if (mounted) {
        setState(() => _processingPhotos = false);
      }
    }
  }

  Future<void> _pickGallery() async {
    if (_totalPhotoCount >= 5 || _processingPhotos || _saving) {
      return;
    }
    final remaining = 5 - _totalPhotoCount;
    setState(() => _processingPhotos = true);
    try {
      final selected = await _picker.pickMultiImage(
        imageQuality: 70,
        maxWidth: 1280,
        maxHeight: 1280,
      );
      if (!mounted) {
        return;
      }
      final valid = <XFile>[];
      for (final file in selected) {
        if (valid.length >= remaining) {
          break;
        }
        if (file.path.isNotEmpty && await File(file.path).exists()) {
          valid.add(file);
        }
        if (!mounted) {
          return;
        }
      }
      if (valid.isNotEmpty) {
        setState(() => _photos.addAll(valid));
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Tidak dapat memilih foto: ${_cleanError(error)}');
      }
    } finally {
      if (mounted) {
        setState(() => _processingPhotos = false);
      }
    }
  }

  Future<void> _showPhotoOptions() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Ambil foto dengan kamera'),
              onTap: () {
                Navigator.pop(context);
                _pickCamera();
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari galeri'),
              onTap: () {
                Navigator.pop(context);
                _pickGallery();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save({required bool asDraft}) async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    setState(() => _saving = true);
    try {
      final today = DateTime.now();
      final dateKey = _dateKey(today);
      final collection = BackendService.db.collection('logbooks');
      _documentRef ??= collection.doc(
          '${widget.uid}_${dateKey}_${DateTime.now().millisecondsSinceEpoch}');

      final uploadedPaths = <String>[];
      for (var index = 0; index < _photos.length; index++) {
        final photo = _photos[index];
        final extension = photo.path.split('.').last.toLowerCase();
        final safeExtension =
            extension == 'png' || extension == 'webp' ? extension : 'jpg';
        final contentType =
            safeExtension == 'jpg' ? 'image/jpeg' : 'image/$safeExtension';
        final fileName =
            '${DateTime.now().millisecondsSinceEpoch}_$index.$safeExtension';
        if (photo.path.isEmpty || !await File(photo.path).exists()) {
          throw Exception(
              'File foto tidak ditemukan. Hapus foto tersebut lalu ambil ulang.');
        }
        final bytes = await File(photo.path).readAsBytes();
        if (!mounted) {
          return;
        }
        final path = await BackendService.uploadPrivateFile(
          path: '${widget.uid}/logbooks/$dateKey/$fileName',
          bytes: bytes,
          contentType: contentType,
        );
        if (!mounted) {
          return;
        }
        uploadedPaths.add(path);
      }

      final allPaths = [..._existingPhotoPaths, ...uploadedPaths];
      final attendanceSource = (_existingData?['checkInAt'] != null)
          ? _existingData
          : (_todayAttendance ?? await _fetchTodayAttendance(dateKey));
      final oldCheckIn = _existingData?['checkInAt'] ?? attendanceSource?['checkInAt'];
      final oldCheckOut = _existingData?['checkOutAt'] ?? attendanceSource?['checkOutAt'];
      final attendanceStatus = oldCheckOut != null
          ? 'completed'
          : oldCheckIn != null
              ? 'open'
              : 'journal_only';

      final companyName = _companyController.text.trim();
      final payload = <String, dynamic>{
        'studentId': widget.uid,
        'logDate': dateKey,
        'title': 'Logbook Harian',
        if (companyName.isNotEmpty) 'companyName': companyName,
        'activity': _activityController.text.trim(),
        'description': _activityController.text.trim(),
        'challenges': _challengesController.text.trim(),
        'reflection': _reflectionController.text.trim(),
        'photoPaths': allPaths,
        'photoPath': allPaths.isEmpty ? null : allPaths.first,
        'journalStatus': asDraft ? 'draft' : 'submitted',
        'cameraRecoveryPending': false,
        'status': attendanceStatus,
        if (_existingData?['checkInAt'] == null && oldCheckIn != null)
          'checkInAt': oldCheckIn,
        if (_existingData?['checkInLatitude'] == null &&
            attendanceSource?['checkInLatitude'] != null)
          'checkInLatitude': attendanceSource!['checkInLatitude'],
        if (_existingData?['checkInLongitude'] == null &&
            attendanceSource?['checkInLongitude'] != null)
          'checkInLongitude': attendanceSource!['checkInLongitude'],
        if (_existingData?['checkOutAt'] == null && oldCheckOut != null)
          'checkOutAt': oldCheckOut,
        if (_existingData?['checkOutLatitude'] == null &&
            attendanceSource?['checkOutLatitude'] != null)
          'checkOutLatitude': attendanceSource!['checkOutLatitude'],
        if (_existingData?['checkOutLongitude'] == null &&
            attendanceSource?['checkOutLongitude'] != null)
          'checkOutLongitude': attendanceSource!['checkOutLongitude'],
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (_position != null) {
        payload['activityLatitude'] = _position!.latitude;
        payload['activityLongitude'] = _position!.longitude;
        payload['activityLocationAccuracy'] = _position!.accuracy;
      }
      if (_existingData == null) {
        payload['createdAt'] = FieldValue.serverTimestamp();
      }

      await _documentRef!.set(payload, SetOptions(merge: true));
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_cleanError(error))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final existing = _existingData ?? const <String, dynamic>{};
    final checkIn = existing['checkInAt'] ?? _todayAttendance?['checkInAt'];
    final checkOut = existing['checkOutAt'] ?? _todayAttendance?['checkOutAt'];

    return Scaffold(
      backgroundColor: _canvas,
      appBar: AppBar(
        backgroundColor: _canvas,
        foregroundColor: _navy,
        elevation: 0,
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Isi Logbook Harian',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            Text(
              (widget.profile['companyName'] ??
                      widget.profile['internshipCompany'] ??
                      'Catatan kegiatan magang')
                  .toString(),
              style: const TextStyle(fontSize: 11, color: Color(0xFF657187)),
            ),
          ],
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 14),
            child: CircleAvatar(
              radius: 17,
              backgroundColor: Color(0xFF8B5A00),
              child: Icon(Icons.person_outline, color: Colors.white, size: 19),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                children: [
                  _FormDateCard(
                    date: today,
                    checkIn: checkIn,
                    checkOut: checkOut,
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Tempat Magang / Perusahaan',
                    badge: 'Opsional',
                    helper:
                        'Terisi otomatis jika lamaran sudah diterima perusahaan, atau isi manual.',
                    child: TextFormField(
                      controller: _companyController,
                      textCapitalization: TextCapitalization.words,
                      maxLength: 120,
                      decoration: const InputDecoration(
                        hintText: 'Contoh: PT Maju Jaya / Dinas Kominfo',
                        counterText: '',
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Kegiatan Hari Ini',
                    requiredField: true,
                    helper:
                        'Deskripsikan pekerjaan atau hasil utama yang diselesaikan hari ini.',
                    child: TextFormField(
                      controller: _activityController,
                      minLines: 4,
                      maxLines: 6,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText:
                            'Tuliskan kegiatan yang benar-benar kamu kerjakan hari ini...',
                        counterText: '',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                              ? 'Kegiatan hari ini wajib diisi.'
                              : null,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Kendala / Hambatan',
                    badge: 'Opsional',
                    helper:
                        'Tuliskan jika ada kendala koordinasi, akses tools, maupun teknis lapangan.',
                    child: TextFormField(
                      controller: _challengesController,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText:
                            'Tidak ada kendala? Bagian ini boleh dikosongkan.',
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Hasil Belajar & Refleksi',
                    requiredField: true,
                    helper:
                        'Tuliskan keterampilan atau wawasan baru yang kamu peroleh.',
                    child: TextFormField(
                      controller: _reflectionController,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Apa hal baru yang kamu pelajari hari ini?',
                      ),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                              ? 'Hasil belajar dan refleksi wajib diisi.'
                              : null,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Dokumentasi Kegiatan',
                    badge: '$_totalPhotoCount / 5 Foto',
                    helper:
                        'Tambahkan maksimal 5 foto. Foto disimpan pada bucket privat dokumen-magang.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _saving ||
                                  _processingPhotos ||
                                  _totalPhotoCount >= 5
                              ? null
                              : _showPhotoOptions,
                          icon: const Icon(Icons.add_a_photo_outlined),
                          label: const Text('Ambil Foto / Pilih Galeri'),
                        ),
                        if (_processingPhotos) ...[
                          const SizedBox(height: 10),
                          const LinearProgressIndicator(),
                          const SizedBox(height: 6),
                          const Text('Memproses foto, mohon tunggu...',
                              style: TextStyle(
                                  fontSize: 12, color: Color(0xFF657187))),
                        ],
                        if (_existingPhotoPaths.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Foto tersimpan (${_existingPhotoPaths.length}) — ketuk foto untuk melihat',
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFF657187)),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 104,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _existingPhotoPaths.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                final path = _existingPhotoPaths[index];
                                return Stack(
                                  children: [
                                    GestureDetector(
                                      onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              _FullPhotoPage(path: path),
                                        ),
                                      ),
                                      child: SizedBox(
                                        width: 104,
                                        height: 104,
                                        child: _PrivatePhotoThumb(path: path),
                                      ),
                                    ),
                                    Positioned(
                                      right: 4,
                                      top: 4,
                                      child: IconButton.filledTonal(
                                        visualDensity: VisualDensity.compact,
                                        onPressed: _processingPhotos || _saving
                                            ? null
                                            : () => setState(() =>
                                                _existingPhotoPaths
                                                    .removeAt(index)),
                                        icon: const Icon(Icons.close, size: 16),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                        if (_photos.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 104,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _photos.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, index) => Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: SizedBox(
                                      width: 104,
                                      height: 104,
                                      child: _photos[index].path.isNotEmpty &&
                                              File(_photos[index].path)
                                                  .existsSync()
                                          ? Image.file(
                                              File(_photos[index].path),
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  const Center(
                                                      child: Icon(Icons
                                                          .broken_image_outlined)))
                                          : const Center(
                                              child: Icon(Icons
                                                  .image_not_supported_outlined)),
                                    ),
                                  ),
                                  Positioned(
                                    right: 4,
                                    top: 4,
                                    child: IconButton.filledTonal(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: _processingPhotos || _saving
                                          ? null
                                          : () => setState(
                                              () => _photos.removeAt(index)),
                                      icon: const Icon(Icons.close, size: 16),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _FormSection(
                    title: 'Lokasi Kegiatan',
                    badge: _position == null ? 'Belum diambil' : 'GPS tercatat',
                    helper:
                        'Lokasi GPS dapat disimpan sebagai informasi pendukung kegiatan.',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_position != null)
                          Text(
                            'Lat: ${_position!.latitude.toStringAsFixed(6)}  •  Long: ${_position!.longitude.toStringAsFixed(6)}',
                            style: const TextStyle(fontSize: 12, color: _blue),
                          )
                        else
                          const Text(
                            'Belum ada koordinat kegiatan yang diambil pada formulir ini.',
                            style: TextStyle(
                                fontSize: 12, color: Color(0xFF657187)),
                          ),
                        if (_locationError != null) ...[
                          const SizedBox(height: 6),
                          Text(_locationError!,
                              style: const TextStyle(
                                  color: Colors.red, fontSize: 12)),
                        ],
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _saving ? null : _captureLocation,
                          icon: const Icon(Icons.my_location_rounded),
                          label: const Text('Ambil Lokasi GPS'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: OutlinedButton.icon(
                          onPressed:
                              _saving ? null : () => _save(asDraft: true),
                          icon: const Icon(Icons.bookmark_border_rounded),
                          label: const Text('Draf'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: FilledButton.icon(
                          onPressed:
                              _saving ? null : () => _save(asDraft: false),
                          icon: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.send_rounded),
                          label: const Text('Simpan Logbook'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Pastikan catatan sesuai kegiatan yang benar-benar dilakukan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: Color(0xFF657187)),
                  ),
                ],
              ),
            ),
    );
  }
}

class _LogbookEntryCard extends StatelessWidget {
  const _LogbookEntryCard({required this.data, required this.onTap});

  final Map<String, dynamic> data;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final date = _documentDate(data) ?? DateTime.now();
    final company = (data['companyName'] ?? '').toString().trim();
    final activity =
        (data['activity'] ?? data['description'] ?? '').toString().trim();
    final checkIn = _timeText(data['checkInAt']);
    final checkOut = _timeText(data['checkOutAt']);
    final complete = data['checkOutAt'] != null;
    final hasCheckIn = data['checkInAt'] != null;
    final waitingCheckOut = hasCheckIn && !complete;
    final photos = _photoPaths(data);
    final journalStatus = (data['journalStatus'] ?? '').toString();
    final statusText = journalStatus == 'draft'
        ? 'Draf'
        : complete
            ? 'Lengkap'
            : waitingCheckOut
                ? 'Belum pulang'
                : 'Logbook tersimpan';
    final statusBackground = complete
        ? const Color(0xFFE1F7EE)
        : waitingCheckOut
            ? const Color(0xFFFFE9BD)
            : _paleBlue;
    final statusForeground = complete
        ? const Color(0xFF087A59)
        : waitingCheckOut
            ? const Color(0xFF8B5A00)
            : _blue;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: const Color(0xFFEBEEF4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      _formatDate(date),
                      style: const TextStyle(
                          color: _navy, fontWeight: FontWeight.w800),
                    ),
                  ),
                  _Pill(
                    icon: complete ? Icons.check_circle : Icons.circle,
                    text: statusText,
                    background: statusBackground,
                    foreground: statusForeground,
                  ),
                ],
              ),
              if (company.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  company,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF58657A),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.login_rounded, size: 15, color: _blue),
                  const SizedBox(width: 4),
                  Text(checkIn,
                      style: const TextStyle(fontSize: 12, color: _navy)),
                  const SizedBox(width: 12),
                  const Icon(Icons.logout_rounded, size: 15, color: _blue),
                  const SizedBox(width: 4),
                  Text(checkOut,
                      style: const TextStyle(fontSize: 12, color: _navy)),
                ],
              ),
              const SizedBox(height: 10),
              if (activity.isNotEmpty)
                Text(
                  activity,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Color(0xFF58657A), height: 1.35, fontSize: 13),
                )
              else
                const Text(
                  'Presensi tercatat tanpa logbook.',
                  style: TextStyle(
                    color: Color(0xFF7B879B),
                    fontSize: 12,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              if (photos.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(Icons.photo_library_outlined,
                        size: 15, color: _blue),
                    const SizedBox(width: 5),
                    Text('${photos.length} foto dokumentasi',
                        style: const TextStyle(fontSize: 11, color: _blue)),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  activity.isEmpty
                      ? 'Lihat detail / isi logbook  ›'
                      : 'Lihat catatan aktivitas  ›',
                  style: const TextStyle(
                      color: _blue, fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormDateCard extends StatelessWidget {
  const _FormDateCard(
      {required this.date, required this.checkIn, required this.checkOut});

  final DateTime date;
  final dynamic checkIn;
  final dynamic checkOut;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(17)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Pill(
                icon: Icons.calendar_today_outlined,
                text: _formatDate(date),
                background: const Color(0xFFFFE5BA),
                foreground: _navy,
              ),
              const Spacer(),
              const _Pill(
                icon: Icons.edit_calendar_outlined,
                text: 'Logbook Harian',
                background: _paleBlue,
                foreground: _blue,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Icon(Icons.business_outlined, color: _blue),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Presensi masuk: ${_timeText(checkIn)}  •  Pulang: ${_timeText(checkOut)}',
                  style: const TextStyle(
                      color: _navy, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FormSection extends StatelessWidget {
  const _FormSection({
    required this.title,
    required this.child,
    this.helper,
    this.badge,
    this.requiredField = false,
  });

  final String title;
  final Widget child;
  final String? helper;
  final String? badge;
  final bool requiredField;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFEBEEF4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: const TextStyle(
                        color: _navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w800),
                    children: [
                      TextSpan(text: title),
                      if (requiredField)
                        const TextSpan(
                            text: ' *', style: TextStyle(color: Colors.red)),
                    ],
                  ),
                ),
              ),
              if (badge != null)
                _Pill(
                  text: badge!,
                  background: _paleBlue,
                  foreground: _blue,
                ),
            ],
          ),
          if (helper != null) ...[
            const SizedBox(height: 5),
            Text(helper!,
                style: const TextStyle(
                    color: Color(0xFF657187), fontSize: 11, height: 1.35)),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    this.icon,
    required this.text,
    required this.background,
    required this.foreground,
  });

  final IconData? icon;
  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
          color: background, borderRadius: BorderRadius.circular(30)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 5),
          ],
          Text(
            text,
            style: TextStyle(
                color: foreground, fontSize: 10, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
          color: _canvas, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 11, color: Color(0xFF657187))),
          const SizedBox(height: 4),
          Text(value,
              style: const TextStyle(
                  fontSize: 17, color: _navy, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({required this.title, required this.value});
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style:
                  const TextStyle(color: _navy, fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          Text(value.isEmpty ? '-' : value,
              style: const TextStyle(color: Color(0xFF58657A), height: 1.4)),
        ],
      ),
    );
  }
}

class _PrivatePhotoThumb extends StatelessWidget {
  const _PrivatePhotoThumb({required this.path});
  final String path;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: BackendService.supabase.storage
          .from('dokumen-magang')
          .createSignedUrl(path, 3600),
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              snapshot.data!,
              width: 104,
              height: 104,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _photoPlaceholder(),
            ),
          );
        }
        return _photoPlaceholder();
      },
    );
  }

  Widget _photoPlaceholder() => Container(
        width: 104,
        height: 104,
        decoration: BoxDecoration(
            color: _paleBlue, borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.image_outlined, color: _blue),
      );
}

class _EmptyLogbookCard extends StatelessWidget {
  const _EmptyLogbookCard({
    this.title = 'Belum ada aktivitas logbook',
    this.message = 'Mulai dengan mencatat kegiatan magang hari ini.',
  });

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Column(
        children: [
          const Icon(Icons.menu_book_outlined,
              size: 42, color: Color(0xFF8B9AB0)),
          const SizedBox(height: 10),
          Text(title,
              style:
                  const TextStyle(color: _navy, fontWeight: FontWeight.w800)),
          const SizedBox(height: 5),
          Text(message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF657187), fontSize: 12)),
        ],
      ),
    );
  }
}

class _LogbookError extends StatelessWidget {
  const _LogbookError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 44, color: _blue),
            const SizedBox(height: 12),
            const Text('Logbook belum dapat dimuat',
                style: TextStyle(
                    color: _navy, fontWeight: FontWeight.w800, fontSize: 17)),
            const SizedBox(height: 8),
            Text(message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF657187))),
            const SizedBox(height: 14),
            OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Muat ulang')),
          ],
        ),
      ),
    );
  }
}

int _compareNewestFirst(
  QueryDocumentSnapshot<Map<String, dynamic>> a,
  QueryDocumentSnapshot<Map<String, dynamic>> b,
) {
  final first =
      _documentDate(a.data()) ?? DateTime.fromMillisecondsSinceEpoch(0);
  final second =
      _documentDate(b.data()) ?? DateTime.fromMillisecondsSinceEpoch(0);
  final dateComparison = second.compareTo(first);
  if (dateComparison != 0) {
    return dateComparison;
  }
  final firstTimestamp = _timestampDate(a.data()['createdAt']) ??
      _timestampDate(a.data()['updatedAt']) ??
      _timestampDate(a.data()['checkInAt']) ??
      DateTime.fromMillisecondsSinceEpoch(0);
  final secondTimestamp = _timestampDate(b.data()['createdAt']) ??
      _timestampDate(b.data()['updatedAt']) ??
      _timestampDate(b.data()['checkInAt']) ??
      DateTime.fromMillisecondsSinceEpoch(0);
  return secondTimestamp.compareTo(firstTimestamp);
}

DateTime? _documentDate(Map<String, dynamic> data) {
  final logDate = data['logDate'];
  if (logDate is String) {
    final parsed = DateTime.tryParse(logDate);
    if (parsed != null) {
      return parsed;
    }
  }
  return _timestampDate(data['checkInAt']) ??
      _timestampDate(data['createdAt']) ??
      _timestampDate(data['updatedAt']);
}

DateTime? _timestampDate(dynamic value) {
  if (value is Timestamp) {
    return value.toDate();
  }
  if (value is DateTime) {
    return value;
  }
  return null;
}

bool _sameDay(DateTime first, DateTime second) =>
    first.year == second.year &&
    first.month == second.month &&
    first.day == second.day;

String _dateKey(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

// PDF Table Helpers
pw.Widget _buildTableHeader(String text) => pw.Container(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        style: const pw.TextStyle(
          fontSize: 9,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
        ),
        textAlign: pw.TextAlign.center,
      ),
    );

pw.Widget _buildTableCell(String text) => pw.Container(
      padding: const pw.EdgeInsets.all(5),
      child: pw.Text(
        text,
        style: const pw.TextStyle(fontSize: 8),
        overflow: pw.TextOverflow.span,
      ),
    );

String _formatDate(DateTime date) =>
    '${_dayName(date.weekday)}, ${date.day} ${_monthName(date.month)} ${date.year}';

String _dayName(int weekday) => const [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Minggu'
    ][weekday - 1];

String _monthName(int month) => const [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember'
    ][month - 1];

String _timeText(dynamic value) {
  final date = _timestampDate(value);
  if (date == null) {
    return '--:-- WIB';
  }
  return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')} WIB';
}

String _locationText(Map<String, dynamic>? data) {
  if (data == null) {
    return 'Koordinat akan tercatat setelah presensi GPS.';
  }
  final latitude = data['checkInLatitude'];
  final longitude = data['checkInLongitude'];
  if (latitude is num && longitude is num) {
    return 'Lat ${latitude.toStringAsFixed(5)} • Long ${longitude.toStringAsFixed(5)}';
  }
  return 'Lokasi belum tercatat untuk hari ini.';
}

List<String> _photoPaths(Map<String, dynamic> data) {
  final paths = data['photoPaths'];
  if (paths is List) {
    return paths.whereType<String>().where((path) => path.isNotEmpty).toList();
  }
  final single = data['photoPath'];
  if (single is String && single.isNotEmpty) {
    return [single];
  }
  return const [];
}

String _cleanError(Object error) {
  final message = error.toString().replaceFirst('Exception: ', '');
  if (message.contains('permission-denied')) {
    return 'Akses Firestore ditolak. Periksa Firestore Rules untuk koleksi logbooks.';
  }
  if (message.contains('Bucket not found') || message.contains('bucket')) {
    return 'Penyimpanan dokumen-magang belum tersedia atau policy bucket belum sesuai.';
  }
  if (message.contains('"alg"') ||
      message.contains('Algorithm') ||
      message.contains('403')) {
    return 'Akses Supabase Storage ditolak (403). Aktifkan Firebase di Authentication > Third-Party Auth pada Supabase Dashboard.';
  }
  return message;
}

class _FullPhotoPage extends StatelessWidget {
  const _FullPhotoPage({required this.path});
  final String path;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: FutureBuilder<String>(
          future: BackendService.supabase.storage
              .from('dokumen-magang')
              .createSignedUrl(path, 3600),
          builder: (context, snapshot) {
            if (snapshot.hasData) {
              return InteractiveViewer(
                child: Image.network(
                  snapshot.data!,
                  fit: BoxFit.contain,
                ),
              );
            }
            if (snapshot.hasError) {
              return const Icon(Icons.broken_image, color: Colors.white);
            }
            return const CircularProgressIndicator();
          },
        ),
      ),
    );
  }
}

String _friendlyError(Object? error) {
  if (error.toString().contains('permission-denied')) {
    return 'Akses data logbook ditolak oleh Firestore Rules. Pastikan pengguna login sebagai mahasiswa dan rules sudah diterapkan.';
  }
  return 'Periksa koneksi internet, konfigurasi Firebase, lalu coba muat ulang.';
}
