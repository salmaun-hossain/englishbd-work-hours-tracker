import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pdf;
import 'package:timezone/timezone.dart' as tz;

import 'calculator.dart';

String csvField(String value) {
  final safe = RegExp(r'^\s*[=+\-@]|^[\t\r\n]').hasMatch(value)
      ? "'$value"
      : value;
  return '"${safe.replaceAll('"', '""')}"';
}

String minorLabel(BigInt amount) {
  final scale = BigInt.from(100);
  return '${amount ~/ scale}.${(amount % scale).toString().padLeft(2, '0')}';
}

const columns = [
  'Job',
  'Segment start',
  'Segment end',
  'Unpaid min',
  'Paid min',
  'Regular min',
  'Overtime min',
  'Hourly rate',
  'Currency',
  'Estimated gross',
];

List<List<String>> rowsForExport(List<ReportLine> report, tz.Location zone) {
  final date = DateFormat("yyyy-MM-dd'T'HH:mm:ss");
  String timestamp(int instant) {
    final local = tz.TZDateTime.fromMillisecondsSinceEpoch(zone, instant);
    final offset = local.timeZoneOffset.inMinutes;
    final hours = (offset.abs() ~/ 60).toString().padLeft(2, '0');
    final minutes = (offset.abs() % 60).toString().padLeft(2, '0');
    return '${date.format(local)}${offset < 0 ? '-' : '+'}$hours:$minutes';
  }

  String minutes(int ms) => (ms / 60000).toStringAsFixed(3);
  return [
    for (final line in report)
      [
        line.session['job_name'] as String,
        timestamp(line.start),
        timestamp(line.end),
        minutes(line.unpaidMs),
        minutes(line.paidMs),
        minutes(line.regularMs),
        minutes(line.overtimeMs),
        minorLabel(BigInt.from(line.session['rate'] as int)),
        line.currency,
        minorLabel(roundMinor(line.regularNumerator + line.overtimeNumerator)),
      ],
  ];
}

Uint8List timesheetCsv(List<ReportLine> report, tz.Location zone) {
  final rows = [
    columns,
    ...rowsForExport(report, zone),
  ].map((row) => row.map(csvField).join(',')).join('\r\n');
  return Uint8List.fromList(utf8.encode('$rows\r\n'));
}

Future<Uint8List> timesheetPdf({
  required List<ReportLine> report,
  required tz.Location zone,
  required String title,
  required String dateRange,
  String worker = '',
  String employer = '',
}) {
  final document = pdf.Document(title: title);
  final safeRows = rowsForExport(report, zone)
      .map(
        (row) => row
            .map((value) => value.replaceAll(RegExp(r'[^\x20-\x7e]'), '?'))
            .toList(),
      )
      .toList();
  String safe(String value) => value.replaceAll(RegExp(r'[^\x20-\x7e]'), '?');
  document.addPage(
    pdf.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      maxPages: 1000,
      build: (_) => [
        pdf.Header(level: 0, text: safe(title)),
        pdf.Text(safe(dateRange)),
        if (worker.isNotEmpty) pdf.Text('Worker: ${safe(worker)}'),
        if (employer.isNotEmpty)
          pdf.Text('Employer or client: ${safe(employer)}'),
        pdf.Text(
          'Generated ${DateFormat('yyyy-MM-dd HH:mm').format(tz.TZDateTime.now(zone))}',
        ),
        pdf.SizedBox(height: 12),
        pdf.Text(
          'Amounts are estimated gross earnings. Rounding individual lines can differ from report totals.',
        ),
        pdf.SizedBox(height: 12),
        pdf.TableHelper.fromTextArray(
          headers: columns,
          data: safeRows,
          cellStyle: const pdf.TextStyle(fontSize: 8),
        ),
      ],
    ),
  );
  return document.save();
}
