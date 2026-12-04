import 'package:flutter/material.dart';

import '../api_service.dart';
import '../models/performance.dart';

class PerformanceScreen extends StatefulWidget {
  const PerformanceScreen({required this.api, super.key});

  final ApiService api;

  @override
  State<PerformanceScreen> createState() => _PerformanceScreenState();
}

class _PerformanceScreenState extends State<PerformanceScreen> {
  PerformanceCollection? _collection;
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final collection = await widget.api.performances();
      if (!mounted) return;
      setState(() => _collection = collection);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openDetail(PerformancePeriodRecord record, int triwulan) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PerformanceDetailScreen(
          api: widget.api,
          performanceId: record.idPerformance,
          periode: record.periode,
          triwulan: triwulan,
          employeeName: _collection?.employeeName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final records = _collection?.records ?? const <PerformancePeriodRecord>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Performance')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_error != null) ...[
              _ErrorBanner(message: _error!),
              const SizedBox(height: 12),
            ],
            if (_loading && _collection == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              if (_collection != null)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: const CircleAvatar(
                    child: Icon(Icons.assessment_outlined),
                  ),
                  title: Text(
                    _collection!.employeeName.isEmpty
                        ? 'Data karyawan'
                        : _collection!.employeeName,
                  ),
                  subtitle: Text('NIK ${_collection!.nik}'),
                  trailing: Text('${records.length} periode'),
                ),
              const SizedBox(height: 8),
              if (records.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text('Belum ada data Performance.'),
                    ),
                  ),
                )
              else
                ...records.map(
                  (record) => _PerformancePeriodCard(
                    record: record,
                    onOpenDetail: (triwulan) => _openDetail(record, triwulan),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PerformancePeriodCard extends StatelessWidget {
  const _PerformancePeriodCard({
    required this.record,
    required this.onOpenDetail,
  });

  final PerformancePeriodRecord record;
  final ValueChanged<int> onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gradeDisplay =
        record.grade ??
        (record.average == null ? '-' : 'Rentang grade tidak tersedia');

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Periode ${record.periode}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (record.grade != null)
                  _GradeBadge(grade: record.grade!)
                else if (record.average != null)
                  const _GradeBadge(grade: 'Rentang grade tidak tersedia'),
              ],
            ),
            const SizedBox(height: 10),
            _InfoRow(label: 'Dept', value: record.deptCode ?? '-'),
            _InfoRow(label: 'Position', value: record.positionName ?? '-'),
            _InfoRow(label: 'Direct leader', value: record.leaderName ?? '-'),
            _InfoRow(label: 'Masa Kerja', value: record.masaKerjaLabel),
            const Divider(height: 22),
            _QuarterScoreTile(
              label: 'Jan-Jun',
              score: record.triwulan2,
              grade: record.grade2,
              onTapDetail: () => onOpenDetail(2),
            ),
            const SizedBox(height: 8),
            _QuarterScoreTile(
              label: 'Jul-Dec',
              score: record.triwulan4,
              grade: record.grade4,
              onTapDetail: () => onOpenDetail(4),
            ),
            const Divider(height: 22),
            Row(
              children: [
                Expanded(
                  child: _SummaryMetric(
                    label: 'Average',
                    value: _formatScore(record.average),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SummaryMetric(
                    label: 'Grade',
                    value: gradeDisplay,
                    alignEnd: true,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuarterScoreTile extends StatelessWidget {
  const _QuarterScoreTile({
    required this.label,
    required this.score,
    required this.grade,
    required this.onTapDetail,
  });

  final String label;
  final double? score;
  final String? grade;
  final VoidCallback onTapDetail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      _formatScore(score),
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (grade != null) ...[
                      const SizedBox(width: 8),
                      _GradeBadge(grade: grade!),
                    ],
                  ],
                ),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: onTapDetail,
            icon: const Icon(Icons.description_outlined, size: 18),
            label: const Text('Detail'),
          ),
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          textAlign: alignEnd ? TextAlign.end : TextAlign.start,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PerformanceDetailScreen extends StatefulWidget {
  const PerformanceDetailScreen({
    required this.api,
    required this.performanceId,
    required this.periode,
    required this.triwulan,
    this.employeeName,
    super.key,
  });

  final ApiService api;
  final int performanceId;
  final int periode;
  final int triwulan;
  final String? employeeName;

  @override
  State<PerformanceDetailScreen> createState() =>
      _PerformanceDetailScreenState();
}

class _PerformanceDetailScreenState extends State<PerformanceDetailScreen> {
  PerformanceDetail? _detail;
  String? _error;
  bool _loading = false;

  String get _periodLabel => widget.triwulan == 2 ? 'Jan-Jun' : 'Jul-Dec';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await widget.api.performanceDetail(
        widget.performanceId,
        widget.triwulan,
      );
      if (!mounted) return;
      setState(() => _detail = detail);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final detail = _detail;

    return Scaffold(
      appBar: AppBar(
        title: Text('Detail $_periodLabel ${widget.periode}'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_error != null) ...[
              _ErrorBanner(message: _error!),
              const SizedBox(height: 12),
            ],
            if (_loading && detail == null)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (detail != null) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        detail.employeeName.isEmpty
                            ? (widget.employeeName ?? 'Karyawan')
                            : detail.employeeName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${detail.nik} • ${detail.deptCode ?? '-'} / ${detail.positionName ?? '-'}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Chip(
                        avatar: const Icon(Icons.calendar_today, size: 16),
                        label: Text('${detail.triwulanLabel} ${detail.periode}'),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _WeightedSummaryCard(summary: detail.summary),
              const SizedBox(height: 12),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Rincian Penilaian per Aspek',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Text(
                            'Geser horizontal →',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                      child: _DetailMatrixTable(detail: detail),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WeightedSummaryCard extends StatelessWidget {
  const _WeightedSummaryCard({required this.summary});

  final PerformanceDetailSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = summary.grandWeightedTotal;
    final gradeText = total == null
        ? '-'
        : (summary.grandWeightedGrade ?? 'Rentang grade tidak tersedia');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F3FB),
        borderRadius: BorderRadius.circular(10),
        border: const Border(
          left: BorderSide(color: Color(0xFF337AB7), width: 4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 20,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Total Jumlah × Bobot: ',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF174B70),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    _formatScore(total),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: const Color(0xFF174B70),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Grade: ',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: const Color(0xFF174B70),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (total != null && summary.grandWeightedGrade != null)
                    _GradeBadge(grade: summary.grandWeightedGrade!)
                  else
                    Text(
                      gradeText,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: const Color(0xFF174B70),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ],
          ),
          if (summary.incompleteWeightedTotal) ...[
            const SizedBox(height: 8),
            Text(
              'Total tidak dapat dihitung karena nilai, bobot, atau kategori penilai tidak valid, atau jumlah bobotnya nol.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: const Color(0xFF795300),
              ),
            ),
          ],
          if (!summary.hasRecap) ...[
            const SizedBox(height: 8),
            Text(
              'Bobot tersimpan belum tersedia.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ] else if (summary.weightTotal == null) ...[
            const SizedBox(height: 8),
            Text(
              'Persentase tidak tersedia: nilai harus tidak negatif, bobot kolom bernilai harus tersedia dan tidak negatif, serta jumlah bobotnya lebih besar dari 0.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: const Color(0xFF795300),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailMatrixTable extends StatelessWidget {
  const _DetailMatrixTable({required this.detail});

  final PerformanceDetail detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = theme.colorScheme.outlineVariant;
    final headerBg = theme.colorScheme.surfaceContainerHighest;
    final footerBg = theme.colorScheme.surfaceContainerLow;

    final columnWidths = <int, TableColumnWidth>{
      0: const FixedColumnWidth(44),
      1: const FixedColumnWidth(200),
      for (var i = 0; i < detail.columns.length; i++)
        i + 2: const IntrinsicColumnWidth(),
    };

    TableRow buildRow(List<Widget> cells, {Color? background}) {
      return TableRow(
        decoration: background == null ? null : BoxDecoration(color: background),
        children: cells
            .map(
              (child) => Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: child,
              ),
            )
            .toList(growable: false),
      );
    }

    final rows = <TableRow>[
      buildRow(
        [
          Text(
            'No',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            'Nama Aspek',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          ...detail.columns.map(
            (column) => Text(
              column.label,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
        background: headerBg,
      ),
    ];

    if (detail.aspects.isEmpty) {
      rows.add(
        buildRow([
          const Text('-'),
          const Text('Tidak ada data detail.'),
          ...detail.columns.map((_) => const Text('-')),
        ]),
      );
    } else {
      for (var index = 0; index < detail.aspects.length; index++) {
        final aspect = detail.aspects[index];
        rows.add(
          buildRow([
            Text('${index + 1}', style: theme.textTheme.bodySmall),
            Text(aspect.namaAspek, style: theme.textTheme.bodySmall),
            for (var colIndex = 0; colIndex < detail.columns.length; colIndex++)
              _AspectScoreCellWidget(
                entries: colIndex < aspect.cells.length
                    ? aspect.cells[colIndex]
                    : const <PerformanceScoreCell>[],
              ),
          ]),
        );
      }
    }

    rows.addAll([
      buildRow(
        [
          const SizedBox.shrink(),
          Text(
            'Jumlah',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          ...detail.columns.map(
            (column) => Text(
              _formatScore(column.total),
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
        background: footerBg,
      ),
      buildRow(
        [
          const SizedBox.shrink(),
          Text(
            'Grade',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          ...detail.columns.map(
            (column) => column.grade == null
                ? Text(
                    '-',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  )
                : Align(
                    alignment: Alignment.centerLeft,
                    child: _GradeBadge(grade: column.grade!),
                  ),
          ),
        ],
        background: footerBg,
      ),
      buildRow(
        [
          const SizedBox.shrink(),
          Text(
            'Bobot tersimpan',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          ...detail.columns.map(
            (column) => Text(
              _formatWeight(column),
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
        background: footerBg,
      ),
      buildRow(
        [
          const SizedBox.shrink(),
          Text(
            'Jumlah × Bobot',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          ...detail.columns.map(
            (column) => Text(
              _formatScore(column.weightedTotal),
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
        background: footerBg,
      ),
    ]);

    return Table(
      columnWidths: columnWidths,
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder.all(color: borderColor, width: 1),
      children: rows,
    );
  }

  String _formatWeight(PerformanceDetailColumn column) {
    if (column.missingCategory) {
      return 'Kategori tidak tersedia';
    }
    if (column.weight == null) {
      return '-';
    }
    final weightLabel = column.weight == column.weight!.roundToDouble()
        ? column.weight!.toInt().toString()
        : column.weight!.toStringAsFixed(2);
    if (!column.active) {
      return '$weightLabel (tidak dihitung)';
    }
    final percentage = column.weightPercentage == null
        ? '-'
        : '${column.weightPercentage!.toStringAsFixed(2)}%';
    return '$weightLabel ($percentage)';
  }
}

class _AspectScoreCellWidget extends StatelessWidget {
  const _AspectScoreCellWidget({required this.entries});

  final List<PerformanceScoreCell> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return Text('-', style: Theme.of(context).textTheme.bodySmall);
    }

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var i = 0; i < entries.length; i++)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (i > 0)
                Text(', ', style: Theme.of(context).textTheme.bodySmall),
              _GradeBadge(grade: entries[i].grade ?? '-'),
              const SizedBox(width: 4),
              Text(
                _formatScore(entries[i].value),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
      ],
    );
  }
}

class _GradeBadge extends StatelessWidget {
  const _GradeBadge({required this.grade});

  final String grade;

  @override
  Widget build(BuildContext context) {
    final normalized = grade.trim().toUpperCase();
    final (Color bg, Color fg) = switch (normalized) {
      'A+' => (const Color(0xFFD7EDFF), const Color(0xFF07578D)),
      'A' => (const Color(0xFFD9F3E5), const Color(0xFF11643A)),
      'B+' => (const Color(0xFFE8F2D5), const Color(0xFF496915)),
      'B' => (const Color(0xFFFFF0C2), const Color(0xFF795300)),
      'C+' => (const Color(0xFFFFE3D4), const Color(0xFF913C12)),
      _ => (const Color(0xFFE9ECEF), const Color(0xFF414950)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        grade.trim().isEmpty ? '-' : grade.trim(),
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      color: colors.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          message,
          style: TextStyle(color: colors.onErrorContainer),
        ),
      ),
    );
  }
}

String _formatScore(double? value) {
  if (value == null) return '-';
  return value.toStringAsFixed(2);
}
