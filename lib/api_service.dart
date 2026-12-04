import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'models/attendance_record.dart';
import 'models/employee_record.dart';
import 'models/employee_profile.dart';
import 'models/inside_checktime_record.dart';
import 'models/pay_slip.dart';
import 'models/performance.dart';
import 'models/skd.dart';
import 'models/training.dart';

const _defaultApiBaseUrl = 'https://hrms.summitadyawinsa.co.id/api/mobile';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ApiService {
  ApiService({
    http.Client? client,
    FlutterSecureStorage? storage,
    String? baseUrl,
  }) : _client = client ?? http.Client(),
       _storage = storage ?? const FlutterSecureStorage(),
       _baseUrl =
           baseUrl ??
           const String.fromEnvironment(
             'API_BASE_URL',
             defaultValue: _defaultApiBaseUrl,
           );

  static const _tokenKey = 'hrms_access_token';
  static const _lastActivityKey = 'hrms_last_activity';
  static const sessionIdleTimeout = Duration(minutes: 30);
  static const _activitySyncInterval = Duration(minutes: 5);

  final http.Client _client;
  final FlutterSecureStorage _storage;
  final String _baseUrl;
  DateTime? _lastActivitySync;

  Uri _uri(String path) {
    final base = _baseUrl.replaceFirst(RegExp(r'/+$'), '');
    return Uri.parse('$base/$path');
  }

  Future<void> login(String login, String password) async {
    final response = await _send(
      () => _client.post(
        _uri('login'),
        headers: const {'Accept': 'application/json'},
        body: {'login': login, 'password': password},
      ),
    );
    final token = response['token'];
    if (token is! String || token.isEmpty) {
      throw const ApiException('Server tidak mengirim token login.');
    }
    await _storage.write(key: _tokenKey, value: token);
    await _saveSessionActivity();
    _lastActivitySync = DateTime.now();
  }

  Future<EmployeeProfile?> profile() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) return null;
    if (await sessionTimeRemaining() == null) {
      throw const ApiException(
        'Sesi login berakhir. Silakan masuk kembali.',
        statusCode: 401,
      );
    }

    final response = await _send(
      () => _client.get(
        _uri('profile'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );
    await _saveSessionActivity();
    _lastActivitySync = DateTime.now();
    try {
      return EmployeeProfile.fromJson(response);
    } on FormatException {
      throw const ApiException('Data profil dari server HRMS tidak valid.');
    }
  }

  Future<Duration?> sessionTimeRemaining() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) return null;

    final lastActivityValue = await _storage.read(key: _lastActivityKey);
    final lastActivityMilliseconds = int.tryParse(lastActivityValue ?? '');
    if (lastActivityMilliseconds == null) {
      await _clearSessionState();
      return null;
    }

    final elapsed = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(lastActivityMilliseconds),
    );
    if (elapsed >= sessionIdleTimeout) {
      await _clearSessionState();
      return null;
    }
    return sessionIdleTimeout - elapsed;
  }

  Future<bool> recordActivity() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null || await sessionTimeRemaining() == null) return false;
    await _saveSessionActivity();

    final now = DateTime.now();
    if (_lastActivitySync == null ||
        now.difference(_lastActivitySync!) >= _activitySyncInterval) {
      try {
        await _send(
          () => _client.post(
            _uri('activity'),
            headers: {
              'Accept': 'application/json',
              'Authorization': 'Bearer $token',
            },
          ),
        );
      } on ApiException catch (error) {
        if (error.statusCode == 401) return false;
        rethrow;
      }
      _lastActivitySync = now;
    }
    return true;
  }

  Future<void> _saveSessionActivity() {
    return _storage.write(
      key: _lastActivityKey,
      value: DateTime.now().millisecondsSinceEpoch.toString(),
    );
  }

  Future<void> _clearSessionState() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _lastActivityKey);
    _lastActivitySync = null;
  }

  Future<AttendanceSummary> attendance() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) {
      throw const ApiException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }

    final response = await _send(
      () => _client.get(
        _uri('attendance'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );

    try {
      return AttendanceSummary.fromJson(response);
    } on FormatException {
      throw const ApiException('Data absensi dari server HRMS tidak valid.');
    }
  }

  Future<InsideChecktimeCollection> insideChecktime({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    if ((startDate == null) != (endDate == null)) {
      throw ArgumentError('Tanggal mulai dan akhir harus diisi bersama.');
    }

    final token = await _storage.read(key: _tokenKey);
    if (token == null) {
      throw const ApiException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }

    final uri = _uri('inside-checktime');
    final queryUri = startDate == null
        ? uri
        : uri.replace(
            queryParameters: {
              'start_date': _dateParameter(startDate),
              'end_date': _dateParameter(endDate!),
            },
          );
    final response = await _send(
      () => _client.get(
        queryUri,
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );

    try {
      return InsideChecktimeCollection.fromJson(response);
    } on FormatException {
      throw const ApiException(
        'Data Inside Checktime dari server HRMS tidak valid.',
      );
    }
  }

  Future<EmployeeRecordCollection> attendanceRates() {
    return _employeeRecords('records/attendance-rates');
  }

  Future<EmployeeRecordCollection> permits() {
    return _employeeRecords('records/permits');
  }

  Future<EmployeeRecordCollection> leaves() {
    return _employeeRecords('records/leaves');
  }

  Future<Map<String, dynamic>> leaveFormOptions() {
    return _authenticatedGet('records/leaves/form');
  }

  Future<Map<String, dynamic>> permitFormOptions() {
    return _authenticatedGet('records/permits/form');
  }

  Future<void> deleteLeave(int id) async {
    final token = await _requiredToken();
    await _send(
      () => _client.post(
        _uri('records/leaves/$id/delete'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );
  }

  Future<void> deletePermit(int id) async {
    final token = await _requiredToken();
    await _send(
      () => _client.post(
        _uri('records/permits/$id/delete'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );
  }

  Future<void> createLeave({
    required String category,
    required DateTime startLeave,
    required DateTime finishLeave,
    required DateTime startWorking,
    required String reason,
    required String remark,
    String? documentName,
    Uint8List? documentBytes,
  }) async {
    final token = await _requiredToken();
    final request = http.MultipartRequest('POST', _uri('records/leaves'))
      ..headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      })
      ..fields.addAll({
        'category': category,
        'start_leave': _dateParameter(startLeave),
        'finish_leave': _dateParameter(finishLeave),
        'start_working': _dateParameter(startWorking),
        'reason': reason,
        'remark': remark,
      });
    if (documentName != null && documentBytes != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'overlap_doc',
          documentBytes,
          filename: documentName,
        ),
      );
    }
    await _sendMultipart(request);
  }

  Future<void> createPermit({
    required String category,
    required int approverId,
    required DateTime applyDate,
    DateTime? start,
    DateTime? finish,
    required int minutes,
    required String purpose,
    required String complaint,
    required String treatmentPlace,
  }) async {
    final token = await _requiredToken();
    await _send(
      () => _client.post(
        _uri('records/permits'),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'category': category,
          'disetujui': approverId,
          'apply_date': _dateParameter(applyDate),
          if (start != null) 'start_izin': start.toIso8601String(),
          if (finish != null) 'finish_izin': finish.toIso8601String(),
          'minutes': minutes,
          'keperluan': purpose,
          'keluhan': complaint,
          'berobat_ke': treatmentPlace,
        }),
      ),
    );
  }

  Future<EmployeeRecordCollection> contracts() {
    return _employeeRecords('records/contracts');
  }

  Future<PerformanceCollection> performances() async {
    try {
      return PerformanceCollection.fromJson(
        await _authenticatedGet('performance'),
      );
    } on FormatException {
      throw const ApiException(
        'Data performance dari server HRMS tidak valid.',
      );
    }
  }

  Future<PerformanceDetail> performanceDetail(
    int performanceId,
    int triwulan,
  ) async {
    try {
      return PerformanceDetail.fromJson(
        await _authenticatedGet('performance/$performanceId/detail/$triwulan'),
      );
    } on FormatException {
      throw const ApiException(
        'Detail performance dari server HRMS tidak valid.',
      );
    }
  }

  Future<List<TrainingInvitation>> trainingInvitations() async {
    final response = await _authenticatedGet('training');
    final records = response['records'];
    if (records is! List) {
      throw const ApiException('Data training dari server HRMS tidak valid.');
    }
    try {
      return records
          .map((record) {
            if (record is! Map<String, dynamic>) {
              throw const FormatException();
            }
            return TrainingInvitation.fromJson(record);
          })
          .toList(growable: false);
    } on FormatException {
      throw const ApiException('Data training dari server HRMS tidak valid.');
    }
  }

  Future<int> startTraining(int invitationId) async {
    final token = await _requiredToken();
    final response = await _send(
      () => _client.post(
        _uri('training/$invitationId/start'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );
    final participantId = int.tryParse(
      response['participant_id']?.toString() ?? '',
    );
    if (participantId == null) {
      throw const ApiException('Respons pembukaan training tidak valid.');
    }
    return participantId;
  }

  Future<TrainingDetail> trainingDetail(int invitationId) async {
    try {
      return TrainingDetail.fromJson(
        await _authenticatedGet('training/$invitationId'),
      );
    } on FormatException {
      throw const ApiException('Detail training dari server HRMS tidak valid.');
    }
  }

  Future<TrainingTest> trainingTest(int participantId, String type) async {
    try {
      return TrainingTest.fromJson(
        await _authenticatedGet(
          'training/participants/$participantId/tests/$type',
        ),
      );
    } on FormatException {
      throw const ApiException(
        'Data test training dari server HRMS tidak valid.',
      );
    }
  }

  Future<Map<String, dynamic>> submitTrainingTest({
    required int participantId,
    required String type,
    required Map<int, String> answers,
  }) {
    return _submitTrainingTest(
      participantId: participantId,
      type: type,
      answers: answers,
    );
  }

  Future<Map<String, dynamic>> _submitTrainingTest({
    required int participantId,
    required String type,
    required Map<int, String> answers,
  }) async {
    final token = await _requiredToken();
    return _send(
      () => _client.post(
        _uri('training/participants/$participantId/tests/$type'),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'answers': answers.entries
              .map((entry) => {'question_id': entry.key, 'answer': entry.value})
              .toList(),
        }),
      ),
    );
  }

  Future<void> submitTrainingAssignment({
    required int assignmentId,
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    final token = await _requiredToken();
    final request =
        http.MultipartRequest(
            'POST',
            _uri('training/assignments/$assignmentId'),
          )
          ..headers.addAll({
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          })
          ..files.add(
            http.MultipartFile.fromBytes(
              'posted_file',
              fileBytes,
              filename: fileName,
            ),
          );
    await _sendMultipart(request);
  }

  Future<Uint8List> trainingFile(String path) async {
    final token = await _requiredToken();
    late final http.Response response;
    try {
      response = await _client.get(
        _uri(path),
        headers: {'Accept': '*/*', 'Authorization': 'Bearer $token'},
      );
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server HRMS. Periksa koneksi jaringan.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await _decodeResponse(response);
    }
    if (response.bodyBytes.isEmpty) {
      throw const ApiException('File training kosong atau tidak valid.');
    }
    return response.bodyBytes;
  }

  Future<Map<String, dynamic>> _authenticatedGet(String path) async {
    final token = await _requiredToken();
    return _send(
      () => _client.get(
        _uri(path),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );
  }

  Future<String> _requiredToken() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) {
      throw const ApiException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }
    return token;
  }

  Future<EmployeeRecordCollection> _employeeRecords(String path) async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) {
      throw const ApiException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }

    final response = await _send(
      () => _client.get(
        _uri(path),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );

    try {
      return EmployeeRecordCollection.fromJson(response);
    } on FormatException {
      throw const ApiException(
        'Data riwayat karyawan dari server HRMS tidak valid.',
      );
    }
  }

  String _dateParameter(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  Future<SkdOptions> skdOptions() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) {
      throw const ApiException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }

    final response = await _send(
      () => _client.get(
        _uri('skd'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );

    try {
      return SkdOptions.fromJson(response);
    } on FormatException {
      throw const ApiException('Data formulir SKD dari server tidak valid.');
    }
  }

  Future<SkdUploadResult> uploadSkd({
    required DateTime startDate,
    required DateTime finishDate,
    required String diagnosis,
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) {
      throw const ApiException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }

    final request = http.MultipartRequest('POST', _uri('skd'))
      ..headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      })
      ..fields.addAll({
        'start_leave': _dateParameter(startDate),
        'finish_leave': _dateParameter(finishDate),
        'diagnosa': diagnosis,
      })
      ..files.add(
        http.MultipartFile.fromBytes('foto', fileBytes, filename: fileName),
      );

    final response = await _sendMultipart(request);
    try {
      return SkdUploadResult.fromJson(response);
    } on FormatException {
      throw const ApiException('Respons upload SKD dari server tidak valid.');
    }
  }

  Future<void> deleteSkd(int id) async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) {
      throw const ApiException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }

    await _send(
      () => _client.post(
        _uri('skd/$id/delete'),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );
  }

  Future<Uint8List> skdPhoto(int id) async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) {
      throw const ApiException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }

    late final http.Response response;
    try {
      response = await _client.get(
        _uri('skd/$id/photo'),
        headers: {
          'Accept': 'image/jpeg, image/png, application/json',
          'Authorization': 'Bearer $token',
        },
      );
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server HRMS. Periksa alamat API dan koneksi jaringan.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      await _decodeResponse(response);
      throw ApiException(
        'Permintaan gagal (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    final contentType = response.headers['content-type']?.split(';').first;
    if (contentType != 'image/jpeg' && contentType != 'image/png') {
      throw const ApiException(
        'Dokumen SKD ini bukan foto yang dapat ditampilkan.',
      );
    }
    return response.bodyBytes;
  }

  Future<PaySlipCollection> salarySlips() async {
    return _loadSlips('slips/salary');
  }

  Future<PaySlipCollection> overtimeSlips() async {
    return _loadSlips('slips/overtime');
  }

  Future<Uint8List> slipPdf({
    required String type,
    required PaySlip slip,
  }) async {
    final path = switch (type) {
      'salary' => 'slips/salary',
      'overtime' => 'slips/overtime',
      _ => throw ArgumentError.value(type, 'type', 'Jenis slip tidak dikenal.'),
    };
    final token = await _storage.read(key: _tokenKey);
    if (token == null) {
      throw const ApiException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }

    late final http.Response response;
    try {
      response = await _client.get(
        _uri('$path/${slip.source}/${Uri.encodeComponent(slip.id)}/pdf'),
        headers: {
          'Accept': 'application/pdf, application/json',
          'Authorization': 'Bearer $token',
        },
      );
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server HRMS. Periksa alamat API dan koneksi jaringan.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? message;
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['message'] is String) {
          message = decoded['message'] as String;
        }
      } on FormatException {
        // Use the HTTP status when the server does not return a JSON error.
      }
      throw ApiException(
        message ?? 'Unduhan PDF gagal (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    final bytes = response.bodyBytes;
    if (bytes.length < 5 || String.fromCharCodes(bytes.take(5)) != '%PDF-') {
      throw const ApiException(
        'Server tidak mengembalikan file PDF yang valid.',
      );
    }
    return bytes;
  }

  Future<PaySlipCollection> _loadSlips(String path) async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) {
      throw const ApiException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }

    final response = await _send(
      () => _client.get(
        _uri(path),
        headers: {
          'Accept': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ),
    );

    try {
      return PaySlipCollection.fromJson(response);
    } on FormatException {
      throw const ApiException('Data slip dari server HRMS tidak valid.');
    }
  }

  Future<void> submitAttendance({
    required String statusKerja,
    required double latitude,
    required double longitude,
    required String photo,
  }) async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) {
      throw const ApiException(
        'Sesi login tidak ditemukan. Silakan masuk kembali.',
      );
    }

    await _send(
      () => _client.post(
        _uri('attendance'),
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: jsonEncode({
          'status_kerja': statusKerja,
          'latitude': latitude,
          'longitude': longitude,
          'photo': photo,
        }),
      ),
    );
  }

  Future<void> logout() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) {
      await _clearSessionState();
      return;
    }

    try {
      await _send(
        () => _client.post(
          _uri('logout'),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Bearer $token',
          },
        ),
      );
    } finally {
      await _clearSessionState();
    }
  }

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function() request,
  ) async {
    late final http.Response response;
    try {
      response = await request();
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server HRMS. Periksa alamat API dan koneksi jaringan.',
      );
    }

    return _decodeResponse(response);
  }

  Future<Map<String, dynamic>> _sendMultipart(
    http.MultipartRequest request,
  ) async {
    late final http.Response response;
    try {
      response = await http.Response.fromStream(await _client.send(request));
    } on http.ClientException {
      throw const ApiException(
        'Tidak dapat terhubung ke server HRMS. Periksa alamat API dan koneksi jaringan.',
      );
    }

    return _decodeResponse(response);
  }

  Future<Map<String, dynamic>> _decodeResponse(http.Response response) async {
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (response.statusCode == 401) {
          await _clearSessionState();
        }
        throw ApiException(
          response.statusCode == 403
              ? 'Server menolak permintaan penghapusan (HTTP 403). '
                    'Pastikan backend terbaru sudah aktif.'
              : 'Server mengembalikan error HTTP ${response.statusCode}.',
          statusCode: response.statusCode,
        );
      }
      throw const ApiException('Respons dari server HRMS tidak valid.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const ApiException('Format respons dari server HRMS tidak valid.');
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode == 401) {
        await _clearSessionState();
      }
      final message = decoded['message'];
      throw ApiException(
        message is String
            ? message
            : 'Permintaan gagal (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    return decoded;
  }

  void close() {
    _client.close();
  }
}
