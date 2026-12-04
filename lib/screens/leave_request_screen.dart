import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../api_service.dart';

class LeaveRequestScreen extends StatefulWidget {
  const LeaveRequestScreen({required this.api, super.key});

  final ApiService api;

  @override
  State<LeaveRequestScreen> createState() => _LeaveRequestScreenState();
}

class _LeaveRequestScreenState extends State<LeaveRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  final _remarkController = TextEditingController();
  Map<String, dynamic>? _options;
  DateTime? _startLeave;
  DateTime? _finishLeave;
  DateTime? _startWorking;
  String _category = 'annual';
  String? _documentName;
  Uint8List? _documentBytes;
  String? _error;
  bool _loading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadOptions();
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _remarkController.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      final options = await widget.api.leaveFormOptions();
      if (!mounted) return;
      final allowAnnual = options['leave']?['allow_annual'] == true;
      setState(() {
        _options = options;
        if (!allowAnnual) _category = 'special';
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  Future<void> _pickDate(String field) async {
    final now = DateTime.now();
    final initial = switch (field) {
      'start' => _startLeave ?? now.add(const Duration(days: 7)),
      'finish' => _finishLeave ?? _startLeave ?? now,
      _ => _startWorking ?? _finishLeave?.add(const Duration(days: 1)) ?? now,
    };
    final selected = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: field == 'start' ? now : initial,
      lastDate: DateTime(now.year + 2),
      selectableDayPredicate: (date) => date.weekday != DateTime.sunday,
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (field == 'start') {
        _startLeave = selected;
        if (_finishLeave?.isBefore(selected) ?? false) _finishLeave = null;
      } else if (field == 'finish') {
        _finishLeave = selected;
        if (_startWorking?.isAfter(selected) == false) _startWorking = null;
      } else {
        _startWorking = selected;
      }
    });
  }

  Future<void> _pickDocument() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'pdf'],
    );
    if (result.isEmpty || !mounted) return;
    final file = result.single;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _documentName = file.name;
      _documentBytes = bytes;
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() ||
        _startLeave == null ||
        _finishLeave == null ||
        _startWorking == null) {
      setState(() => _error = 'Lengkapi seluruh tanggal cuti.');
      return;
    }
    if (_startWorking!.isBefore(_finishLeave!) ||
        _startWorking! == _finishLeave!) {
      setState(() => _error = 'Tanggal mulai bekerja harus setelah akhir cuti.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.api.createLeave(
        category: _category,
        startLeave: _startLeave!,
        finishLeave: _finishLeave!,
        startWorking: _startWorking!,
        reason: _reasonController.text.trim(),
        remark: _remarkController.text.trim(),
        documentName: _documentName,
        documentBytes: _documentBytes,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  String _date(DateTime? date) => date == null
      ? 'Pilih tanggal'
      : '${date.day.toString().padLeft(2, '0')}-${date.month.toString().padLeft(2, '0')}-${date.year}';

  @override
  Widget build(BuildContext context) {
    final employee = _options?['employee'] as Map<String, dynamic>?;
    final leave = _options?['leave'] as Map<String, dynamic>?;
    return Scaffold(
      appBar: AppBar(title: const Text('Ajukan Cuti')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _options == null
          ? Center(child: Text(_error!))
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(child: Icon(Icons.person)),
                    title: Text(employee?['name']?.toString() ?? '-'),
                    subtitle: Text(
                      'NIK ${employee?['nik'] ?? '-'} • Sisa ${leave?['outstanding'] ?? '0'} hari',
                    ),
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Jenis cuti'),
                    items: [
                      if (leave?['allow_annual'] == true)
                        const DropdownMenuItem(
                          value: 'annual',
                          child: Text('Cuti Tahunan'),
                        ),
                      const DropdownMenuItem(
                        value: 'special',
                        child: Text('Cuti Khusus'),
                      ),
                    ],
                    onChanged: _submitting
                        ? null
                        : (value) => setState(() => _category = value!),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _submitting ? null : () => _pickDate('start'),
                    icon: const Icon(Icons.calendar_today),
                    label: Text('Mulai cuti: ${_date(_startLeave)}'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _submitting ? null : () => _pickDate('finish'),
                    icon: const Icon(Icons.event),
                    label: Text('Akhir cuti: ${_date(_finishLeave)}'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _submitting ? null : () => _pickDate('working'),
                    icon: const Icon(Icons.work_outline),
                    label: Text('Mulai bekerja: ${_date(_startWorking)}'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _reasonController,
                    decoration: const InputDecoration(labelText: 'Alasan cuti'),
                    maxLines: 2,
                    validator: (value) =>
                        value == null || value.trim().isEmpty ? 'Wajib diisi' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _remarkController,
                    decoration: const InputDecoration(
                      labelText: 'Alamat/telepon selama cuti',
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _submitting ? null : _pickDocument,
                    icon: const Icon(Icons.attach_file),
                    label: Text(_documentName ?? 'Pilih dokumen pendukung'),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _submitting ? null : _submit,
                    icon: _submitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send),
                    label: const Text('Ajukan Cuti'),
                  ),
                ],
              ),
            ),
    );
  }
}
