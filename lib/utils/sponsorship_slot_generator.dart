import 'package:gajanan_maharaj_sevekari/models/event.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_slot.dart';
import 'package:gajanan_maharaj_sevekari/utils/event_timezone.dart';

/// Generates weekly Sunday sponsorship [SignupSlot]s (Vastra and/or Haar)
/// across a month range, handling Pacific DST via [wallClockToUtc] and
/// skipping specified dates or slots that already exist.
class SponsorshipSlotGenerator {
  SponsorshipSlotGenerator._();

  static const String sevaVastra = 'vastra';
  static const String sevaHaar = 'haar';

  static const List<String> _marathiDigits = [
    '०',
    '१',
    '२',
    '३',
    '४',
    '५',
    '६',
    '७',
    '८',
    '९',
  ];

  static String _toMarathiNum(int n) =>
      n.toString().split('').map((c) => _marathiDigits[int.parse(c)]).join();

  /// Generates weekly Sunday Prasad slots (`slotsPerSunday` slots per Sunday,
  /// default 3) between `[startYear, startMonth]` and `[endYear, endMonth]`
  /// inclusive, skipping dates in [skipDates] and avoiding duplicates.
  static List<SignupSlot> generatePrasadSundays({
    required int startYear,
    required int startMonth,
    required int endYear,
    required int endMonth,
    int slotsPerSunday = 3,
    int startHour = 10,
    int startMinute = 0,
    int endHour = 13,
    int endMinute = 0,
    String timezone = EventTimezone.pacific,
    Set<String> skipDates = const {},
    List<SignupSlot> existingSlots = const [],
    DateTime? now,
  }) {
    final createdAt = now ?? DateTime.now();
    final existingKeys = <String>{};
    var nextSortOrder = 0;

    for (final slot in existingSlots) {
      if (slot.sortOrder >= nextSortOrder) {
        nextSortOrder = slot.sortOrder + 1;
      }
      final dateKey = slotDateKey(slot);
      if (dateKey != null && slot.seva != null) {
        existingKeys.add('${dateKey}_${slot.seva}');
      }
    }

    final result = <SignupSlot>[];
    var year = startYear;
    var month = startMonth;

    while (year < endYear || (year == endYear && month <= endMonth)) {
      var day = 1;
      while (true) {
        final probe = DateTime.utc(year, month, day);
        if (probe.month != month) break;

        if (probe.weekday == DateTime.sunday) {
          final dateKey = formatDateKey(year, month, day);
          if (!skipDates.contains(dateKey)) {
            final startAt = wallClockToUtc(
              year: year,
              month: month,
              day: day,
              hour: startHour,
              minute: startMinute,
              timezone: timezone,
            );
            final endAt = wallClockToUtc(
              year: year,
              month: month,
              day: day,
              hour: endHour,
              minute: endMinute,
              timezone: timezone,
            );

            for (var i = 1; i <= slotsPerSunday; i++) {
              final sevaKey = 'prasad_$i';
              if (!existingKeys.contains('${dateKey}_$sevaKey')) {
                result.add(
                  SignupSlot(
                    labelEn: 'Prasad Slot $i',
                    labelMr: 'प्रसाद स्लॉट ${_toMarathiNum(i)}',
                    startAt: startAt,
                    endAt: endAt,
                    timezone: timezone,
                    capacity: 1,
                    sortOrder: nextSortOrder++,
                    createdAt: createdAt,
                    seva: sevaKey,
                  ),
                );
                existingKeys.add('${dateKey}_$sevaKey');
              }
            }
          }
        }
        day++;
      }

      month++;
      if (month > 12) {
        month = 1;
        year++;
      }
    }

    return result;
  }

