import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/services/backend_service.dart';

class CompanyApplicationPage extends StatefulWidget {
  const CompanyApplicationPage({
    super.key,
    required this.uid,
    required this.profile,
    required this.company,
  });

  final String uid;
  final Map<String, dynamic> profile;
  final Map<String, dynamic> company;

  @override
  State<CompanyApplicationPage> createState() => _CompanyApplicationPageState();
}

class _CompanyApplicationPageState extends State<CompanyApplicationPage> {
  final _formKey = GlobalKey<FormState>();
  final _motivation = TextEditingController();
  String? _position;
  DateTime? _startDate;
  DateTime? _endDate;
  PlatformFile? _cv;
  Uint8List? _cvBytes;
  bool _sending = false;

  String _profileValue(List<String> keys) {
    for (final key in keys) {
      final value = widget.profile[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return 'Belum diisi';
  }

  static const List<String> _defaultPositions = [
    'Software Engineer',
    'Frontend Developer',
    'Backend Developer',
    'Mobile Developer (Flutter / Android / iOS)',
    'UI/UX Designer',
    'Data Analyst / Data Scientist',
    'Quality Assurance (QA) / Software Tester',
    'DevOps / Cloud Engineer',
    'Cyber Security',
    'IT Support & Network Engineer',
    'Product Management',
    'Digital Marketing & SEO',
    'Content Creator & Social Media',
    'Graphic Designer / Creative',
    'Human Resources (HR)',
    'Finance & Accounting',
    'Administrasi & Operasional',
    'Business Development / Sales',
    'Lainnya',
  ];

  List<String> get _positions {
    final companyPositions = (widget.company['internships'] as List? ?? const [])
        .map((item) => item.toString().trim())
        .where((item) => item.isNotEmpty)
        .toSet()
        .toList();
    if (companyPositions.isNotEmpty) {
      return {...companyPositions, ..._defaultPositions}.toList();
    }
    return _defaultPositions;
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _motivation.dispose();
    super.dispose();
  }

  Future<void> _chooseDate({required bool start}) async {
    final now = DateTime.now();
    final initial = start
        ? (_startDate ?? now)
        : (_endDate ?? _startDate ?? now.add(const Duration(days: 30)));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: start ? DateTime(now.year - 1) : (_startDate ?? now),
      lastDate: DateTime(now.year + 5),
      helpText:
          start ? 'Pilih tanggal mulai magang' : 'Pilih tanggal selesai magang',
    );
    if (!mounted || picked == null) return;
    setState(() {
      if (start) {
        _startDate = picked;
        if (_endDate != null && _endDate!.isBefore(picked)) _endDate = null;
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _chooseCv() async {
    try {
      // file_picker 13.x memakai API statis dan membaca isi file secara async.
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (!mounted || file == null) return;
      if (!file.name.toLowerCase().endsWith('.pdf')) {
        _message('CV harus berupa file PDF.');
        return;
      }
      final fileLength = file.lengthSync() ?? await file.length();
      if (!mounted) return;
      if (fileLength == null || fileLength <= 0) {
        _message('Ukuran file CV tidak dapat dibaca. Pilih file lain.');
        return;
      }
      if (fileLength > 5 * 1024 * 1024) {
        _message('Ukuran CV maksimal 5 MB.');
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        _message(
            'File CV kosong atau tidak dapat dibaca. Pilih file PDF lain.');
        return;
      }
      setState(() {
        _cv = file;
        _cvBytes = bytes;
      });
    } catch (error) {
      if (mounted) _message('Gagal memilih CV: $error');
    }
  }

  Future<void> _submit() async {
    if (_sending) return;
    if (!_formKey.currentState!.validate()) return;
    if (_startDate == null || _endDate == null) {
      _message('Pilih tanggal mulai dan tanggal selesai magang.');
      return;
    }
    if (_endDate!.isBefore(_startDate!)) {
      _message('Tanggal selesai tidak boleh sebelum tanggal mulai.');
      return;
    }

    setState(() => _sending = true);
    try {
      final applications = BackendService.db.collection('applications');
      final targetCompanyUid =
          (widget.company['uid'] ?? widget.company['id'] ?? '').toString();
      final companyId = targetCompanyUid.isNotEmpty
          ? targetCompanyUid
          : 'directory_${widget.company['name']}';
      // ID deterministik membuat satu mahasiswa hanya memiliki satu dokumen
      // pengajuan aktif untuk perusahaan yang sama, termasuk saat dua perangkat mengirim bersamaan.
      final ref = applications.doc('${widget.uid}_$companyId');
      final previous = await ref.get();
      if (!mounted) return;
      if (previous.exists && previous.data()?['status'] != 'dibatalkan') {
        _message('Kamu sudah memiliki pengajuan ke perusahaan ini.');
        return;
      }
      String? cvPath;
      if (_cv != null) {
        cvPath = await BackendService.uploadPrivateFile(
          path:
              '${widget.uid}/applications/${ref.id}/cv_${DateTime.now().millisecondsSinceEpoch}.pdf',
          bytes: _cvBytes!,
          contentType: 'application/pdf',
        );
        if (!mounted) return;
      }

      final profileName = _profileValue(['name', 'nama']);
      final nim = _profileValue(['nim']);
      final program = _profileValue(['programStudi', 'program_studi', 'prodi']);
      final year = _profileValue(['angkatan']);
      final phone = _profileValue(['phone', 'nomorTelepon', 'noTelepon']);
      final payload = <String, dynamic>{
        'uid': widget.uid,
        'studentId': widget.uid,
        'studentName': profileName,
        'nim': nim,
        'programStudi': program,
        'angkatan': year,
        'phone': phone,
        'companyId': companyId,
        if (targetCompanyUid.isNotEmpty) 'ownerId': targetCompanyUid,
        'companyName': (widget.company['name'] ??
                widget.company['namaPerusahaan'] ??
                'Perusahaan')
            .toString(),
        'posisi': _position,
        'position': _position,
        'tanggalMulai': Timestamp.fromDate(_startDate!),
        'tanggalSelesai': Timestamp.fromDate(_endDate!),
        'motivasi': _motivation.text.trim(),
        'cvUrl': cvPath,
        'status': 'menunggu',
        'createdAt': FieldValue.serverTimestamp(),
      };
      await BackendService.db.runTransaction((transaction) async {
        final latest = await transaction.get(ref);
        if (latest.exists && latest.data()?['status'] != 'dibatalkan') {
          throw StateError('Pengajuan aktif untuk perusahaan ini sudah ada.');
        }
        transaction.set(ref, payload);
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) _message('Pengajuan gagal dikirim: $error');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  String _dateLabel(DateTime? value) => value == null
      ? 'Pilih tanggal'
      : '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FF),
      appBar: AppBar(
        title: const Text('Pengajuan Magang'),
        backgroundColor: const Color(0xFFFFF7E5),
        foregroundColor: const Color(0xFF0B1C30),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.company['name'].toString(),
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(widget.company['field'].toString(),
                          style: const TextStyle(color: Color(0xFF657187))),
                    ]),
              ),
            ),
            const SizedBox(height: 12),
            _section('Data Profil (otomatis)', [
              _readOnly('Nama', _profileValue(['name', 'nama'])),
              _readOnly('NIM', _profileValue(['nim'])),
              _readOnly('Program studi',
                  _profileValue(['programStudi', 'program_studi', 'prodi'])),
              _readOnly('Angkatan', _profileValue(['angkatan'])),
              _readOnly('Nomor telepon',
                  _profileValue(['phone', 'nomorTelepon', 'noTelepon'])),
            ]),
            const SizedBox(height: 12),
            _section('Detail Pengajuan', [
              DropdownButtonFormField<String>(
                initialValue: _position,
                isExpanded: true,
                decoration: const InputDecoration(
                    labelText: 'Posisi / bidang magang *',
                    hintText: 'Pilih posisi magang'),
                items: _positions
                    .map((item) =>
                        DropdownMenuItem(value: item, child: Text(item)))
                    .toList(),
                onChanged: _sending
                    ? null
                    : (value) => setState(() => _position = value),
                validator: (value) => value == null || value.isEmpty
                    ? 'Pilih posisi magang.'
                    : null,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _sending ? null : () => _chooseDate(start: true),
                icon: const Icon(Icons.calendar_month_outlined),
                label: Text('Tanggal mulai: ${_dateLabel(_startDate)}'),
              ),
              OutlinedButton.icon(
                onPressed: _sending ? null : () => _chooseDate(start: false),
                icon: const Icon(Icons.event_available_outlined),
                label: Text('Tanggal selesai: ${_dateLabel(_endDate)}'),
              ),
              TextFormField(
                controller: _motivation,
                minLines: 3,
                maxLines: 5,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                    labelText: 'Motivasi / alasan pengajuan *',
                    hintText:
                        'Jelaskan alasan ingin magang di perusahaan ini.'),
                validator: (value) => value == null || value.trim().length < 30
                    ? 'Motivasi minimal 30 karakter.'
                    : null,
              ),
              const SizedBox(height: 8),
              if (_cv == null)
                OutlinedButton.icon(
                  onPressed: _sending ? null : _chooseCv,
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Unggah CV PDF (opsional)'),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xFFD97706)),
                    color: const Color(0xFFFFFBEB),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    children: [
                      const Icon(Icons.picture_as_pdf_outlined,
                          size: 20, color: Color(0xFFD97706)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _cv!.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFFD97706),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: _sending
                            ? null
                            : () => setState(() {
                                  _cv = null;
                                  _cvBytes = null;
                                }),
                        borderRadius: BorderRadius.circular(16),
                        child: const Padding(
                          padding: EdgeInsets.all(4.0),
                          child: Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 4),
              const Text('Format PDF, ukuran maksimal 5 MB.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF657187))),
            ]),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _sending ? null : _submit,
              icon: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded),
              label:
                  Text(_sending ? 'Mengirim pengajuan...' : 'Kirim Pengajuan'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            ...children,
          ]),
        ),
      );

  Widget _readOnly(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: InputDecorator(
          decoration: InputDecoration(
              labelText: label,
              filled: true,
              fillColor: const Color(0xFFF3F5F9)),
          child: Text(value),
        ),
      );
}
