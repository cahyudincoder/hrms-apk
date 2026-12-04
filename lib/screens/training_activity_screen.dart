import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api_service.dart';
import '../models/training.dart';
import '../utils/device_file_saver.dart';

class TrainingActivityScreen extends StatefulWidget {
  const TrainingActivityScreen({required this.api, super.key});

  final ApiService api;

  @override
  State<TrainingActivityScreen> createState() => _TrainingActivityScreenState();
}

class _TrainingActivityScreenState extends State<TrainingActivityScreen> {
  List<TrainingInvitation>? _records;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final records = await widget.api.trainingInvitations();
      if (!mounted) return;
      setState(() => _records = records);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _open(TrainingInvitation invitation) async {
    setState(() => _loading = true);
    try {
      await widget.api.startTraining(invitation.id);
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TrainingDetailScreen(
            api: widget.api,
            invitationId: invitation.id,
          ),
        ),
      );
      if (mounted) await _load();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _downloadQr(TrainingInvitation invitation) async {
    final id = invitation.eventAttendanceId;
    if (id == null) return;
    final bytes = await widget.api.trainingFile('training/attendance/$id/qr');
    if (!mounted) return;
    await _saveFile(
      context,
      bytes: bytes,
      name: 'training_qr_$id',
      extension: 'pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final records = _records ?? const <TrainingInvitation>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Training Activity')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_error != null) _ErrorCard(message: _error!),
            if (_loading && _records == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (records.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: Text('Belum ada undangan training.')),
                ),
              )
            else
              ...records.map(
                (record) => Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                record.name,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                            ),
                            if (record.eventAttendanceId != null)
                              IconButton(
                                tooltip: 'Unduh QR',
                                onPressed: _loading
                                    ? null
                                    : () =>
                                          _withError(() => _downloadQr(record)),
                                icon: const Icon(Icons.qr_code_2),
                              ),
                          ],
                        ),
                        if (record.category != null) Text(record.category!),
                        const SizedBox(height: 8),
                        _InfoRow(
                          icon: Icons.event,
                          text: _formatDate(record.date),
                        ),
                        if (record.start != null && record.finish != null)
                          _InfoRow(
                            icon: Icons.schedule,
                            text:
                                '${_formatTime(record.start)} - ${_formatTime(record.finish)}',
                          ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: [
                            Chip(
                              label: Text(
                                record.attended ? 'Hadir' : 'Belum hadir',
                              ),
                            ),
                            if (record.passed)
                              const Chip(label: Text('Lulus'))
                            else if (record.postTest != null)
                              const Chip(label: Text('Tidak lulus')),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.icon(
                            onPressed: _loading ? null : () => _open(record),
                            icon: const Icon(Icons.school_outlined),
                            label: Text(
                              record.testId == null
                                  ? 'Buka Training'
                                  : 'Buka Detail',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _withError(Future<void> Function() action) async {
    try {
      await action();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }
}

class TrainingDetailScreen extends StatefulWidget {
  const TrainingDetailScreen({
    required this.api,
    required this.invitationId,
    super.key,
  });

  final ApiService api;
  final int invitationId;

  @override
  State<TrainingDetailScreen> createState() => _TrainingDetailScreenState();
}

class _TrainingDetailScreenState extends State<TrainingDetailScreen> {
  TrainingDetail? _detail;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final detail = await widget.api.trainingDetail(widget.invitationId);
      if (!mounted) return;
      setState(() => _detail = detail);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _runTest(String type) async {
    final detail = _detail;
    if (detail == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TrainingTestScreen(
          api: widget.api,
          participantId: detail.participantId,
          type: type,
        ),
      ),
    );
    await _load();
  }

  Future<void> _openDocument(Map<String, dynamic> document) async {
    final link = document['related_link']?.toString();
    if (link != null && link.trim().isNotEmpty) {
      final uri = Uri.tryParse(link);
      if (uri == null ||
          !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw const ApiException('Link materi tidak dapat dibuka.');
      }
      return;
    }
    final id = int.tryParse(document['id']?.toString() ?? '');
    if (id == null) throw const ApiException('Dokumen training tidak valid.');
    final fileName = document['file_name']?.toString() ?? 'materi';
    await _downloadTrainingFile(
      context,
      widget.api,
      path: 'training/documents/$id',
      originalName: fileName,
    );
  }

  Future<void> _uploadAssignment(Map<String, dynamic> assignment) async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return;
    final file = files.single;
    final size = await file.length();
    if (size != null && size > 10 * 1024 * 1024) {
      throw const ApiException('Ukuran file assignment maksimal 10 MB.');
    }
    final bytes = await file.readAsBytes();
    await widget.api.submitTrainingAssignment(
      assignmentId: int.parse(assignment['id'].toString()),
      fileName: file.name,
      fileBytes: bytes,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Assignment berhasil dikirim.')),
    );
    await _load();
  }

  Future<void> _downloadCertificate() async {
    final detail = _detail;
    if (detail == null) return;
    final bytes = await widget.api.trainingFile(
      'training/participants/${detail.participantId}/certificate',
    );
    if (!mounted) return;
    await _saveFile(
      context,
      bytes: bytes,
      name: 'certificate_training_${detail.participantId}',
      extension: 'pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    return Scaffold(
      appBar: AppBar(title: Text(detail?.name ?? 'Training Detail')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_error != null) _ErrorCard(message: _error!),
            if (_busy && detail == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (detail != null) ...[
              _TrainingSummary(detail: detail),
              const SizedBox(height: 12),
              _SectionCard(
                title: 'Materi',
                icon: Icons.folder_open,
                child: Column(
                  children: [
                    if (!detail.materialsUnlocked)
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'Selesaikan Pre Test untuk membuka materi.',
                        ),
                      ),
                    ...detail.documents.map(
                      (document) => ListTile(
                        enabled: detail.materialsUnlocked,
                        leading: const Icon(Icons.description_outlined),
                        title: Text(
                          document['document_name']?.toString() ??
                              document['file_name']?.toString() ??
                              'Materi',
                        ),
                        subtitle: Text(
                          document['file_name']?.toString() ?? 'Link',
                        ),
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () => _guard(_openDocument(document)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _SectionCard(
                title: 'Evaluation',
                icon: Icons.quiz_outlined,
                child: Column(
                  children: [
                    _ScoreRow(label: 'Pre Test', score: detail.preTest),
                    _ScoreRow(label: 'Post Test', score: detail.postTest),
                    _ScoreRow(
                      label: 'Nilai minimum',
                      score: _number(detail.participant['passing_grade']),
                    ),
                    ListTile(
                      title: Text(detail.passed ? 'Lulus' : _result(detail)),
                      trailing: detail.passed
                          ? Icon(
                              Icons.verified,
                              color: Theme.of(context).colorScheme.primary,
                            )
                          : null,
                    ),
                    if (detail.test != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonal(
                                onPressed: _busy || detail.preTest != null
                                    ? null
                                    : () => _runTest('pre'),
                                child: const Text('Pre Test'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton(
                                onPressed:
                                    _busy ||
                                        detail.preTest == null ||
                                        detail.passed
                                    ? null
                                    : () => _runTest('post'),
                                child: const Text('Post Test'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (detail.passed)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: OutlinedButton.icon(
                          onPressed: () => _guard(_downloadCertificate()),
                          icon: const Icon(Icons.workspace_premium),
                          label: const Text('Unduh Sertifikat'),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _SectionCard(
                title: 'Assignment',
                icon: Icons.assignment_outlined,
                child: Column(
                  children: detail.assignments.isEmpty
                      ? const [
                          Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('Belum ada assignment.'),
                          ),
                        ]
                      : detail.assignments.map((assignment) {
                          final submitted =
                              assignment['assignment_status']?.toString() ==
                              '1';
                          final hasFile =
                              assignment['assignment_file'] != null &&
                              assignment['assignment_file']
                                  .toString()
                                  .isNotEmpty;
                          return ListTile(
                            title: Text(
                              assignment['assignment']?.toString() ??
                                  'Assignment',
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Batas: ${_formatDate(assignment['duedate']?.toString())}',
                                ),
                                Text(
                                  submitted ? 'Sudah dikirim' : 'Belum dikirim',
                                ),
                              ],
                            ),
                            trailing: Wrap(
                              children: [
                                if (hasFile)
                                  IconButton(
                                    tooltip: 'Unduh lampiran',
                                    onPressed: () => _guard(
                                      _downloadTrainingFile(
                                        context,
                                        widget.api,
                                        path:
                                            'training/assignments/${assignment['id']}/file',
                                        originalName:
                                            assignment['assignment_file']
                                                ?.toString() ??
                                            'assignment.pdf',
                                      ),
                                    ),
                                    icon: const Icon(Icons.download),
                                  ),
                                IconButton(
                                  tooltip: 'Upload jawaban',
                                  onPressed: () =>
                                      _guard(_uploadAssignment(assignment)),
                                  icon: Icon(
                                    submitted ? Icons.update : Icons.upload,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _guard(Future<void> action) async {
    setState(() => _busy = true);
    try {
      await action;
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _result(TrainingDetail detail) =>
      detail.postTest == null ? 'Belum dinilai' : 'Tidak lulus';
}

class TrainingTestScreen extends StatefulWidget {
  const TrainingTestScreen({
    required this.api,
    required this.participantId,
    required this.type,
    super.key,
  });

  final ApiService api;
  final int participantId;
  final String type;

  @override
  State<TrainingTestScreen> createState() => _TrainingTestScreenState();
}

class _TrainingTestScreenState extends State<TrainingTestScreen> {
  TrainingTest? _test;
  final Map<int, String> _answers = {};
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final test = await widget.api.trainingTest(
        widget.participantId,
        widget.type,
      );
      for (final question in test.questions) {
        if (question.currentAnswer != null) {
          _answers[question.id] = question.currentAnswer!;
        }
      }
      if (!mounted) return;
      setState(() => _test = test);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    final test = _test;
    if (test == null) return;
    if (_answers.length != test.questions.length) {
      setState(() => _error = 'Jawab semua pertanyaan sebelum mengirim.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await widget.api.submitTrainingTest(
        participantId: widget.participantId,
        type: widget.type,
        answers: _answers,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Hasil test'),
          content: Text(
            widget.type == 'pre'
                ? 'Nilai Pre Test: ${result['free_test']}'
                : 'Nilai Post Test: ${result['post_test']}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final test = _test;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.type == 'pre' ? 'Pre Test' : 'Post Test'),
      ),
      bottomNavigationBar: test == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Kirim Jawaban'),
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null) _ErrorCard(message: _error!),
          if (test == null && _busy)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (test != null) ...[
            Card(
              child: ListTile(
                title: Text(test.name),
                subtitle: Text(
                  'Nilai minimum: ${test.passingGrade ?? '-'}%'
                  '${test.minutes == null ? '' : ' • ${test.minutes} menit'}',
                ),
              ),
            ),
            ...test.questions.map(
              (question) => Card(
                margin: const EdgeInsets.only(top: 10),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${question.index}. ${question.question}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      RadioGroup<String>(
                        groupValue: _answers[question.id],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _answers[question.id] = value);
                          }
                        },
                        child: Column(
                          children:
                              {
                                    'A': question.optionA,
                                    'B': question.optionB,
                                    'C': question.optionC,
                                    'D': question.optionD,
                                  }.entries
                                  .map(
                                    (option) => RadioListTile<String>(
                                      title: Text(
                                        '${option.key}. ${option.value}',
                                      ),
                                      value: option.key,
                                    ),
                                  )
                                  .toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrainingSummary extends StatelessWidget {
  const _TrainingSummary({required this.detail});

  final TrainingDetail detail;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              detail.name,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _InfoRow(
              icon: Icons.category_outlined,
              text: detail.training['skill_type']?.toString() ?? '-',
            ),
            _InfoRow(
              icon: Icons.event,
              text: _formatDate(detail.training['tanggal']?.toString()),
            ),
            _InfoRow(
              icon: Icons.person_outline,
              text:
                  detail.training['nara_sumber']?.toString().isNotEmpty == true
                  ? detail.training['nara_sumber'].toString()
                  : 'Virtual',
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            leading: Icon(icon),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const Divider(height: 1),
          child,
        ],
      ),
    );
  }
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow({required this.label, required this.score});

  final String label;
  final num? score;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      title: Text(label),
      trailing: Text(score == null ? '-' : '$score%'),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          message,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onErrorContainer,
          ),
        ),
      ),
    );
  }
}

Future<void> _downloadTrainingFile(
  BuildContext context,
  ApiService api, {
  required String path,
  required String originalName,
}) async {
  final bytes = await api.trainingFile(path);
  if (!context.mounted) return;
  final dot = originalName.lastIndexOf('.');
  final extension = dot >= 0 ? originalName.substring(dot + 1) : 'bin';
  final name = dot >= 0 ? originalName.substring(0, dot) : originalName;
  await _saveFile(context, bytes: bytes, name: name, extension: extension);
}

Future<void> _saveFile(
  BuildContext context, {
  required Uint8List bytes,
  required String name,
  required String extension,
}) async {
  final safeName = name.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  await saveDeviceFile(
    name: safeName,
    bytes: bytes,
    fileExtension: extension,
    mimeType: _mimeFor(extension),
    subfolder: 'HRMS',
  );
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$safeName.$extension disimpan.')));
  }
}

MimeType _mimeFor(String extension) {
  return switch (extension.toLowerCase()) {
    'pdf' => MimeType.pdf,
    'jpg' || 'jpeg' => MimeType.jpeg,
    'png' => MimeType.png,
    'gif' => MimeType.gif,
    'bmp' => MimeType.bmp,
    'mp4' => MimeType.mp4Object,
    'doc' || 'docx' => MimeType.microsoftWord,
    'xls' || 'xlsx' => MimeType.microsoftExcel,
    'ppt' || 'pptx' => MimeType.microsoftPresentation,
    'txt' => MimeType.text,
    _ => MimeType.other,
  };
}

num? _number(Object? value) => num.tryParse(value?.toString() ?? '');

String _formatDate(String? value) {
  if (value == null || value.isEmpty) return '-';
  final date = DateTime.tryParse(value);
  if (date == null) return value;
  return '${date.day.toString().padLeft(2, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-${date.year}';
}

String? _formatTime(String? value) {
  if (value == null || value.isEmpty) return value;
  final match = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(value);
  return match == null
      ? value
      : '${match.group(1)!.padLeft(2, '0')}:${match.group(2)}';
}
