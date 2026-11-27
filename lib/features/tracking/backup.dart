import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:timezone/timezone.dart' as tz;

import 'store.dart';

const backupLimit = 8 * 1024 * 1024;
const _tables = ['jobs', 'sessions', 'breaks'];

Future<Uint8List> createBackup(WorkStore store) => store.database.transaction((
  tx,
) async {
  final payload = jsonEncode({
    for (final table in _tables) table: await tx.query(table, orderBy: 'id'),
  });
  final bytes = Uint8List.fromList(
    utf8.encode(
      jsonEncode({
        'format': 'englishbd.workhourstracker.backup',
        'version': 2,
        'sha256': sha256.convert(utf8.encode(payload)).toString(),
        'payload': payload,
      }),
    ),
  );
  if (bytes.length > backupLimit) {
    throw StateError('This backup exceeds the 8 MB import limit.');
  }
  return bytes;
});

void validateBackup(Uint8List bytes) => _decode(bytes);

Future<void> restoreBackup(WorkStore store, Uint8List bytes) async {
  final tables = _decode(bytes);
  await store.database.transaction((tx) async {
    if (await store.active(tx) != null) {
      throw StateError('Clock out before restoring a backup.');
    }
    for (final table in _tables.reversed) {
      await tx.delete(table);
    }
    for (final table in _tables) {
      for (final row in tables[table]!) {
        await tx.insert(table, row);
      }
    }
  });
}

Map<String, List<RecordRow>> _decode(Uint8List bytes) {
  try {
    if (bytes.length > backupLimit) throw const FormatException();
    final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    final payload = envelope['payload'] as String;
    if (envelope['format'] != 'englishbd.workhourstracker.backup' ||
        !{1, 2}.contains(envelope['version']) ||
        envelope['sha256'] != sha256.convert(utf8.encode(payload)).toString()) {
      throw const FormatException();
    }
    final raw = jsonDecode(payload) as Map<String, dynamic>;
    final tables = {
      for (final table in _tables)
        table: (raw[table] as List)
            .map((row) => Map<String, Object?>.from(row as Map))
            .toList(),
    };
    final jobs = <int>{};
    for (final row in tables['jobs']!) {
      if (envelope['version'] == 1) {
        row.addAll({'employer': '', 'color': 0, 'default_paid': 0});
      }
      _string(row, 'employer', 120);
      _integer(row, 'color', max: 4);
      _integer(row, 'default_paid', max: 1);
      _only(
        row,
        'id name rate currency weekly_seconds daily_seconds multiplier archived employer color default_paid',
      );
      if (!jobs.add(_integer(row, 'id', min: 1))) throw const FormatException();
      _pay(row);
      _string(row, 'name', 120, allowEmpty: false);
      _integer(row, 'archived', max: 1);
    }
    if (jobs.isEmpty || !tables['jobs']!.any((row) => row['archived'] == 0)) {
      throw const FormatException();
    }
    final sessions = <int, (int, int)>{};
    final signatures = <(int, int, int)>{};
    for (final row in tables['sessions']!) {
      _only(
        row,
        'id job job_name rate currency weekly_seconds daily_seconds multiplier started ended zone notes source boot elapsed',
      );
      final id = _integer(row, 'id', min: 1);
      final job = _integer(row, 'job', min: 1);
      final start = _stamp(row, 'started');
      final end = _stamp(row, 'ended');
      if (sessions.containsKey(id) ||
          !jobs.contains(job) ||
          end <= start ||
          !signatures.add((job, start, end))) {
        throw const FormatException();
      }
      sessions[id] = (start, end);
      _pay(row);
      _string(row, 'job_name', 120, allowEmpty: false);
      _string(row, 'notes', 1000);
      final zone = _string(row, 'zone', 100, allowEmpty: false);
      if (zone != 'UTC') tz.getLocation(zone);
      if (!{'timer', 'manual'}.contains(row['source'])) {
        throw const FormatException();
      }
      for (final key in ['boot', 'elapsed']) {
        if (row[key] != null) _integer(row, key);
      }
    }
    final breaks = <int, List<(int, int)>>{};
    final ids = <int>{};
    for (final row in tables['breaks']!) {
      _only(row, 'id session started ended paid');
      final shift = _integer(row, 'session', min: 1);
      final session = sessions[shift];
      final start = _stamp(row, 'started');
      final end = _stamp(row, 'ended');
      if (!ids.add(_integer(row, 'id', min: 1)) ||
          session == null ||
          start < session.$1 ||
          end > session.$2 ||
          end <= start) {
        throw const FormatException();
      }
      _integer(row, 'paid', max: 1);
      (breaks[shift] ??= []).add((start, end));
    }
    for (final intervals in breaks.values) {
      intervals.sort((a, b) => a.$1.compareTo(b.$1));
      for (var i = 1; i < intervals.length; i++) {
        if (intervals[i].$1 < intervals[i - 1].$2) {
          throw const FormatException();
        }
      }
    }
    return tables;
  } catch (_) {
    throw StateError(
      'This backup is corrupt, unsupported, or contains an unfinished shift.',
    );
  }
}

void _only(RecordRow row, String keys) {
  final expected = keys.split(' ');
  if (row.length != expected.length || !expected.every(row.containsKey)) {
    throw const FormatException();
  }
}

int _integer(
  RecordRow row,
  String key, {
  int min = 0,
  int max = 9007199254740991,
}) {
  final value = row[key];
  if (value is! int || value < min || value > max) {
    throw const FormatException();
  }
  return value;
}

int _stamp(RecordRow row, String key) => _integer(row, key, max: 4133980799999);

String _string(
  RecordRow row,
  String key,
  int length, {
  bool allowEmpty = true,
}) {
  final value = row[key];
  if (value is! String ||
      value.length > length ||
      (!allowEmpty && value.trim().isEmpty)) {
    throw const FormatException();
  }
  return value;
}

void _pay(RecordRow row) {
  _integer(row, 'rate', max: 9999999999);
  _integer(row, 'weekly_seconds', max: 604800);
  _integer(row, 'daily_seconds', max: 86400);
  _integer(row, 'multiplier', min: 1000, max: 10000);
  if (!{
    'USD',
    'GBP',
    'EUR',
    'CAD',
    'AUD',
    'INR',
    'BDT',
  }.contains(row['currency'])) {
    throw const FormatException();
  }
}
