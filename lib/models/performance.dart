class PerformanceCollection {
  const PerformanceCollection({
    required this.employeeName,
    required this.nik,
    required this.deptCode,
    required this.positionName,
    required this.leaderName,
    required this.records,
  });

  final String employeeName;
  final String nik;
  final String? deptCode;
  final String? positionName;
  final String? leaderName;
  final List<PerformancePeriodRecord> records;

  factory PerformanceCollection.fromJson(Map<String, dynamic> json) {
    final employee = json['employee'];
    final records = json['records'];
    if (employee is! Map<String, dynamic> || records is! List) {
      throw const FormatException('Data performance tidak valid.');
    }

    return PerformanceCollection(
      employeeName: employee['name']?.toString() ?? '',
      nik: employee['nik']?.toString() ?? '',
      deptCode: _nullableString(employee['dept_code']),
      positionName: _nullableString(employee['position_name']),
      leaderName: _nullableString(employee['leader_name']),
      records: records
          .map((item) {
            if (item is! Map<String, dynamic>) {
              throw const FormatException('Data periode performance tidak valid.');
            }
            return PerformancePeriodRecord.fromJson(item);
          })
          .toList(growable: false),
    );
  }
}

class PerformancePeriodRecord {
  const PerformancePeriodRecord({
    required this.idPerformance,
    required this.periode,
    required this.deptCode,
    required this.positionName,
    required this.leaderName,
    required this.masaKerjaMember,
    required this.hasRecap,
    required this.triwulan2,
    required this.grade2,
    required this.triwulan4,
    required this.grade4,
    required this.average,
    required this.grade,
    required this.updatedAt,
  });

  final int idPerformance;
  final int periode;
  final String? deptCode;
  final String? positionName;
  final String? leaderName;
  final int? masaKerjaMember;
  final bool hasRecap;
  final double? triwulan2;
  final String? grade2;
  final double? triwulan4;
  final String? grade4;
  final double? average;
  final String? grade;
  final String? updatedAt;

  String get masaKerjaLabel {
    final months = masaKerjaMember;
    if (months == null) return '-';
    final years = months ~/ 12;
    final remainingMonths = months % 12;
    return '$years Tahun $remainingMonths Bulan';
  }

  factory PerformancePeriodRecord.fromJson(Map<String, dynamic> json) {
    final idPerformance = _nullableInt(json['id_performance']);
    final periode = _nullableInt(json['periode']);
    if (idPerformance == null || periode == null) {
      throw const FormatException('ID atau periode performance tidak valid.');
    }

    return PerformancePeriodRecord(
      idPerformance: idPerformance,
      periode: periode,
      deptCode: _nullableString(json['dept_code']),
      positionName: _nullableString(json['position_name']),
      leaderName: _nullableString(json['leader_name']),
      masaKerjaMember: _nullableInt(json['masa_kerja_member']),
      hasRecap: json['has_recap'] == true,
      triwulan2: _nullableDouble(json['triwulan2']),
      grade2: _nullableString(json['grade2']),
      triwulan4: _nullableDouble(json['triwulan4']),
      grade4: _nullableString(json['grade4']),
      average: _nullableDouble(json['average']),
      grade: _nullableString(json['grade']),
      updatedAt: _nullableString(json['updated_at']),
    );
  }
}

class PerformanceDetail {
  const PerformanceDetail({
    required this.idPerformance,
    required this.periode,
    required this.triwulan,
    required this.triwulanLabel,
    required this.employeeName,
    required this.nik,
    required this.deptCode,
    required this.positionName,
    required this.columns,
    required this.aspects,
    required this.summary,
  });

  final int idPerformance;
  final int periode;
  final int triwulan;
  final String triwulanLabel;
  final String employeeName;
  final String nik;
  final String? deptCode;
  final String? positionName;
  final List<PerformanceDetailColumn> columns;
  final List<PerformanceDetailAspect> aspects;
  final PerformanceDetailSummary summary;

