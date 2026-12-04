import 'package:flutter/material.dart';

import '../api_service.dart';
import '../models/pay_slip.dart';
import '../utils/device_file_saver.dart';

class SlipListScreen extends StatefulWidget {
  const SlipListScreen({
    required this.title,
    required this.icon,
    required this.loadSlips,
    required this.downloadPdf,
    super.key,
  });

  final String title;
  final IconData icon;
  final Future<PaySlipCollection> Function() loadSlips;
  final Future<void> Function(PaySlip) downloadPdf;

  @override
  State<SlipListScreen> createState() => _SlipListScreenState();
}

class _SlipListScreenState extends State<SlipListScreen> {
  PaySlipCollection? _slips;
  String? _error;
  String? _downloadingKey;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final slips = await widget.loadSlips();
      if (!mounted) return;
      setState(() => _slips = slips);
    } on Exception catch (error) {
      if (!mounted) return;
      setState(
        () => _error = error is ApiException
            ? error.message
            : 'Gagal memuat slip. Silakan coba lagi.',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _downloadSlip(PaySlip slip) async {
    final key = '${slip.source}:${slip.id}';
    setState(() => _downloadingKey = key);
    try {
      await widget.downloadPdf(slip);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(savedPdfSuccessMessage())),
      );
    } on Exception catch (error) {
      if (!mounted) return;
      final message = error is ApiException
          ? error.message
          : 'Gagal mengunduh PDF. Silakan coba lagi.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _downloadingKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            if (_loading && _slips == null)
              const Padding(
                padding: EdgeInsets.only(top: 100),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Card(
                color: colors.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(
                        _error!,
                        style: TextStyle(color: colors.onErrorContainer),
                      ),
                      TextButton(
                        onPressed: _loading ? null : _refresh,
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              )
            else if (_slips != null) ...[
              _SlipSection(
                title: 'Slip terbaru',
                records: _slips!.current,
                icon: widget.icon,
                downloadingKey: _downloadingKey,
                onDownload: _downloadSlip,
              ),
              const SizedBox(height: 20),
              _SlipSection(
                title: 'Slip sebelumnya',
                records: _slips!.previous,
                icon: Icons.history,
                downloadingKey: _downloadingKey,
                onDownload: _downloadSlip,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SlipSection extends StatelessWidget {
  const _SlipSection({
    required this.title,
    required this.records,
    required this.icon,
    required this.downloadingKey,
    required this.onDownload,
  });

  final String title;
  final List<PaySlip> records;
  final IconData icon;
  final String? downloadingKey;
  final Future<void> Function(PaySlip) onDownload;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (records.isNotEmpty)
                Chip(
                  label: Text('${records.length}'),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ),
        if (records.isEmpty)
          const Card(
            child: ListTile(
              leading: Icon(Icons.inbox_outlined),
              title: Text('Belum ada slip yang tersedia.'),
            ),
          )
        else
          ...records.map(
            (record) => _SlipCard(
              record: record,
              icon: icon,
              isDownloading: downloadingKey == '${record.source}:${record.id}',
              onDownload: () => onDownload(record),
            ),
          ),
      ],
    );
  }
}

class _SlipCard extends StatelessWidget {
  const _SlipCard({
    required this.record,
    required this.icon,
    required this.isDownloading,
    required this.onDownload,
  });

  final PaySlip record;
  final IconData icon;
  final bool isDownloading;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: colors.primaryContainer,
                  foregroundColor: colors.onPrimaryContainer,
                  child: Icon(icon),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.period,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      if (record.category != null)
                        Text(
                          record.category!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (record.startDate != null && record.endDate != null)
                        Text(
                          '${record.startDate} – ${record.endDate}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _Amount(label: 'Pendapatan', value: record.earnings),
                _Amount(label: 'Potongan', value: record.deductions),
                _Amount(
                  label: 'Diterima',
                  value: record.received,
                  emphasized: true,
                ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: isDownloading ? null : onDownload,
                icon: isDownloading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.download_outlined),
                label: const Text('Unduh PDF'),
              ),
            ),
            if (record.rapel != 0) ...[
              const SizedBox(height: 12),
              Text(
                'Rapel  ${_formatCurrency(record.rapel)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final double value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final style = emphasized
        ? Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.primary,
          )
        : Theme.of(context).textTheme.bodyMedium;

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 4),
          Text(_formatCurrency(value), style: style),
        ],
      ),
    );
  }
}

String _formatCurrency(double value) {
  final amount = value.round().toString();
  final grouped = amount.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => '.',
  );
  return 'Rp $grouped';
}
