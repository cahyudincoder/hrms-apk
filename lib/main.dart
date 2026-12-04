import 'dart:async';
import 'dart:convert';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api_service.dart';
import 'models/employee_profile.dart';
import 'models/employee_record.dart';
import 'models/pay_slip.dart';
import 'screens/attendance_screen.dart';
import 'screens/employee_record_screen.dart';
import 'screens/inside_checktime_screen.dart';
import 'screens/leave_request_screen.dart';
import 'screens/login_screen.dart';
import 'screens/performance_screen.dart';
import 'screens/permit_request_screen.dart';
import 'screens/skd_upload_screen.dart';
import 'screens/slip_list_screen.dart';
import 'screens/training_activity_screen.dart';
import 'utils/device_file_saver.dart';

void main() {
  runApp(const HrmsApp());
}

class HrmsApp extends StatefulWidget {
  const HrmsApp({super.key});

  @override
  State<HrmsApp> createState() => _HrmsAppState();
}

class _HrmsAppState extends State<HrmsApp> with WidgetsBindingObserver {
  final ApiService _api = ApiService();
  EmployeeProfile? _profile;
  String? _error;
  bool _loading = true;
  Timer? _idleTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restoreSession();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _idleTimer?.cancel();
    _api.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _profile != null) {
      _checkSessionTimeout();
    }
  }

  void _scheduleIdleTimer([Duration? duration]) {
    _idleTimer?.cancel();
    _idleTimer = Timer(duration ?? ApiService.sessionIdleTimeout, () {
      _expireSession();
    });
  }

  void _handleUserActivity() {
    if (_profile == null || _loading) return;
    _scheduleIdleTimer();
    _persistUserActivity();
  }

  Future<void> _persistUserActivity() async {
    try {
      if (!await _api.recordActivity()) {
        await _expireSession();
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _checkSessionTimeout() async {
    final remaining = await _api.sessionTimeRemaining();
    if (!mounted || _profile == null) return;
    if (remaining == null) {
      await _expireSession();
    } else {
      _scheduleIdleTimer(remaining);
    }
  }

  Future<void> _expireSession() async {
    if (_profile == null) return;
    _idleTimer?.cancel();
    String? logoutError;
    try {
      await _api.logout();
    } on ApiException catch (error) {
      logoutError = error.message;
    } finally {
      if (mounted) {
        setState(() {
          _profile = null;
          _loading = false;
          _error = logoutError == null
              ? 'Sesi berakhir setelah 30 menit tidak aktif. Silakan masuk kembali.'
              : 'Sesi berakhir setelah 30 menit tidak aktif. Gagal menghubungi server: $logoutError';
        });
      }
    }
  }

  Future<void> _restoreSession() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final profile = await _api.profile();
      if (!mounted) return;
      setState(() => _profile = profile);
      if (profile == null) {
        _idleTimer?.cancel();
      } else {
        _scheduleIdleTimer(
          await _api.sessionTimeRemaining() ?? ApiService.sessionIdleTimeout,
        );
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      _idleTimer?.cancel();
      setState(() {
        _error = error.message;
        if (error.statusCode == 401) _profile = null;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _login(String login, String password) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await _api.login(login, password);
      final profile = await _api.profile();
      if (profile == null) {
        throw const ApiException(
          'Sesi login tidak ditemukan. Silakan coba lagi.',
        );
      }
      if (!mounted) return;
      setState(() => _profile = profile);
      _scheduleIdleTimer(
        await _api.sessionTimeRemaining() ?? ApiService.sessionIdleTimeout,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _logout() async {
    _idleTimer?.cancel();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await _api.logout();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) {
        setState(() {
          _profile = null;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HRMS Mobile',
      debugShowCheckedModeBanner: false,
      builder: (context, child) => Focus(
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent) _handleUserActivity();
          return KeyEventResult.ignored;
        },
        child: Listener(
          onPointerDown: (_) => _handleUserActivity(),
          child: child ?? const SizedBox.shrink(),
        ),
      ),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF087F8C),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
        ),
      ),
      home: _loading && _profile == null
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : _profile == null
          ? LoginScreen(
              loading: _loading,
              error: _error,
              onLogin: _login,
              onRetry: _restoreSession,
            )
          : ProfileScreen(
              profile: _profile!,
              api: _api,
              error: _error,
              onRefresh: _restoreSession,
              onLogout: _logout,
            ),
    );
  }
}

Future<void> _saveSlipPdf(
  ApiService api, {
  required String type,
  required PaySlip slip,
}) async {
  final bytes = await api.slipPdf(type: type, slip: slip);
  final fileType =
      type == 'overtime' && slip.category?.toLowerCase() == 'assignment'
      ? 'assignment'
      : type;
  final fileName = '${fileType}_${slip.source}_${slip.period}_${slip.id}'
      .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
  await saveDeviceFile(
    name: fileName,
    bytes: bytes,
    fileExtension: 'pdf',
    mimeType: MimeType.pdf,
    subfolder: 'HRMS',
  );
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    required this.profile,
    required this.api,
    required this.error,
    required this.onRefresh,
    required this.onLogout,
    super.key,
  });

  final EmployeeProfile profile;
  final ApiService api;
  final String? error;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    final employee = profile.employee;
    final profilePhoto = _profilePhoto(employee?.photo);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil karyawan'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang profil',
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Keluar',
            onPressed: onLogout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (error != null) ...[
              _MessageCard(message: error!, isError: true),
              const SizedBox(height: 12),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    SizedBox(
                      width: 144,
                      child: AspectRatio(
                        aspectRatio: 3 / 4,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: profilePhoto == null
                              ? ColoredBox(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .primaryContainer,
                                  child: Icon(
                                    Icons.person,
                                    size: 56,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                )
                              : Image(
                                  image: profilePhoto,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      ColoredBox(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primaryContainer,
                                        child: Icon(
                                          Icons.person,
                                          size: 56,
                                          color: Theme.of(context)
                                              .colorScheme
                                              .primary,
                                        ),
                                      ),
                                ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      employee?.name ?? profile.name,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      employee?.position ?? 'Akun HRMS',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Menu HRMS',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = (constraints.maxWidth - 12) / 2;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: itemWidth,
                      child: _ModuleMenuCard(
                        title: 'Outside Checktime',
                        subtitle: 'Absensi dan riwayat',
                        icon: Icons.access_time_rounded,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => AttendanceScreen(api: api),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _ModuleMenuCard(
                        title: 'Inside Checktime',
                        subtitle: 'Riwayat mesin fingerprint',
                        icon: Icons.fingerprint_rounded,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => InsideChecktimeScreen(api: api),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _ModuleMenuCard(
                        title: 'Upload SKD',
                        subtitle: 'Pengajuan surat keterangan dokter',
                        icon: Icons.medical_information_outlined,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SkdUploadScreen(api: api),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _ModuleMenuCard(
                        title: 'Salary Slip',
                        subtitle: 'Ringkasan gaji',
                        icon: Icons.account_balance_wallet_outlined,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SlipListScreen(
                              title: 'Salary Slip',
                              icon: Icons.account_balance_wallet_outlined,
                              loadSlips: api.salarySlips,
                              downloadPdf: (slip) =>
                                  _saveSlipPdf(api, type: 'salary', slip: slip),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _ModuleMenuCard(
                        title: 'Overtime Slip',
                        subtitle: 'Ringkasan lembur',
                        icon: Icons.more_time_rounded,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SlipListScreen(
                              title: 'Overtime Slip',
                              icon: Icons.more_time_rounded,
                              loadSlips: api.overtimeSlips,
                              downloadPdf: (slip) => _saveSlipPdf(
                                api,
                                type: 'overtime',
                                slip: slip,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _ModuleMenuCard(
                        title: 'Training Activity',
                        subtitle: 'Training, test, materi, assignment',
                        icon: Icons.school_rounded,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => TrainingActivityScreen(api: api),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _ModuleMenuCard(
                        title: 'Absensi Rate',
                        subtitle: 'Rekap persentase kehadiran',
                        icon: Icons.bar_chart_rounded,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => EmployeeRecordScreen(
                              title: 'Absensi Rate',
                              icon: Icons.bar_chart_rounded,
                              emptyMessage: 'Belum ada data Absensi Rate.',
                              loadRecords: api.attendanceRates,
                              titleKey: 'periode',
                              subtitleKeys: const ['dept_code', 'jabatan'],
                              statusKey: 'status',
                              fields: const [
                                EmployeeRecordField(
                                  label: 'Hari kerja',
                                  key: 'hari_kerja',
                                ),
                                EmployeeRecordField(
                                  label: 'Hadir rencana',
                                  key: 'present_plan',
                                ),
                                EmployeeRecordField(
                                  label: 'Hadir aktual',
                                  key: 'present_actual',
                                ),
                                EmployeeRecordField(
                                  label: 'Present rate',
                                  key: 'present_rate',
                                  type: EmployeeRecordFieldType.percentage,
                                ),
                                EmployeeRecordField(
                                  label: 'Hour rate',
                                  key: 'hour_rate',
                                  type: EmployeeRecordFieldType.percentage,
                                ),
                                EmployeeRecordField(
                                  label: 'Terlambat',
                                  key: 'terlambat_minutes',
                                  type: EmployeeRecordFieldType.duration,
                                ),
                                EmployeeRecordField(label: 'Cuti', key: 'cuti'),
                                EmployeeRecordField(
                                  label: 'Sakit',
                                  key: 'sakit',
                                ),
                                EmployeeRecordField(label: 'Izin', key: 'izin'),
                                EmployeeRecordField(label: 'Alpa', key: 'alpa'),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _ModuleMenuCard(
                        title: 'Permit Record',
                        subtitle: 'Riwayat pengajuan izin',
                        icon: Icons.assignment_turned_in_outlined,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => EmployeeRecordScreen(
                              title: 'Permit Record',
                              icon: Icons.assignment_turned_in_outlined,
                              emptyMessage: 'Belum ada data Permit Record.',
                              loadRecords: api.permits,
                              onDelete: (record) async => api.deletePermit(
                                int.parse(record['id'].toString()),
                              ),
                              titleKey: 'category',
                              subtitleKeys: const ['doc_date'],
                              statusKey: null,
                              onCreate: (context) async =>
                                  await Navigator.of(context).push<bool>(
                                    MaterialPageRoute<bool>(
                                      builder: (_) =>
                                          PermitRequestScreen(api: api),
                                    ),
                                  ) ??
                                  false,
                              statusFields: const [
                                EmployeeRecordStatusField(
                                  label: 'Disetujui',
                                  key: 'status_disetujui',
                                ),
                                EmployeeRecordStatusField(
                                  label: 'Personalia',
                                  key: 'status_personalia',
                                ),
                              ],
                              fields: const [
                                EmployeeRecordField(
                                  label: 'Tanggal pengajuan',
                                  key: 'apply_date',
                                  type: EmployeeRecordFieldType.date,
                                ),
                                EmployeeRecordField(
                                  label: 'Mulai izin',
                                  key: 'start_izin',
                                  type: EmployeeRecordFieldType.date,
                                ),
                                EmployeeRecordField(
                                  label: 'Selesai izin',
                                  key: 'finish_izin',
                                  type: EmployeeRecordFieldType.date,
                                ),
                                EmployeeRecordField(
                                  label: 'Durasi',
                                  key: 'minutes',
                                  type: EmployeeRecordFieldType.duration,
                                ),
                                EmployeeRecordField(
                                  label: 'Keperluan',
                                  key: 'keperluan',
                                ),
                                EmployeeRecordField(
                                  label: 'Keluhan',
                                  key: 'keluhan',
                                ),
                                EmployeeRecordField(
                                  label: 'Checkout',
                                  key: 'checkout_time',
                                ),
                                EmployeeRecordField(
                                  label: 'Checkin',
                                  key: 'checkin_time',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _ModuleMenuCard(
                        title: 'Leave Record',
                        subtitle: 'Riwayat pengajuan cuti',
                        icon: Icons.event_available_outlined,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => EmployeeRecordScreen(
                              title: 'Leave Record',
                              showLeaveBalance: true,
                              icon: Icons.event_available_outlined,
                              emptyMessage: 'Belum ada data Leave Record.',
                              loadRecords: api.leaves,
                              onDelete: (record) async => api.deleteLeave(
                                int.parse(record['id'].toString()),
                              ),
                              titleKey: 'category',
                              subtitleKeys: const ['doc_date'],
                              statusKey: null,
                              onCreate: (context) async =>
                                  await Navigator.of(context).push<bool>(
                                    MaterialPageRoute<bool>(
                                      builder: (_) =>
                                          LeaveRequestScreen(api: api),
                                    ),
                                  ) ??
                                  false,
                              statusFields: const [
                                EmployeeRecordStatusField(
                                  label: 'Approval 1',
                                  key: 'status_approved',
                                ),
                                EmployeeRecordStatusField(
                                  label: 'Approval 2',
                                  key: 'status_approved2',
                                ),
                                EmployeeRecordStatusField(
                                  label: 'Legalisasi',
                                  key: 'status_legalized',
                                ),
                              ],
                              fields: const [
                                EmployeeRecordField(
                                  label: 'Mulai cuti',
                                  key: 'start_leave',
                                  type: EmployeeRecordFieldType.date,
                                ),
                                EmployeeRecordField(
                                  label: 'Selesai cuti',
                                  key: 'finish_leave',
                                  type: EmployeeRecordFieldType.date,
                                ),
                                EmployeeRecordField(
                                  label: 'Mulai bekerja',
                                  key: 'start_working',
                                  type: EmployeeRecordFieldType.date,
                                ),
                                EmployeeRecordField(
                                  label: 'Jumlah cuti',
                                  key: 'leave_count',
                                ),
                                EmployeeRecordField(
                                  label: 'Alasan',
                                  key: 'reason',
                                ),
                                EmployeeRecordField(
                                  label: 'Keterangan',
                                  key: 'remark',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _ModuleMenuCard(
                        title: 'Contract Record',
                        subtitle: 'Riwayat status kontrak',
                        icon: Icons.description_outlined,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => EmployeeRecordScreen(
                              title: 'Contract Record',
                              icon: Icons.description_outlined,
                              emptyMessage: 'Belum ada data Contract Record.',
                              loadRecords: api.contracts,
                              titleKey: 'contract_name',
                              subtitleKeys: const ['contract_ref'],
                              statusKey: 'active',
                              statusLabels: const {
                                '0': 'Tidak aktif',
                                '1': 'Aktif',
                              },
                              fields: const [
                                EmployeeRecordField(
                                  label: 'Tanggal bergabung',
                                  key: 'join_date',
                                  type: EmployeeRecordFieldType.date,
                                ),
                                EmployeeRecordField(
                                  label: 'Mulai kontrak',
                                  key: 'start_contract',
                                  type: EmployeeRecordFieldType.date,
                                ),
                                EmployeeRecordField(
                                  label: 'Akhir kontrak',
                                  key: 'finish_contract',
                                  type: EmployeeRecordFieldType.date,
                                ),
                                EmployeeRecordField(
                                  label: 'Sisa kontrak',
                                  key: 'balance',
                                ),
                                EmployeeRecordField(
                                  label: 'Revisi',
                                  key: 'revise',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: _ModuleMenuCard(
                        title: 'Performance',
                        subtitle: 'Hasil penilaian kinerja',
                        icon: Icons.assessment_outlined,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => PerformanceScreen(api: api),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            Text(
              'Informasi karyawan',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _ProfileField(label: 'NIK', value: employee?.nik),
            _ProfileField(label: 'Jenis kelamin', value: employee?.gender),
            _ProfileField(label: 'Departemen', value: employee?.department),
            _ProfileField(label: 'Jabatan', value: employee?.position),
            _ProfileField(label: 'Nomor telepon', value: employee?.phone),
            _ProfileField(label: 'Email', value: profile.email),
            if (employee == null) ...[
              const SizedBox(height: 8),
              const _MessageCard(
                message: 'Akun berhasil masuk, tetapi data karyawan belum terhubung ke alamat email ini.',
              ),
            ],
          ],
        ),
      ),
    );
  }

  ImageProvider<Object>? _profilePhoto(String? encodedPhoto) {
    if (encodedPhoto == null || encodedPhoto.isEmpty) return null;
    final separator = encodedPhoto.indexOf(',');
    final base64Photo = separator >= 0
        ? encodedPhoto.substring(separator + 1)
        : encodedPhoto;

    try {
      return MemoryImage(base64Decode(base64Photo));
    } on FormatException {
      return null;
    }
  }
}

class _ModuleMenuCard extends StatelessWidget {
  const _ModuleMenuCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: colors.primaryContainer,
                foregroundColor: colors.onPrimaryContainer,
                child: Icon(icon),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileField extends StatelessWidget {
  const _ProfileField({required this.label, required this.value});

  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(label, style: Theme.of(context).textTheme.bodySmall),
        subtitle: Text(value?.isNotEmpty == true ? value! : '-'),
        leading: const Icon(Icons.badge_outlined),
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
          : colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          message,
          style: TextStyle(
            color: isError
                ? colorScheme.onErrorContainer
                : colorScheme.onSecondaryContainer,
          ),
        ),
      ),
    );
  }
}
