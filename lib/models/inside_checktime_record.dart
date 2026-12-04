class InsideChecktimeRecord {
  const InsideChecktimeRecord({
    required this.id,
    required this.name,
    required this.badgeNumber,
    required this.checktime,
    required this.checktype,
    required this.workCode,
    required this.sensorId,
    required this.capturedDate,
  });

  final String id;
  final String? name;
  final String badgeNumber;
  final DateTime checktime;
  final String? checktype;
  final String? workCode;
  final String? sensorId;
  final DateTime? capturedDate;

  factory InsideChecktimeRecord.fromJson(Map<String, dynamic> json) {
    final checktime = _dateValue(json['checktime']);
    if (checktime == null) {
      throw const FormatException('Waktu Inside Checktime tidak valid.');
    }

    return InsideChecktimeRecord(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString(),
      badgeNumber: json['badgenumber']?.toString() ?? '',
      checktime: checktime,
      checktype: json['checktype']?.toString(),
      workCode: json['WorkCode']?.toString(),
      sensorId: json['sensorid']?.toString(),
      capturedDate: _dateValue(json['captured_date']),
    );
  }

  static DateTime? _dateValue(Object? value) {
    if (value == null || value.toString().isEmpty) return null;
    return DateTime.tryParse(value.toString());
  }
}

class InsideChecktimeCollection {
  const InsideChecktimeCollection({
    required this.employeeName,
    required this.badgeNumber,
    required this.records,
  });

  final String? employeeName;
  final String? badgeNumber;
  final List<InsideChecktimeRecord> records;

  factory InsideChecktimeCollection.fromJson(Map<String, dynamic> json) {
    final records = json['records'];
    if (records is! List) {
      throw const FormatException('Daftar Inside Checktime tidak valid.');
    }

    return InsideChecktimeCollection(
      employeeName: json['employee_name']?.toString(),
      badgeNumber: json['badgenumber']?.toString(),
      records: records
          .map((record) {
            if (record is! Map<String, dynamic>) {
              throw const FormatException('Data Inside Checktime tidak valid.');
            }
            return InsideChecktimeRecord.fromJson(record);
          })
          .toList(growable: false),
    );
  }
}
