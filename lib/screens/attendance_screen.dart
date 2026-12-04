import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../api_service.dart';
import '../models/attendance_record.dart';
import 'selfie_capture_screen.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({required this.api, super.key});

  final ApiService api;

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  static const _workStatuses = {
    'TL': 'TL (Tugas Luar) / Vendor Stay',
    'DRIVER': 'Driver',
    'WFO': 'WFO (Actual at SAI)',
    'WFH': 'WFH (Real at Home)',
  };

  AttendanceSummary? _summary;
  String? _selfie;
  String _workStatus = 'TL';
  String? _error;
  String? _message;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final summary = await widget.api.attendance();
      if (!mounted) return;
      setState(() => _summary = summary);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _takeSelfie() async {
    setState(() {
      _error = null;
      _message = null;
    });

    final selfie = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const SelfieCaptureScreen()),
    );
    if (!mounted || selfie == null) return;
    setState(() => _selfie = selfie);
  }

  Future<Position?> _getPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      setState(
        () => _error = 'Aktifkan lokasi/GPS ponsel untuk melakukan absensi.',
      );
      return null;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      setState(
        () => _error = 'Izin lokasi wajib diberikan untuk melakukan absensi.',
      );
      return null;
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
  }

  Future<void> _submit() async {
    final photo = _selfie;
    if (photo == null) {
      setState(() => _error = 'Ambil foto selfie sebelum mengirim absensi.');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _message = null;
    });

    try {
      final position = await _getPosition();
      if (!mounted || position == null) return;

      await widget.api.submitAttendance(
        statusKerja: _workStatus,
        latitude: position.latitude,
        longitude: position.longitude,
        photo: photo,
      );
      if (!mounted) return;
      setState(() {
        _selfie = null;
        _message = 'Absensi berhasil dikirim.';
      });
      await _refresh();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } on TimeoutException {
      if (!mounted) return;
      setState(
        () => _error = 'Lokasi belum didapat. Coba lagi di area terbuka.',
      );
    } on LocationServiceDisabledException {
      if (!mounted) return;
      setState(() => _error = 'Aktifkan lokasi/GPS ponsel untuk absensi.');
    } on PermissionDeniedException {
      if (!mounted) return;
      setState(() => _error = 'Izin lokasi wajib untuk melakukan absensi.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final actionLabel = _summary == null
        ? 'Absensi'
        : _summary!.nextAction == 'checkout'
        ? 'Check-out'
        : 'Check-in';

    return Scaffold(
      appBar: AppBar(title: const Text('Outside Checktime')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_error != null) ...[
              _MessageCard(message: _error!, isError: true),
              if (_summary == null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _loading ? null : _refresh,
                    child: const Text('Muat ulang status absensi'),
                  ),
                ),
              const SizedBox(height: 12),
            ],
            if (_message != null) ...[
              _MessageCard(message: _message!),
              const SizedBox(height: 12),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      actionLabel,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _workStatus,
                      decoration: const InputDecoration(
                        labelText: 'Status kerja',
                      ),
                      items: _workStatuses.entries
                          .map(
                            (entry) => DropdownMenuItem(
                              value: entry.key,
                              child: Text(entry.value),
                            ),
                          )
                          .toList(),
                      onChanged: _loading
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _workStatus = value);
                              }
                            },
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _loading ? null : _takeSelfie,
                      icon: const Icon(Icons.camera_alt_outlined),
                      label: Text(
                        _selfie == null ? 'Ambil selfie' : 'Ambil ulang selfie',
                      ),
                    ),
                    if (_selfie != null) ...[
                      const SizedBox(height: 12),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: 300,
                            maxHeight: 300,
                          ),
                          child: Image.memory(
                            base64Decode(_selfie!.split(',').last),
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    const Text('Lokasi GPS wajib aktif saat mengirim absensi.'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _loading ? null : _submit,
                      icon: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.check_circle_outline),
                      label: Text(
                        actionLabel == 'Absensi'
                            ? 'Kirim absensi'
                            : 'Kirim $actionLabel',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Riwayat absensi',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            if (_summary == null && _loading)
              const Center(child: CircularProgressIndicator())
            else if (_summary?.records.isEmpty ?? true)
              const Card(
                child: ListTile(title: Text('Belum ada riwayat absensi.')),
              )
            else
              ..._summary!.records.map(_recordTile),
          ],
        ),
      ),
    );
  }

  Widget _recordTile(AttendanceRecord record) {
    final action = switch (record.statusChecktime.toLowerCase()) {
      'checkin' || 'in' => 'Check-in',
      'checkout' || 'out' => 'Check-out',
      _ => record.statusChecktime,
    };

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          action == 'Check-in' ? Icons.login : Icons.logout,
          color: Theme.of(context).colorScheme.primary,
        ),
        title: Text(action),
        subtitle: Text(
          '${_formatDateTime(record.checktime)}'
          '${record.statusKerja == null ? '' : ' • ${record.statusKerja}'}',
        ),
        trailing: record.latitude != null && record.longitude != null
            ? const Icon(Icons.location_on_outlined)
            : null,
      ),
    );
  }

  String _formatDateTime(DateTime value) {
    final local = value.toLocal();
    final date =
        '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year}';
    final time =
        '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
    return '$date $time';
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, this.isError = false});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: isError ? colors.errorContainer : colors.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          message,
          style: TextStyle(
            color: isError
                ? colors.onErrorContainer
                : colors.onSecondaryContainer,
          ),
        ),
      ),
    );
  }
}
