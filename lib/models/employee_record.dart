class EmployeeRecordCollection {
  const EmployeeRecordCollection({
    required this.employeeName,
    required this.nik,
    required this.currentLeaveId,
    required this.currentLeaveOutstanding,
    required this.records,
  });

  final String employeeName;
  final String nik;
  final int? currentLeaveId;
  final num? currentLeaveOutstanding;
  final List<Map<String, dynamic>> records;

  factory EmployeeRecordCollection.fromJson(Map<String, dynamic> json) {
    final employee = json['employee'];
    final records = json['records'];
    if (employee is! Map<String, dynamic> || records is! List) {
      throw const FormatException('Data riwayat karyawan tidak valid.');
    }

    return EmployeeRecordCollection(
      employeeName: employee['name']?.toString() ?? '',
      nik: employee['nik']?.toString() ?? '',
      currentLeaveId: int.tryParse(employee['current_leave_id']?.toString() ?? ''),
      currentLeaveOutstanding: num.tryParse(
        employee['current_leave_outstanding']?.toString() ?? '',
      ),
      records: records.map((record) {
        if (record is! Map<String, dynamic>) {
          throw const FormatException('Data riwayat karyawan tidak valid.');
        }
        return record;
      }).toList(growable: false),
    );
  }
}

class EmployeeRecordField {
  const EmployeeRecordField({
    required this.label,
    required this.key,
    this.type = EmployeeRecordFieldType.text,
  });

  final String label;
  final String key;
  final EmployeeRecordFieldType type;
}

class EmployeeRecordStatusField {
  const EmployeeRecordStatusField({required this.label, required this.key});

  final String label;
  final String key;
}

enum EmployeeRecordFieldType { text, date, number, percentage, duration }
