import 'dart:math';

import 'package:timezone/timezone.dart' as tz;

import '../tracking/store.dart';

const hour = 3600000;

class ReportLine {
  const ReportLine({
    required this.session,
    required this.start,
    required this.end,
    required this.regularMs,
    required this.overtimeMs,
    required this.unpaidMs,
  });

  final RecordRow session;
  final int start;
  final int end;
  final int regularMs;
  final int overtimeMs;
  final int unpaidMs;

  String get currency => session['currency'] as String;
  int get paidMs => regularMs + overtimeMs;
  BigInt get regularNumerator =>
      BigInt.from(regularMs) *
      BigInt.from(session['rate'] as int) *
      BigInt.from(1000);
  BigInt get overtimeNumerator =>
      BigInt.from(overtimeMs) *
      BigInt.from(session['rate'] as int) *
      BigInt.from(session['multiplier'] as int);
}

BigInt roundMinor(BigInt numerator) {
  final denominator = BigInt.from(hour * 1000);
  return (numerator + denominator ~/ BigInt.two) ~/ denominator;
}

int epoch(DateTime time) => time.millisecondsSinceEpoch;

class _Segment {
  const _Segment(this.session, this.start, this.end, this.unpaid);
  final RecordRow session;
  final int start;
  final int end;
  final bool unpaid;
}

List<ReportLine> calculateReport({
  required List<RecordRow> sessions,
  required Map<int, List<RecordRow>> breaksBySession,
  required tz.Location zone,
  required int from,
  required int to,
  int weekStart = DateTime.monday,
}) {
  final firstDay = tz.TZDateTime.fromMillisecondsSinceEpoch(zone, from);
  final firstWeek = epoch(
    tz.TZDateTime(
      zone,
      firstDay.year,
      firstDay.month,
      firstDay.day - (firstDay.weekday - weekStart + 7) % 7,
    ),
  );
  final segments = <_Segment>[];
  for (final session in sessions) {
    final start = max(firstWeek, session['started'] as int);
    final end = min(session['ended'] as int, to);
    if (end <= start) continue;
    final unpaid = (breaksBySession[session['id']] ?? [])
        .where((entry) => entry['paid'] == 0 && entry['ended'] != null)
        .toList();
    final boundaries = <int>{start, end};
    if (from > start && from < end) boundaries.add(from);
    for (final entry in unpaid) {
      for (final point in [entry['started'] as int, entry['ended'] as int]) {
        if (point > start && point < end) boundaries.add(point);
      }
    }
    var day = tz.TZDateTime.fromMillisecondsSinceEpoch(zone, start);
    while (true) {
      day = tz.TZDateTime(zone, day.year, day.month, day.day + 1);
      if (epoch(day) >= end) break;
      boundaries.add(epoch(day));
    }
    final ordered = boundaries.toList()..sort();
    for (var i = 1; i < ordered.length; i++) {
      final a = ordered[i - 1];
      segments.add(
        _Segment(
          session,
          a,
          ordered[i],
          unpaid.any(
            (entry) =>
                a >= (entry['started'] as int) && a < (entry['ended'] as int),
          ),
        ),
      );
    }
  }
  segments.sort((a, b) {
    final byStart = a.start.compareTo(b.start);
    return byStart != 0
        ? byStart
        : (a.session['id'] as int).compareTo(b.session['id'] as int);
  });
  final daily = <(Object?, int), int>{};
  final weekly = <(Object?, int), int>{};
  final results = <ReportLine>[];
  for (final segment in segments) {
    final session = segment.session;
    final day = tz.TZDateTime.fromMillisecondsSinceEpoch(zone, segment.start);
    final midnight = tz.TZDateTime(zone, day.year, day.month, day.day);
    final week = tz.TZDateTime(
      zone,
      day.year,
      day.month,
      day.day - (day.weekday - weekStart + 7) % 7,
    );
    final dailyKey = (session['job'], epoch(midnight));
    final weeklyKey = (session['job'], epoch(week));
    final duration = segment.end - segment.start;
    var regular = 0;
    if (!segment.unpaid) {
      final dayTotal = daily[dailyKey] ?? 0;
      final weekTotal = weekly[weeklyKey] ?? 0;
      final dailyThreshold = session['daily_seconds'] as int;
      final weeklyThreshold = session['weekly_seconds'] as int;
      regular = duration;
      if (dailyThreshold > 0) {
        regular = min(regular, max(0, dailyThreshold * 1000 - dayTotal));
      }
      if (weeklyThreshold > 0) {
        regular = min(regular, max(0, weeklyThreshold * 1000 - weekTotal));
      }
      daily[dailyKey] = dayTotal + duration;
      weekly[weeklyKey] = weekTotal + duration;
    }
    if (segment.start >= from) {
      results.add(
        ReportLine(
          session: session,
          start: segment.start,
          end: segment.end,
          regularMs: regular,
          overtimeMs: segment.unpaid ? 0 : duration - regular,
          unpaidMs: segment.unpaid ? duration : 0,
        ),
      );
    }
  }
  return results;
}

String durationLabel(int milliseconds, {bool seconds = false}) {
  final duration = Duration(milliseconds: max(0, milliseconds));
  final hours = duration.inHours.toString().padLeft(2, '0');
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  if (!seconds) return '${hours}h ${minutes}m';
  return '$hours:$minutes:${duration.inSeconds.remainder(60).toString().padLeft(2, '0')}';
}
