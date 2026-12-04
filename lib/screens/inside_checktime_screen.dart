import 'package:flutter/material.dart';

import '../api_service.dart';
import '../models/inside_checktime_record.dart';

class InsideChecktimeScreen extends StatefulWidget {
  const InsideChecktimeScreen({required this.api, super.key});

  final ApiService api;

  @override
  State<InsideChecktimeScreen> createState() => _InsideChecktimeScreenState();
}

class _InsideChecktimeScreenState extends State<InsideChecktimeScreen> {
  late DateTime _startDate;
  late DateTime _endDate;
  DateTime? _appliedStartDate;
  DateTime? _appliedEndDate;
  InsideChecktimeCollection? _checktime;
  String? _error;
  bool _loading = false;

  DateTime get _today => _dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    _endDate = _today;
    _startDate = _endDate.subtract(const Duration(days: 7));
    _load();
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await widget.api.insideChecktime(
        startDate: _appliedStartDate,
        endDate: _appliedEndDate,
      );
      if (!mounted) return;
      setState(() => _checktime = result);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickStartDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(2000),
      lastDate: _today,
      helpText: 'Pilih tanggal mulai',
    );
    if (selected == null || !mounted) return;

    final start = _dateOnly(selected);
    var end = _endDate;
    final maxEnd = start.add(const Duration(days: 30));
    if (end.isBefore(start)) {
      end = start;
    } else if (end.isAfter(maxEnd)) {
      end = maxEnd;
    }

    setState(() {
      _startDate = start;
      _endDate = end;
    });
  }

  Future<void> _pickEndDate() async {
    final maxEnd = _startDate.add(const Duration(days: 30));
    final lastDate = maxEnd.isAfter(_today) ? _today : maxEnd;
    final initialDate = _endDate.isAfter(lastDate) ? lastDate : _endDate;
    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: _startDate,
      lastDate: lastDate,
      helpText: 'Pilih tanggal akhir',
    );
    if (selected == null || !mounted) return;
    setState(() => _endDate = _dateOnly(selected));
  }

  Future<void> _applyFilter() async {
    if (_endDate.isBefore(_startDate) ||
        _endDate.difference(_startDate).inDays > 30) {
      setState(() => _error = 'Rentang tanggal maksimal 31 hari.');
      return;
    }

    setState(() {
      _appliedStartDate = _startDate;
      _appliedEndDate = _endDate;
    });
    await _load();
  }

  Future<void> _resetFilter() async {
    final today = _today;
    setState(() {
      _endDate = today;
      _startDate = today.subtract(const Duration(days: 7));
      _appliedStartDate = null;
      _appliedEndDate = null;
    });
    await _load();
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day-$month-${date.year}';
  }

  String _formatDateTime(DateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    final second = date.second.toString().padLeft(2, '0');
    return '${_formatDate(date)} $hour:$minute:$second';
  }

  @override
  Widget build(BuildContext context) {
    final records = _checktime?.records ?? const <InsideChecktimeRecord>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Inside Checktime')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Filter tanggal',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    const Text('Rentang maksimal 31 hari.'),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _loading ? null : _pickStartDate,
                            icon: const Icon(Icons.calendar_today_outlined),
                            label: Text('Dari\n${_formatDate(_startDate)}'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _loading ? null : _pickEndDate,
                            icon: const Icon(Icons.event_outlined),
                            label: Text('Sampai\n${_formatDate(_endDate)}'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: _loading ? null : _applyFilter,
                            child: const Text('Terapkan'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: _loading ? null : _resetFilter,
                          child: const Text('1 minggu terakhir'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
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
            ],
            if (_checktime != null) ...[
              const SizedBox(height: 8),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                title: Text(_checktime!.employeeName ?? 'Data karyawan'),
                subtitle: Text('Badge ${_checktime!.badgeNumber ?? '-'}'),
                trailing: Text('${records.length} catatan'),
              ),
              if (records.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Center(
                      child: Text('Tidak ada catatan Inside Checktime.'),
                    ),
                  ),
                ),
              ...records.map(
                (record) => Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.fingerprint)),
                    title: Text(_formatDateTime(record.checktime)),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tipe: ${record.checktype ?? '-'}'),
                        if (record.name?.isNotEmpty == true) Text(record.name!),
                        if (record.workCode?.isNotEmpty == true)
                          Text('WorkCode: ${record.workCode}'),
                        if (record.sensorId?.isNotEmpty == true)
                          Text('Sensor: ${record.sensorId}'),
                      ],
                    ),
                    isThreeLine:
                        record.workCode?.isNotEmpty == true ||
                        record.sensorId?.isNotEmpty == true,
                  ),
                ),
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
