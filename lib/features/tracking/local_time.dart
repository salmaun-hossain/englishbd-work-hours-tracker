import 'package:timezone/timezone.dart' as tz;

List<tz.TZDateTime> localTimeCandidates(tz.Location zone, DateTime wall) {
  final encoded = DateTime.utc(
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
  );
  final offsets = {-1, 0, 1}
      .map(
        (days) => zone
            .timeZone(encoded.add(Duration(days: days)).millisecondsSinceEpoch)
            .offset
            .inMilliseconds,
      )
      .toSet();
  return offsets
      .map(
        (offset) => tz.TZDateTime.fromMillisecondsSinceEpoch(
          zone,
          encoded.millisecondsSinceEpoch - offset,
        ),
      )
      .where(
        (time) =>
            time.year == wall.year &&
            time.month == wall.month &&
            time.day == wall.day &&
            time.hour == wall.hour &&
            time.minute == wall.minute,
      )
      .toList()
    ..sort();
}
