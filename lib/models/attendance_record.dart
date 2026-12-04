class AttendanceRecord {
  const AttendanceRecord({
    required this.id,
    required this.checktime,
    required this.statusChecktime,
    required this.statusKerja,
    required this.latitude,
    required this.longitude,
  });

  final String id;
  final DateTime checktime;
  final String statusChecktime;
  final String? statusKerja;
  final String? latitude;
  final String? longitude;

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    final checktime = json['checktime'];
    if (checktime is! String || DateTime.tryParse(checktime) == null) {
      throw const FormatException('Waktu absensi tidak valid.');
    }

    return AttendanceRecord(
      id: json['id']?.toString() ?? '',
      checktime: DateTime.parse(checktime),
      statusChecktime: json['status_checktime']?.toString() ?? '',
      statusKerja: json['status_kerja']?.toString(),
      latitude: json['latitut']?.toString(),
      longitude: json['longitut']?.toString(),
    );
  }
}

class AttendanceSummary {
  const AttendanceSummary({required this.nextAction, required this.records});

  final String nextAction;
  final List<AttendanceRecord> records;

  factory AttendanceSummary.fromJson(Map<String, dynamic> json) {
    final records = json['records'];
    if (records is! List) {
      throw const FormatException('Daftar absensi tidak valid.');
    }

    return AttendanceSummary(
      nextAction: json['next_action']?.toString() ?? 'checkin',
      records: records
          .map((record) {
            if (record is! Map<String, dynamic>) {
              throw const FormatException('Data catatan absensi tidak valid.');
            }
            return AttendanceRecord.fromJson(record);
          })
          .toList(growable: false),
    );
  }
}
