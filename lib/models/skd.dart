class SkdOptions {
  const SkdOptions({
    required this.employeeName,
    required this.nik,
    required this.department,
    required this.diagnoses,
    required this.records,
  });

  final String employeeName;
  final String nik;
  final String? department;
  final List<String> diagnoses;
  final List<SkdRecord> records;

  factory SkdOptions.fromJson(Map<String, dynamic> json) {
    final employee = json['employee'];
    final diagnoses = json['diagnoses'];
    final records = json['records'] ?? const [];
    if (employee is! Map<String, dynamic> ||
        diagnoses is! List ||
        records is! List) {
      throw const FormatException('Data formulir SKD tidak valid.');
    }

    return SkdOptions(
      employeeName: employee['name']?.toString() ?? '',
      nik: employee['nik']?.toString() ?? '',
      department: employee['department']?.toString(),
      diagnoses: diagnoses
          .map((diagnosis) => diagnosis.toString())
          .toList(growable: false),
      records: records
          .map((record) {
            if (record is! Map<String, dynamic>) {
              throw const FormatException('Data riwayat SKD tidak valid.');
            }
            return SkdRecord.fromJson(record);
          })
          .toList(growable: false),
    );
  }
}

class SkdRecord {
  const SkdRecord({
    required this.id,
    required this.startDate,
    required this.finishDate,
    required this.diagnosis,
    required this.status,
    required this.statusLegalized,
    required this.uploadedAt,
    required this.hasPhoto,
  });

  final int id;
  final DateTime startDate;
  final DateTime? finishDate;
  final String diagnosis;
  final int status;
  final int? statusLegalized;
  final DateTime? uploadedAt;
  final bool hasPhoto;

  factory SkdRecord.fromJson(Map<String, dynamic> json) {
    final id = int.tryParse(json['id']?.toString() ?? '');
    final startDate = DateTime.tryParse(json['start_leave']?.toString() ?? '');
    final status = int.tryParse(json['status']?.toString() ?? '');
    if (id == null || startDate == null || status == null) {
      throw const FormatException('Data riwayat SKD tidak valid.');
    }

    final finishValue = json['finish_leave']?.toString();
    final uploadedValue = json['upload_time']?.toString();
    return SkdRecord(
      id: id,
      startDate: startDate,
      finishDate: finishValue == null || finishValue.isEmpty
          ? null
          : DateTime.tryParse(finishValue),
      diagnosis: json['diagnosa']?.toString() ?? '',
      status: status,
      statusLegalized: int.tryParse(json['status_legalized']?.toString() ?? ''),
      uploadedAt: uploadedValue == null || uploadedValue.isEmpty
          ? null
          : DateTime.tryParse(uploadedValue),
      hasPhoto:
          json['has_photo'] == true || json['has_photo']?.toString() == '1',
    );
  }

  bool get canDelete => statusLegalized == 0;
}

class SkdUploadResult {
  const SkdUploadResult({required this.message});

  final String message;

  factory SkdUploadResult.fromJson(Map<String, dynamic> json) {
    final message = json['message'];
    if (message is! String || message.isEmpty) {
      throw const FormatException('Respons upload SKD tidak valid.');
    }
    return SkdUploadResult(message: message);
  }
}
