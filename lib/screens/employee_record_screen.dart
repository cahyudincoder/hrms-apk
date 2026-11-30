import 'package:flutter/material.dart';

import '../api_service.dart';
import '../models/employee_record.dart';

class EmployeeRecordScreen extends StatefulWidget {
  const EmployeeRecordScreen({
    required this.title,
    required this.icon,
    required this.emptyMessage,
    required this.loadRecords,
    required this.titleKey,
    required this.subtitleKeys,
    required this.statusKey,
    required this.fields,
    this.statusLabels = const {},
    this.subtitleSeparator = ' - ',
    super.key,
  });

  final String title;
  final IconData icon;
  final String emptyMessage;
  final Future<EmployeeRecordCollection> Function() loadRecords;
  final String titleKey;
  final List<String> subtitleKeys;
  final String? statusKey;
  final List<EmployeeRecordField> fields;
  final Map<String, String> statusLabels;
  final String subtitleSeparator;

  @override
  State<EmployeeRecordScreen> createState() => _EmployeeRecordScreenState();
}

class _EmployeeRecordScreenState extends State<EmployeeRecordScreen> {
  EmployeeRecordCollection? _collection;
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
      final collection = await widget.loadRecords();
      if (!mounted) return;
      setState(() => _collection = collection);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _value(Map<String, dynamic> record, String key) {
    final value = record[key];
    if (value == null || value.toString().trim().isEmpty) return '-';
    return value.toString();
  }

  String _fieldValue(Map<String, dynamic> record, EmployeeRecordField field) {
    final raw = _value(record, field.key);
    if (raw == '-') return raw;

    return switch (field.type) {
      EmployeeRecordFieldType.date => _formatDate(raw),
      EmployeeRecordFieldType.percentage => _formatPercentage(raw),
      EmployeeRecordFieldType.duration => _formatDuration(raw),
      EmployeeRecordFieldType.number => raw,
      EmployeeRecordFieldType.text => raw,
    };
  }

  String _formatDate(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day-$month-${date.year}';
  }

  String _formatPercentage(String value) {
    final number = double.tryParse(value);
    if (number == null) return value;
    return '${number.toStringAsFixed(number == number.roundToDouble() ? 0 : 2)}%';
  }

  String _formatDuration(String value) {
    final minutes = num.tryParse(value);
    if (minutes == null) return value;
    final total = minutes.toInt();
    final hour = total ~/ 60;
    final minute = total % 60;
    return hour == 0 ? '$minute menit' : '$hour jam $minute menit';
  }

  String _statusLabel(String? value) {
    if (value == null || value == '-' || value.isEmpty) return '';
    final normalized = value.trim().toLowerCase();
    return widget.statusLabels[normalized] ??
        switch (normalized) {
          '0' => 'Menunggu',
          '1' => 'Disetujui / Aktif',
          '2' => 'Ditolak',
          '3' => 'Dibatalkan',
          _ => value,
        };
  }

  @override
  Widget build(BuildContext context) {
    final records = _collection?.records ?? const <Map<String, dynamic>>[];

    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_error != null)
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ),
            if (_loading && _collection == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              if (_collection != null)
                ListTile(
                  leading: CircleAvatar(child: Icon(widget.icon)),
                  title: Text(
                    _collection!.employeeName.isEmpty
                        ? 'Data karyawan'
                        : _collection!.employeeName,
                  ),
                  subtitle: Text('NIK ${_collection!.nik}'),
                  trailing: Text('${records.length} data'),
                ),
              if (records.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(child: Text(widget.emptyMessage)),
                  ),
                ),
              ...records.map((record) {
                final status = _statusLabel(
                  widget.statusKey == null
                      ? null
                      : _value(record, widget.statusKey!),
                );
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _value(record, widget.titleKey),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    widget.subtitleKeys
                                        .map((key) => _value(record, key))
                                        .where((value) => value != '-')
                                        .join(widget.subtitleSeparator),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                            if (status.isNotEmpty)
                              Chip(
                                visualDensity: VisualDensity.compact,
                                label: Text(status),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ...widget.fields.map(
                          (field) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    field.label,
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .outline,
                                        ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    _fieldValue(record, field),
                                    textAlign: TextAlign.end,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }
}
