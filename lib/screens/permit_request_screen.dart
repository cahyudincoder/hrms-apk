import 'package:flutter/material.dart';

import '../api_service.dart';

class PermitRequestScreen extends StatefulWidget {
  const PermitRequestScreen({required this.api, super.key});

  final ApiService api;

  @override
  State<PermitRequestScreen> createState() => _PermitRequestScreenState();
}

class _PermitRequestScreenState extends State<PermitRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _purposeController = TextEditingController();
  final _complaintController = TextEditingController();
  final _treatmentController = TextEditingController();
  Map<String, dynamic>? _options;
  String _category = 'A';
  int? _approverId;
  DateTime? _applyDate;
  DateTime? _start;
  DateTime? _finish;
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
    _purposeController.dispose();
    _complaintController.dispose();
    _treatmentController.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    try {
      final options = await widget.api.permitFormOptions();
      if (!mounted) return;
      final approvers = options['approvers'] as List<dynamic>? ?? const [];
      setState(() {
        _options = options;
        if (approvers.isNotEmpty) {
          _approverId = int.tryParse(approvers.first['id'].toString());
        }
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

  Future<void> _pickDateTime(String field) async {
    final now = DateTime.now();
    final initial = field == 'apply'
        ? _applyDate ?? now
        : field == 'start'
        ? _start ?? _applyDate ?? now
        : _finish ?? _start ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 1),
    );
    if (date == null || !mounted) return;

    if (field == 'apply') {
      setState(() => _applyDate = date);
      return;
    }
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null || !mounted) return;
    final selected = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    setState(() {
      if (field == 'start') {
        _start = selected;
        if (_finish?.isBefore(selected) ?? false) _finish = null;
      } else {
        _finish = selected;
      }
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() ||
        _applyDate == null ||
        _approverId == null) {
      setState(() => _error = 'Lengkapi tanggal dan atasan penyetuju.');
      return;
    }
    final needsStart = _category != 'A';
    final needsFinish = _category == 'C' || _category == 'D';
    if ((needsStart && _start == null) || (needsFinish && _finish == null)) {
      setState(() => _error = 'Lengkapi waktu mulai dan selesai izin.');
      return;
    }
    if (_finish != null && _start != null && !_finish!.isAfter(_start!)) {
      setState(() => _error = 'Waktu selesai harus setelah waktu mulai.');
      return;
    }

    final minutes = _start != null && _finish != null
        ? _finish!.difference(_start!).inMinutes
        : 0;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.api.createPermit(
        category: _category,
        approverId: _approverId!,
        applyDate: _applyDate!,
        start: needsStart ? _start : null,
        finish: needsFinish ? _finish : null,
        minutes: minutes,
        purpose: _purposeController.text.trim(),
        complaint: _complaintController.text.trim(),
        treatmentPlace: _treatmentController.text.trim(),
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

  String _date(DateTime? value) => value == null
      ? 'Pilih tanggal'
      : '${value.day.toString().padLeft(2, '0')}-${value.month.toString().padLeft(2, '0')}-${value.year}';

  String _dateTime(DateTime? value) => value == null
      ? 'Pilih waktu'
      : '${_date(value)} '
            '${value.hour.toString().padLeft(2, '0')}:'
            '${value.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final employee = _options?['employee'] as Map<String, dynamic>?;
    final approvers = _options?['approvers'] as List<dynamic>? ?? const [];
    return Scaffold(
      appBar: AppBar(title: const Text('Ajukan Izin')),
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
                    subtitle: Text('NIK ${employee?['nik'] ?? '-'}'),
                  ),
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    decoration: const InputDecoration(labelText: 'Jenis izin'),
                    items: const [
                      DropdownMenuItem(
                        value: 'A',
                        child: Text('A. Tidak masuk kerja'),
                      ),
                      DropdownMenuItem(
                        value: 'B',
                        child: Text('B. Setengah hari'),
                      ),
                      DropdownMenuItem(
                        value: 'C',
                        child: Text('C. Keluar pabrik'),
                      ),
                      DropdownMenuItem(value: 'D', child: Text('D. Berobat')),
                    ],
                    onChanged: (value) => setState(() => _category = value!),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: _approverId,
                    decoration: const InputDecoration(
                      labelText: 'Atasan penyetuju',
                    ),
                    items: approvers
                        .map(
                          (approver) => DropdownMenuItem<int>(
                            value: int.tryParse(approver['id'].toString()),
                            child: Text(approver['name'].toString()),
                          ),
                        )
                        .toList(),
                    onChanged: (value) => setState(() => _approverId = value),
                    validator: (value) =>
                        value == null ? 'Pilih atasan penyetuju' : null,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () => _pickDateTime('apply'),
                    icon: const Icon(Icons.calendar_today),
                    label: Text('Tanggal izin: ${_date(_applyDate)}'),
                  ),
                  if (_category != 'A')
                    OutlinedButton.icon(
                      onPressed: () => _pickDateTime('start'),
                      icon: const Icon(Icons.schedule),
                      label: Text('Mulai: ${_dateTime(_start)}'),
                    ),
                  if (_category == 'C' || _category == 'D')
                    OutlinedButton.icon(
                      onPressed: () => _pickDateTime('finish'),
                      icon: const Icon(Icons.schedule_send),
                      label: Text('Selesai: ${_dateTime(_finish)}'),
                    ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _purposeController,
                    decoration: const InputDecoration(labelText: 'Keperluan'),
                    maxLines: 3,
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Wajib diisi'
                        : null,
                  ),
                  if (_category == 'D') ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _complaintController,
                      decoration: const InputDecoration(labelText: 'Keluhan'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _treatmentController,
                      decoration: const InputDecoration(
                        labelText: 'Berobat ke',
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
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
                    label: const Text('Ajukan Izin'),
                  ),
                ],
              ),
            ),
    );
  }
}
