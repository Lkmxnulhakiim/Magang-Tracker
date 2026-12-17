import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/backend_service.dart';

class JobDetailPage extends StatefulWidget {
  const JobDetailPage({
    super.key,
    required this.jobId,
    required this.job,
    required this.uid,
    required this.role,
    required this.onApply,
  });

  final String jobId;
  final Map<String, dynamic> job;
  final String uid;
  final String role;
  final Future<bool> Function(String? cvPath) onApply;

  @override
  State<JobDetailPage> createState() => _JobDetailPageState();
}

class _JobDetailPageState extends State<JobDetailPage> {
  int _selectedTab = 0;
  bool _saved = false;
  bool _savingBookmark = false;
  bool _checkingApplication = true;
  bool _alreadyApplied = false;
  bool _applying = false;
  PlatformFile? _cvFile;

  bool get _isStudent => widget.role == 'mahasiswa';

  String _value(String key, [String fallback = '']) {
    final value = widget.job[key];
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  List<String> _listValue(String key) {
    final value = widget.job[key];
    if (value is List) {
      return value
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList();
    }
    if (value is String && value.trim().isNotEmpty) {
      return value
          .split(RegExp(r'[\n•;]'))
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList();
    }
    return const [];
  }

  DateTime? _dateValue(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  String _dateLabel(dynamic value) {
    final date = _dateValue(value);
    if (date == null) return value?.toString() ?? 'Tidak dicantumkan';
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _postedLabel() {
    final date = _dateValue(widget.job['createdAt']);
    if (date == null) return 'Tanggal publikasi tidak tersedia';
    final days = DateTime.now().difference(date).inDays;
    if (days <= 0) return 'Diposting hari ini';
    if (days == 1) return 'Diposting 1 hari lalu';
    if (days < 30) return 'Diposting $days hari lalu';
    return 'Diposting ${_dateLabel(date)}';
  }

  @override
  void initState() {
    super.initState();
    _loadSavedStatus();
    if (_isStudent) _loadApplicationStatus();
  }

  Future<void> _loadSavedStatus() async {
    try {
      final snapshot = await BackendService.db
          .collection('savedJobs')
          .where('userId', isEqualTo: widget.uid)
          .get();
      final saved = snapshot.docs.any(
        (doc) => doc.data()['jobId'] == widget.jobId,
      );
      if (mounted) setState(() => _saved = saved);
    } catch (_) {
      // Status simpan tidak menghalangi pengguna membaca detail lowongan.
    }
  }

  Future<void> _loadApplicationStatus() async {
    try {
      final snapshot = await BackendService.db
          .collection('applications')
          .where('studentId', isEqualTo: widget.uid)
          .get();
      final applied = snapshot.docs.any(
        (doc) => doc.data()['jobId'] == widget.jobId,
      );
      if (mounted) setState(() => _alreadyApplied = applied);
    } catch (_) {
      // Tombol lamaran tetap dapat dicoba; server tetap memeriksa izin.
    } finally {
      if (mounted) setState(() => _checkingApplication = false);
    }
  }

  Future<void> _shareJob() async {
    final title = _value('title', 'Lowongan magang');
    final company = _value('companyName', 'Perusahaan');
    final location = _value('location', 'Lokasi tidak dicantumkan');
    final text = '$title\n$company\n$location\nID lowongan: ${widget.jobId}';
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Informasi lowongan disalin.')),
    );
  }

  Future<void> _toggleSaved() async {
    if (_savingBookmark) return;
    setState(() => _savingBookmark = true);
    try {
      final snapshot = await BackendService.db
          .collection('savedJobs')
          .where('userId', isEqualTo: widget.uid)
          .get();
      final existing = snapshot.docs.where(
        (doc) => doc.data()['jobId'] == widget.jobId,
      );
      if (existing.isNotEmpty) {
        await existing.first.reference.delete();
        if (mounted) setState(() => _saved = false);
      } else {
        await BackendService.db
            .collection('savedJobs')
            .doc('${widget.uid}_${widget.jobId}')
            .set({
          'userId': widget.uid,
          'jobId': widget.jobId,
          'title': _value('title', 'Lowongan magang'),
          'companyName': _value('companyName', 'Perusahaan'),
          'createdAt': FieldValue.serverTimestamp(),
        });
        if (mounted) setState(() => _saved = true);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _saved ? 'Lowongan disimpan.' : 'Lowongan dihapus dari simpanan.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Tidak dapat menyimpan lowongan. Periksa akses Firestore.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _savingBookmark = false);
    }
  }

  Future<void> _reportJob() async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Laporkan lowongan'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Alasan laporan',
            hintText: 'Jelaskan masalah pada lowongan ini',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Kirim laporan'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || reason.isEmpty) return;

    try {
      await BackendService.db.collection('jobReports').add({
        'jobId': widget.jobId,
        'jobTitle': _value('title', 'Lowongan magang'),
        'reporterId': widget.uid,
        'reason': reason,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Laporan berhasil dikirim ke admin.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Laporan belum dapat dikirim. Periksa aturan Firestore.'),
          ),
        );
      }
    }
  }

  Future<void> _pickCv() async {
    if (_applying || _alreadyApplied) return;
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    if (file == null) return;
    if (!file.name.toLowerCase().endsWith('.pdf')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('CV harus berupa file PDF.')),
        );
      }
      return;
    }
    final length = file.lengthSync() ?? await file.length();
    if (length == null || length <= 0 || length > 5 * 1024 * 1024) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Ukuran CV harus antara 1 byte dan 5 MB.')),
        );
      }
      return;
    }
    if (!mounted) return;
    setState(() => _cvFile = file);
  }

  void _clearCv() {
    setState(() => _cvFile = null);
  }

  Future<void> _submitCv() async {
    final file = _cvFile;
    if (file == null || _applying || _alreadyApplied) return;
    setState(() => _applying = true);
    try {
      final bytes = await file.readAsBytes();
      final cvPath = await BackendService.uploadPrivateFile(
        path:
            '${widget.uid}/applications/${widget.jobId}/cv_${DateTime.now().millisecondsSinceEpoch}.pdf',
        bytes: bytes,
        contentType: 'application/pdf',
      );
      if (!mounted) return;
      final created = await widget.onApply(cvPath);
      if (!mounted) return;
      setState(() {
        _cvFile = null;
        if (created) _alreadyApplied = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            created ? 'Lamaran berhasil dikirim.' : 'Kamu sudah melamar lowongan ini.',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Lamaran gagal dikirim. Periksa profil dan koneksi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _applying = false);
    }
  }

  Widget _sectionCard({
    required IconData icon,
    required String title,
    required Widget child,
    Color? iconColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF4FF),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 21, color: iconColor ?? const Color(0xFF006398)),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF0B1C30),
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  Widget _bulletList(List<String> items) {
    return Column(
      children: items
          .map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 21,
                    height: 21,
                    margin: const EdgeInsets.only(top: 1),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFE7B2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 14,
                      color: Color(0xFF805900),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item,
                      style: const TextStyle(
                        color: Color(0xFF514532),
                        height: 1.45,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildDescription() {
    final description = _value('description');
    final companyDescription = _value('companyDescription');
    final responsibilities = _listValue('responsibilities');
    final mentorName = _value('mentorName');
    final mentorRole = _value('mentorRole');
    final postedByName = _value('postedByName');
    final postedByRole = _value('postedByRole');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (description.isNotEmpty)
          _sectionCard(
            icon: Icons.description_outlined,
            title: 'Tentang Posisi Ini',
            child: Text(
              description,
              style: const TextStyle(
                color: Color(0xFF514532),
                height: 1.55,
                fontSize: 13,
              ),
            ),
          ),
        if (responsibilities.isNotEmpty) ...[
          const SizedBox(height: 14),
          _sectionCard(
            icon: Icons.task_alt_rounded,
            title: 'Tanggung Jawab Utama',
            iconColor: const Color(0xFF9A6A00),
            child: _bulletList(responsibilities),
          ),
        ],
        if (companyDescription.isNotEmpty) ...[
          const SizedBox(height: 14),
          _sectionCard(
            icon: Icons.apartment_rounded,
            title: 'Tentang Perusahaan',
            child: Text(
              companyDescription,
              style: const TextStyle(
                color: Color(0xFF514532),
                height: 1.55,
                fontSize: 13,
              ),
            ),
          ),
        ],
        if (mentorName.isNotEmpty) ...[
          const SizedBox(height: 14),
          _sectionCard(
            icon: Icons.support_agent_rounded,
            title: 'Mentor / Kontak Penempatan',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mentorName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (mentorRole.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(mentorRole),
                ],
              ],
            ),
          ),
        ],
        if (postedByName.isNotEmpty) ...[
          const SizedBox(height: 14),
          _sectionCard(
            icon: Icons.badge_outlined,
            title: 'Diposting oleh',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(postedByName,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                if (postedByRole.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(postedByRole),
                ],
              ],
            ),
          ),
        ],
        if (description.isEmpty &&
            responsibilities.isEmpty &&
            companyDescription.isEmpty &&
            mentorName.isEmpty &&
            postedByName.isEmpty)
          _sectionCard(
            icon: Icons.info_outline,
            title: 'Informasi lowongan',
            child: const Text('Penyedia belum menambahkan deskripsi tambahan.'),
          ),
      ],
    );
  }

  Widget _buildRequirements() {
    final requirements = _listValue('requirements');
    final benefits = _listValue('benefits');
    final studyPrograms = _listValue('studyPrograms');
    final minimumSemester = _value('minimumSemester');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (requirements.isNotEmpty)
          _sectionCard(
            icon: Icons.fact_check_outlined,
            title: 'Kualifikasi Pendaftar',
            child: _bulletList(requirements),
          ),
        if (studyPrograms.isNotEmpty || minimumSemester.isNotEmpty) ...[
          const SizedBox(height: 14),
          _sectionCard(
            icon: Icons.school_outlined,
            title: 'Ketentuan Akademik',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (studyPrograms.isNotEmpty)
                  Text('Program studi: ${studyPrograms.join(', ')}'),
                if (minimumSemester.isNotEmpty) ...[
                  if (studyPrograms.isNotEmpty) const SizedBox(height: 7),
                  Text('Minimal semester: $minimumSemester'),
                ],
              ],
            ),
          ),
        ],
        if (benefits.isNotEmpty) ...[
          const SizedBox(height: 14),
          _sectionCard(
            icon: Icons.card_giftcard_outlined,
            title: 'Benefit',
            iconColor: const Color(0xFF9A6A00),
            child: _bulletList(benefits),
          ),
        ],
        if (requirements.isEmpty &&
            studyPrograms.isEmpty &&
            minimumSemester.isEmpty &&
            benefits.isEmpty)
          _sectionCard(
            icon: Icons.info_outline,
            title: 'Syarat & Kualifikasi',
            child: const Text('Persyaratan belum dicantumkan oleh penyedia.'),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = _value('title', 'Lowongan Magang');
    final company = _value('companyName', 'Perusahaan');
    final location = _value('location', 'Lokasi tidak dicantumkan');
    final workMode = _value('workMode');
    final internshipType = _value('type', 'Magang');
    final period = _value('internshipPeriod');
    final deadline = widget.job['applicationDeadline'];
    final allowance = _value('allowance');
    final applicantCount = widget.job['applicantCount'];
    final coverUrl = _value('coverImageUrl');
    final worksiteLabel = _value('worksiteLabel');
    final companyVerified = widget.job['companyVerified'] == true;
    final showMetrics =
        period.isNotEmpty || deadline != null || allowance.isNotEmpty;

    return ExcludeSemantics(
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FF),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F9FF),
        title: const Text('Detail Lowongan'),
        actions: [
          IconButton(
            tooltip: 'Salin informasi lowongan',
            onPressed: _shareJob,
            icon: const Icon(Icons.share_outlined),
          ),
          IconButton(
            tooltip: 'Laporkan lowongan',
            onPressed: _reportJob,
            icon: const Icon(Icons.flag_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF4FF),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        color: const Color(0xFF006398),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(
                        Icons.apartment_rounded,
                        color: Colors.white,
                        size: 29,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  company,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF514532),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (companyVerified) ...[
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.verified_rounded,
                                  size: 16,
                                  color: Color(0xFF006398),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            title,
                            style: const TextStyle(
                              color: Color(0xFF0B1C30),
                              fontSize: 19,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 16,
                                color: Color(0xFF847560),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  workMode.isEmpty
                                      ? location
                                      : '$location ($workMode)',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF545F73),
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 15),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    _InfoChip(
                      icon: Icons.school_outlined,
                      label: internshipType,
                      background: const Color(0xFFD8E9FF),
                      foreground: const Color(0xFF004B73),
                    ),
                    if (companyVerified)
                      const _InfoChip(
                        icon: Icons.verified_user_outlined,
                        label: 'Terverifikasi',
                        background: Color(0xFFDCE9FF),
                        foreground: Color(0xFF004B73),
                      ),
                  ],
                ),
                const SizedBox(height: 13),
                Row(
                  children: [
                    const Icon(Icons.schedule_rounded,
                        size: 14, color: Color(0xFF847560)),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        _postedLabel(),
                        style: const TextStyle(
                            fontSize: 11, color: Color(0xFF847560)),
                      ),
                    ),
                    if (applicantCount is num)
                      Row(
                        children: [
                          const Icon(Icons.group_outlined,
                              size: 15, color: Color(0xFF006398)),
                          const SizedBox(width: 4),
                          Text(
                            '$applicantCount pelamar',
                            style: const TextStyle(
                              color: Color(0xFF006398),
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (showMetrics) ...[
            const SizedBox(height: 13),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (period.isNotEmpty)
                  _MetricCard(
                    icon: Icons.access_time_rounded,
                    label: 'Periode',
                    value: period,
                    accent: const Color(0xFFD8E9FF),
                  ),
                if (deadline != null)
                  _MetricCard(
                    icon: Icons.event_available_outlined,
                    label: 'Batas Lamaran',
                    value: _dateLabel(deadline),
                    accent: const Color(0xFFFFDAD6),
                  ),
                if (allowance.isNotEmpty)
                  _MetricCard(
                    icon: Icons.payments_outlined,
                    label: 'Uang Saku',
                    value: allowance,
                    accent: const Color(0xFFFFDEAC),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 15),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF4FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                _DetailTab(
                  label: 'Deskripsi Pekerjaan',
                  selected: _selectedTab == 0,
                  onTap: () => setState(() => _selectedTab = 0),
                ),
                _DetailTab(
                  label: 'Syarat & Kualifikasi',
                  selected: _selectedTab == 1,
                  onTap: () => setState(() => _selectedTab = 1),
                ),
              ],
            ),
          ),
          if (_selectedTab == 0 && coverUrl.isNotEmpty) ...[
            const SizedBox(height: 15),
            ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: Stack(
                alignment: Alignment.bottomLeft,
                children: [
                  Image.network(
                    coverUrl,
                    width: double.infinity,
                    height: 176,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      height: 176,
                      width: double.infinity,
                      color: const Color(0xFFDCE9FF),
                      alignment: Alignment.center,
                      child: const Icon(Icons.image_not_supported_outlined,
                          size: 36),
                    ),
                  ),
                  if (worksiteLabel.isNotEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(11),
                      color: const Color(0x990B1C30),
                      child: Text(
                        worksiteLabel,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 15),
          if (_selectedTab == 0) _buildDescription() else _buildRequirements(),
        ],
      ),
      bottomNavigationBar: _isStudent
          ? SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                decoration: const BoxDecoration(
                  color: Color(0xFFF8F9FF),
                  border: Border(top: BorderSide(color: Color(0xFFE5EEFF))),
                ),
                child: Row(
                  children: [
                    IconButton.filledTonal(
                      tooltip:
                          _saved ? 'Hapus dari simpanan' : 'Simpan lowongan',
                      onPressed: _savingBookmark ? null : _toggleSaved,
                      icon: _savingBookmark
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(
                              _saved ? Icons.bookmark : Icons.bookmark_border),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _cvFile == null
                          ? FilledButton(
                              onPressed:
                                  _applying ||
                                  _checkingApplication ||
                                  _alreadyApplied
                                      ? null
                                      : _pickCv,
                              child: _checkingApplication
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child:
                                          CircularProgressIndicator(
                                              strokeWidth: 2),
                                    )
                                  : Text(_alreadyApplied
                                      ? 'Sudah melamar'
                                      : 'Lamar Sekarang  →'),
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEFF4FF),
                                      borderRadius:
                                          BorderRadius.circular(10),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                            Icons.picture_as_pdf_rounded,
                                            size: 18,
                                            color: Color(0xFF006398)),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            _cvFile!.name,
                                            maxLines: 1,
                                            overflow:
                                                TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Color(0xFF0B1C30),
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        GestureDetector(
                                          onTap: _applying ? null : _clearCv,
                                          child: const Tooltip(
                                            message: 'Batalkan CV',
                                            child: Padding(
                                              padding: EdgeInsets.all(4),
                                              child: Icon(
                                                Icons.close_rounded,
                                                size: 16,
                                                color: Color(0xFF847560),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                FilledButton(
                                  onPressed: _applying ? null : _submitCv,
                                  child: _applying
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child:
                                              CircularProgressIndicator(
                                                  strokeWidth: 2),
                                        )
                                      : const Text('Kirim Lamaran  →'),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            )
          : null,
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: foreground,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 150,
        child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF4FF),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 29,
              height: 29,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 17, color: const Color(0xFF0B1C30)),
            ),
            const SizedBox(height: 9),
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: Color(0xFF545F73)),
            ),
            const SizedBox(height: 3),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                height: 1.25,
                color: Color(0xFF0B1C30),
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
}

class _DetailTab extends StatelessWidget {
  const _DetailTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Material(
          color: selected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected
                      ? const Color(0xFF0B1C30)
                      : const Color(0xFF545F73),
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ),
        ),
      );
}
