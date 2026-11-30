class EmployeeRecordCollection {
  const EmployeeRecordCollection({
    required this.employeeName,
    required this.nik,
    required this.records,
  });

  final String employeeName;
  final String nik;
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

enum EmployeeRecordFieldType { text, date, number, percentage, duration }