  static String formatDateKey(int year, int month, int day) {
    final y = year.toString().padLeft(4, '0');
    final m = month.toString().padLeft(2, '0');
    final d = day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String formatMonthKey(int year, int month) {
    final y = year.toString().padLeft(4, '0');
    final m = month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  /// Extracts the `YYYY-MM-DD` wall-clock date key of [slot] in its timezone,
  /// or `null` for an undated slot.
  static String? slotDateKey(SignupSlot slot) {
    if (slot.startAt == null) return null;
    final wall = utcToWallClock(slot.startAt!, slot.timezone);
    return formatDateKey(wall.year, wall.month, wall.day);
  }

  /// Extracts the `YYYY-MM` wall-clock month key of [slot] in its timezone,
  /// or `null` for an undated slot.
  static String? slotMonthKey(SignupSlot slot) {
    if (slot.startAt == null) return null;
    final wall = utcToWallClock(slot.startAt!, slot.timezone);
    return formatMonthKey(wall.year, wall.month);
  }

  /// Derives blocked Sunday dates (`YYYY-MM-DD` -> event title) from Firestore
  /// [Event] records where `eventType == EventType.specialEvent`.
  ///
  /// Any Sunday falling within `[startTime, endTime]` (in [timezone]) is
  /// blocked, and any Saturday special event also blocks the immediately
  /// following Sunday (e.g., Saturday Prakat Din blocks Sunday Vastra/Haar).
  static Map<String, String> blockedSundaysFromEvents(
    Iterable<Event> events, {
    String timezone = EventTimezone.pacific,
  }) {
    final blocked = <String, String>{};
    for (final event in events) {
      if (event.eventType != EventType.specialEvent) continue;
      final label = event.titleEn.trim().isNotEmpty
          ? event.titleEn.trim()
          : event.titleMr.trim();
      final reason = label.isNotEmpty ? label : 'Special Event';

      final startWall = utcToWallClock(event.startTime.toDate(), timezone);
      final endWall = event.endTime != null
          ? utcToWallClock(event.endTime!.toDate(), timezone)
          : startWall;

      var cursor = DateTime.utc(startWall.year, startWall.month, startWall.day);
      final last = DateTime.utc(endWall.year, endWall.month, endWall.day);
      var steps = 0;
      while (!cursor.isAfter(last) && steps < 60) {
        if (cursor.weekday == DateTime.sunday) {
          final key = formatDateKey(cursor.year, cursor.month, cursor.day);
          blocked.putIfAbsent(key, () => reason);
        } else if (cursor.weekday == DateTime.saturday) {
          final nextSun = cursor.add(const Duration(days: 1));
          final key = formatDateKey(nextSun.year, nextSun.month, nextSun.day);
          blocked.putIfAbsent(key, () => reason);
        }
        cursor = cursor.add(const Duration(days: 1));
        steps++;
      }
    }
    return blocked;
  }

  /// Generates new weekly Sunday slots between `[startYear, startMonth]` and
  /// `[endYear, endMonth]` inclusive.
  ///
  /// - Dates in [skipDates] (`YYYY-MM-DD`) are skipped.
  /// - Slots matching an already-present `(dateKey, seva)` in [existingSlots]
  ///   are skipped so running the generator twice never creates duplicates.
  static List<SignupSlot> generateSundays({
    required int startYear,
    required int startMonth,
    required int endYear,
    required int endMonth,
    bool includeVastra = true,
    bool includeHaar = true,
    double vastraAmount = 151.0,
    double haarAmount = 101.0,
    int startHour = 8,
    int startMinute = 0,
    int endHour = 11,
    int endMinute = 0,
    String timezone = EventTimezone.pacific,
    Set<String> skipDates = const {},
    List<SignupSlot> existingSlots = const [],
    DateTime? now,
  }) {
    final createdAt = now ?? DateTime.now();
    final existingKeys = <String>{};
    var nextSortOrder = 0;

    for (final slot in existingSlots) {
      if (slot.sortOrder >= nextSortOrder) {
        nextSortOrder = slot.sortOrder + 1;
      }
      final dateKey = slotDateKey(slot);
      if (dateKey != null && slot.seva != null) {
        existingKeys.add('${dateKey}_${slot.seva}');
      }
    }

    final result = <SignupSlot>[];
    var year = startYear;
    var month = startMonth;

    while (year < endYear || (year == endYear && month <= endMonth)) {
      var day = 1;
      while (true) {
        final probe = DateTime.utc(year, month, day);
        if (probe.month != month) break;

        if (probe.weekday == DateTime.sunday) {
          final dateKey = formatDateKey(year, month, day);
          if (!skipDates.contains(dateKey)) {
            final startAt = wallClockToUtc(
              year: year,
              month: month,
              day: day,
              hour: startHour,
              minute: startMinute,
              timezone: timezone,
            );
            final endAt = wallClockToUtc(
              year: year,
              month: month,
              day: day,
              hour: endHour,
              minute: endMinute,
              timezone: timezone,
            );

            if (includeVastra &&
                !existingKeys.contains('${dateKey}_$sevaVastra')) {
              result.add(
                SignupSlot(
                  labelEn: 'Maharaj & Vitthal Rakhumai Vastra Set',
                  labelMr: 'महाराज व विठ्ठल रखुमाई वस्त्र सेट',
                  startAt: startAt,
                  endAt: endAt,
                  timezone: timezone,
                  capacity: 1,
                  suggestedAmount: vastraAmount,
                  sortOrder: nextSortOrder++,
                  createdAt: createdAt,
                  seva: sevaVastra,
                ),
              );
              existingKeys.add('${dateKey}_$sevaVastra');
            }

            if (includeHaar && !existingKeys.contains('${dateKey}_$sevaHaar')) {
              result.add(
                SignupSlot(
                  labelEn: 'Maharaj & Vitthal Rakhumai Haar',
                  labelMr: 'महाराज व विठ्ठल रखुमाई हार',
                  startAt: startAt,
                  endAt: endAt,
                  timezone: timezone,
                  capacity: 1,
                  suggestedAmount: haarAmount,
                  sortOrder: nextSortOrder++,
                  createdAt: createdAt,
                  seva: sevaHaar,
                ),
              );
              existingKeys.add('${dateKey}_$sevaHaar');
            }
          }
        }
        day++;
      }

      month++;
      if (month > 12) {
        month = 1;
        year++;
      }
    }

    return result;
  }
}