  factory PerformanceDetail.fromJson(Map<String, dynamic> json) {
    final idPerformance = _nullableInt(json['id_performance']);
    final periode = _nullableInt(json['periode']);
    final triwulan = _nullableInt(json['triwulan']);
    final employee = json['employee'];
    final columns = json['columns'];
    final aspects = json['aspects'];
    final summary = json['summary'];

    if (idPerformance == null ||
        periode == null ||
        triwulan == null ||
        employee is! Map<String, dynamic> ||
        columns is! List ||
        aspects is! List ||
        summary is! Map<String, dynamic>) {
      throw const FormatException('Detail performance tidak valid.');
    }

    return PerformanceDetail(
      idPerformance: idPerformance,
      periode: periode,
      triwulan: triwulan,
      triwulanLabel:
          _nullableString(json['triwulan_label']) ??
          (triwulan == 2 ? 'Jan-Jun' : 'Jul-Dec'),
      employeeName: employee['name']?.toString() ?? '',
      nik: employee['nik']?.toString() ?? '',
      deptCode: _nullableString(employee['dept_code']),
      positionName: _nullableString(employee['position_name']),
      columns: columns
          .map((item) {
            if (item is! Map<String, dynamic>) {
              throw const FormatException('Kolom detail performance tidak valid.');
            }
            return PerformanceDetailColumn.fromJson(item);
          })
          .toList(growable: false),
      aspects: aspects
          .map((item) {
            if (item is! Map<String, dynamic>) {
              throw const FormatException('Aspek detail performance tidak valid.');
            }
            return PerformanceDetailAspect.fromJson(item);
          })
          .toList(growable: false),
      summary: PerformanceDetailSummary.fromJson(summary),
    );
  }
}

class PerformanceDetailColumn {
  const PerformanceDetailColumn({
    required this.label,
    required this.source,
    required this.total,
    required this.grade,
    required this.weight,
    required this.weightPercentage,
    required this.weightedTotal,
    required this.active,
    required this.missingCategory,
  });

  final String label;
  final String source;
  final double? total;
  final String? grade;
  final double? weight;
  final double? weightPercentage;
  final double? weightedTotal;
  final bool active;
  final bool missingCategory;

  factory PerformanceDetailColumn.fromJson(Map<String, dynamic> json) {
    return PerformanceDetailColumn(
      label: json['label']?.toString() ?? '-',
      source: json['source']?.toString() ?? '',
      total: _nullableDouble(json['total']),
      grade: _nullableString(json['grade']),
      weight: _nullableDouble(json['weight']),
      weightPercentage: _nullableDouble(json['weight_percentage']),
      weightedTotal: _nullableDouble(json['weighted_total']),
      active: json['active'] == true,
      missingCategory: json['missing_category'] == true,
    );
  }
}

class PerformanceDetailAspect {
  const PerformanceDetailAspect({
    required this.idAspek,
    required this.namaAspek,
    required this.cells,
  });

  final int idAspek;
  final String namaAspek;
  final List<List<PerformanceScoreCell>> cells;

  factory PerformanceDetailAspect.fromJson(Map<String, dynamic> json) {
    final idAspek = _nullableInt(json['id_aspek']) ?? 0;
    final rawCells = json['cells'];
    if (rawCells is! List) {
      throw const FormatException('Nilai aspek detail performance tidak valid.');
    }

    return PerformanceDetailAspect(
      idAspek: idAspek,
      namaAspek: json['nama_aspek']?.toString() ?? '-',
      cells: rawCells
          .map((cellList) {
            if (cellList is! List) {
              throw const FormatException('Sel nilai aspek tidak valid.');
            }
            return cellList
                .map((entry) {
                  if (entry is! Map<String, dynamic>) {
                    throw const FormatException('Item nilai aspek tidak valid.');
                  }
                  return PerformanceScoreCell.fromJson(entry);
                })
                .toList(growable: false);
          })
          .toList(growable: false),
    );
  }
}

class PerformanceScoreCell {
  const PerformanceScoreCell({required this.value, required this.grade});

  final double? value;
  final String? grade;

  factory PerformanceScoreCell.fromJson(Map<String, dynamic> json) {
    return PerformanceScoreCell(
      value: _nullableDouble(json['value']),
      grade: _nullableString(json['grade']),
    );
  }
}

class PerformanceDetailSummary {
  const PerformanceDetailSummary({
    required this.hasRecap,
    required this.weightTotal,
    required this.grandWeightedTotal,
    required this.grandWeightedGrade,
    required this.incompleteWeightedTotal,
  });

  final bool hasRecap;
  final double? weightTotal;
  final double? grandWeightedTotal;
  final String? grandWeightedGrade;
  final bool incompleteWeightedTotal;

  factory PerformanceDetailSummary.fromJson(Map<String, dynamic> json) {
    return PerformanceDetailSummary(
      hasRecap: json['has_recap'] == true,
      weightTotal: _nullableDouble(json['weight_total']),
      grandWeightedTotal: _nullableDouble(json['grand_weighted_total']),
      grandWeightedGrade: _nullableString(json['grand_weighted_grade']),
      incompleteWeightedTotal: json['incomplete_weighted_total'] == true,
    );
  }
}

int? _nullableInt(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString().trim());
}

double? _nullableDouble(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().trim());
}

String? _nullableString(Object? value) {
  if (value == null) return null;
  final trimmed = value.toString().trim();
  return trimmed.isEmpty ? null : trimmed;
}
