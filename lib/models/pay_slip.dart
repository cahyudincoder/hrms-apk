class PaySlip {
  const PaySlip({
    required this.id,
    required this.period,
    required this.earnings,
    required this.deductions,
    required this.received,
    this.source = 'current',
    this.category,
    this.startDate,
    this.endDate,
    this.rapel = 0,
  });

  final String id;
  final String period;
  final double earnings;
  final double deductions;
  final double received;
  final String source;
  final String? category;
  final String? startDate;
  final String? endDate;
  final double rapel;

  factory PaySlip.fromJson(
    Map<String, dynamic> json, {
    String source = 'current',
  }) {
    final period = json['period'];
    if (period is! String || period.isEmpty) {
      throw const FormatException('Periode slip tidak valid.');
    }

    final earnings = _numberValue(json['earnings']);
    final deductions = _numberValue(json['deductions']);
    return PaySlip(
      id: json['id']?.toString() ?? '',
      period: period,
      earnings: earnings,
      deductions: deductions,
      received: json.containsKey('received')
          ? _numberValue(json['received'])
          : earnings - deductions,
      source: source,
      category: json['category']?.toString(),
      startDate: json['start_date']?.toString(),
      endDate: json['end_date']?.toString(),
      rapel: _numberValue(json['rapel'] ?? 0),
    );
  }
}

class PaySlipCollection {
  const PaySlipCollection({required this.current, required this.previous});

  final List<PaySlip> current;
  final List<PaySlip> previous;

  factory PaySlipCollection.fromJson(Map<String, dynamic> json) {
    return PaySlipCollection(
      current: _records(json['current'], 'current'),
      previous: _records(json['previous'], 'previous'),
    );
  }

  static List<PaySlip> _records(Object? value, String source) {
    if (value is! List) {
      throw const FormatException('Daftar slip tidak valid.');
    }

    return value
        .map((record) {
          if (record is! Map<String, dynamic>) {
            throw const FormatException('Data slip tidak valid.');
          }
          return PaySlip.fromJson(record, source: source);
        })
        .toList(growable: false);
  }
}

double _numberValue(Object? value) {
  if (value is num) return value.toDouble();
  if (value is String) {
    final parsed = double.tryParse(value);
    if (parsed != null) return parsed;
  }
  throw const FormatException('Nominal slip tidak valid.');
}
