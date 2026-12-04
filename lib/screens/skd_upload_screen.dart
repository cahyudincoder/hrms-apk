import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api_service.dart';
import '../models/skd.dart';
import '../utils/skd_date.dart';
import 'skd_capture_screen.dart';

class SkdUploadScreen extends StatefulWidget {
  const SkdUploadScreen({required this.api, super.key});

  final ApiService api;

  @override
  State<SkdUploadScreen> createState() => _SkdUploadScreenState();
}

class _SkdUploadScreenState extends State<SkdUploadScreen> {
  final _otherDiagnosisController = TextEditingController();
  SkdOptions? _options;
  DateTime? _startDate;
  DateTime? _finishDate;
  String? _selectedDiagnosis;
  Uint8List? _photoBytes;
  String? _error;
  String? _message;
  bool _loading = false;

  bool get _isOtherDiagnosis => _selectedDiagnosis == 'OTHER';
  static const _maxPhotoBytes = 600 * 1024;

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  @override
  void dispose() {
    _otherDiagnosisController.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final options = await widget.api.skdOptions();
      if (!mounted) return;
      setState(() => _options = options);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initialDate = isStart
        ? _startDate ?? DateTime.now()
        : _finishDate ?? _startDate ?? DateTime.now();
    final firstDate = isStart ? DateTime(2000) : _startDate ?? DateTime(2000);
    final lastDate = DateTime(2100);
    final selectableInitialDate = skdDatePickerInitialDate(
      initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    final selected = await showDatePicker(
      context: context,
      initialDate: selectableInitialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      selectableDayPredicate: (date) => date.weekday != DateTime.sunday,
      helpText: isStart ? 'Pilih tanggal mulai' : 'Pilih tanggal akhir',
    );
    if (selected == null || !mounted) return;

    final date = DateTime(selected.year, selected.month, selected.day);
    setState(() {
      if (isStart) {
        _startDate = date;
        if (_finishDate != null && _finishDate!.isBefore(date)) {
          _finishDate = null;
        }
      } else {
        _finishDate = date;
      }
    });
  }

  Future<void> _takePhoto() async {
    setState(() {
      _error = null;
      _message = null;
    });

    final photo = await Navigator.of(context).push<Uint8List>(
      MaterialPageRoute<Uint8List>(builder: (_) => const SkdCaptureScreen()),
    );
    if (!mounted || photo == null) return;
    setState(() => _photoBytes = photo);
  }

  Future<void> _deleteSkd(SkdRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus SKD?'),
        content: const Text(
          'Data SKD dan dokumen yang diunggah akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _loading = true;
      _error = null;
      _message = null;
    });
    try {
      await widget.api.deleteSkd(record.id);
      if (!mounted) return;
      setState(() => _message = 'Data SKD berhasil dihapus.');
      await _loadOptions();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _previewSkdPhoto(SkdRecord record) async {
    final photo = widget.api.skdPhoto(record.id);
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(child: Text('Foto SKD')),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Flexible(
                child: FutureBuilder<Uint8List>(
                  future: photo,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          snapshot.error is ApiException
                              ? snapshot.error.toString()
                              : 'Foto SKD gagal dimuat.',
                          textAlign: TextAlign.center,
                        ),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.all(32),
                        child: CircularProgressIndicator(),
                      );
                    }
                    return InteractiveViewer(
                      child: Image.memory(
                        snapshot.data!,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) =>
                            const Text('Foto SKD tidak dapat ditampilkan.'),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _diagnosisValue() {
    if (_options?.diagnoses.isEmpty == true) {
      final value = _otherDiagnosisController.text.trim();
      return value.isEmpty ? null : value;
    }
    if (_isOtherDiagnosis) {
      final value = _otherDiagnosisController.text.trim();
      return value.isEmpty ? null : value;
    }
    final selected = _selectedDiagnosis?.trim();
    return selected == null || selected.isEmpty ? null : selected;
  }

  Future<void> _submit() async {
    final start = _startDate;
    final finish = _finishDate;
    final photo = _photoBytes;
    final diagnosis = _diagnosisValue();
    if (start == null || finish == null) {
      setState(() => _error = 'Pilih tanggal mulai dan tanggal akhir.');
      return;
    }
    if (finish.isBefore(start)) {
      setState(
        () => _error = 'Tanggal akhir tidak boleh sebelum tanggal mulai.',
      );
      return;
    }
    if (diagnosis == null) {
      setState(() => _error = 'Diagnosa harus diisi.');
      return;
    }
    if (photo == null) {
      setState(() => _error = 'Ambil foto dokumen SKD terlebih dahulu.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _message = null;
    });

    try {
      final result = await widget.api.uploadSkd(
        startDate: start,
        finishDate: finish,
        diagnosis: diagnosis,
        fileName: 'skd.jpg',
        fileBytes: photo,
      );
      if (!mounted) return;
      setState(() {
        _message = result.message;
        _startDate = null;
        _finishDate = null;
        _selectedDiagnosis = null;
        _otherDiagnosisController.clear();
        _photoBytes = null;
      });
      await _loadOptions();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Pilih tanggal';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day-$month-${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final options = _options;
    return Scaffold(
      appBar: AppBar(title: const Text('Upload SKD')),
      body: RefreshIndicator(
        onRefresh: _loadOptions,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_error != null) ...[
              _MessageCard(message: _error!, isError: true),
              const SizedBox(height: 12),
            ],
            if (_message != null) ...[
              _MessageCard(message: _message!),
              const SizedBox(height: 12),
            ],
            if (options != null) ...[
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.badge_outlined),
                  ),
                  title: Text(options.employeeName),
                  subtitle: Text(
                    'NIK ${options.nik}'
                    '${options.department?.isNotEmpty == true ? ' • ${options.department}' : ''}',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Periode sakit',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _loading
                                  ? null
                                  : () => _pickDate(isStart: true),
                              icon: const Icon(Icons.calendar_today_outlined),
                              label: Text('Mulai\n${_formatDate(_startDate)}'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _loading
                                  ? null
                                  : () => _pickDate(isStart: false),
                              icon: const Icon(Icons.event_outlined),
                              label: Text('Akhir\n${_formatDate(_finishDate)}'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (options.diagnoses.isNotEmpty)
                        DropdownButtonFormField<String>(
                          initialValue: _selectedDiagnosis,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Diagnosa',
                          ),
                          items: options.diagnoses
                              .map(
                                (diagnosis) => DropdownMenuItem(
                                  value: diagnosis,
                                  child: Text(diagnosis),
                                ),
                              )
                              .toList(),
                          onChanged: _loading
                              ? null
                              : (value) => setState(() {
                                  _selectedDiagnosis = value;
                                  _otherDiagnosisController.clear();
                                }),
                        ),
                      if (options.diagnoses.isEmpty || _isOtherDiagnosis) ...[
                        if (options.diagnoses.isNotEmpty)
                          const SizedBox(height: 12),
                        TextField(
                          controller: _otherDiagnosisController,
                          enabled: !_loading,
                          maxLength: 255,
                          decoration: const InputDecoration(
                            labelText: 'Diagnosa',
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _loading ? null : _takePhoto,
                        icon: const Icon(Icons.camera_alt_outlined),
                        label: Text(
                          _photoBytes == null
                              ? 'Foto dokumen SKD'
                              : 'Ambil ulang foto (${(_photoBytes!.lengthInBytes / 1024).ceil()} KB)',
                        ),
                      ),
                      if (_photoBytes != null) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            _photoBytes!,
                            height: 240,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        'Foto akan dikompres otomatis hingga maksimal '
                        '${(_maxPhotoBytes / 1024).round()} KB. '
                        'Dokumen SKD asli tetap harus diserahkan ke HR.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _loading ? null : _submit,
                        icon: _loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.upload_file),
                        label: const Text('Kirim SKD'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _SkdHistoryCard(
                records: options.records,
                loading: _loading,
                onPreview: _previewSkdPhoto,
                onDelete: _deleteSkd,
              ),
            ] else if (_loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }
}

class _SkdHistoryCard extends StatelessWidget {
  const _SkdHistoryCard({
    required this.records,
    required this.loading,
    required this.onPreview,
    required this.onDelete,
  });

  final List<SkdRecord> records;
  final bool loading;
  final ValueChanged<SkdRecord> onPreview;
  final ValueChanged<SkdRecord> onDelete;

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day-$month-${date.year}';
  }

  String _statusLabel(int status) {
    return switch (status) {
      0 => 'Menunggu',
      1 => 'Disetujui',
      2 => 'Ditolak',
      _ => 'Status $status',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Riwayat SKD Anda',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (records.isEmpty)
              const Text('Belum ada data SKD yang tersimpan.')
            else
              ...records.map((record) {
                final dateRange = record.finishDate == null
                    ? _formatDate(record.startDate)
                    : '${_formatDate(record.startDate)} - ${_formatDate(record.finishDate!)}';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(dateRange),
                  subtitle: Text(
                    record.diagnosis.isEmpty ? '-' : record.diagnosis,
                  ),
                  trailing: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    children: [
                      if (record.hasPhoto)
                        IconButton(
                          tooltip: 'Lihat foto SKD',
                          onPressed: () => onPreview(record),
                          icon: const Icon(Icons.image_outlined),
                        ),
                      Chip(label: Text(_statusLabel(record.status))),
                      if (record.canDelete)
                        IconButton(
                          tooltip: 'Hapus SKD',
                          onPressed: loading ? null : () => onDelete(record),
                          icon: const Icon(Icons.delete_outline),
                          color: Theme.of(context).colorScheme.error,
                        ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      color: isError
          ? colorScheme.errorContainer
          : colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          message,
          style: TextStyle(
            color: isError
                ? colorScheme.onErrorContainer
                : colorScheme.onPrimaryContainer,
          ),
        ),
      ),
    );
  }
}
