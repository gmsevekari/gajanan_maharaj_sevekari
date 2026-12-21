import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/utils/event_timezone.dart';
import 'package:gajanan_maharaj_sevekari/utils/sponsorship_slot_generator.dart';

void main() {
  group('SponsorshipSlotGenerator', () {
    test('generates Jan-Feb 2027 Sundays skipping Prakat Din (Feb 28)', () {
      final slots = SponsorshipSlotGenerator.generateSundays(
        startYear: 2027,
        startMonth: 1,
        endYear: 2027,
        endMonth: 2,
        skipDates: {'2027-02-28'},
      );

      // 5 Jan Sundays + 3 Feb Sundays = 8 Sundays * 2 sevas = 16 slots.
      expect(slots.length, 16);
      expect(
        slots.where((s) => s.seva == SponsorshipSlotGenerator.sevaVastra).length,
        8,
      );
      expect(
        slots.where((s) => s.seva == SponsorshipSlotGenerator.sevaHaar).length,
        8,
      );
      expect(
        slots.any((s) => SponsorshipSlotGenerator.slotDateKey(s) == '2027-02-28'),
        isFalse,
      );
      expect(slots.first.capacity, 1);
      expect(slots.first.suggestedAmount, 151.0);
    });

    test('handles Pacific DST transition cleanly (Jan PST vs Apr PDT)', () {
      final slots = SponsorshipSlotGenerator.generateSundays(
        startYear: 2027,
        startMonth: 1,
        endYear: 2027,
        endMonth: 4,
        includeHaar: false,
      );
      final jan3 = slots.firstWhere(
        (s) => SponsorshipSlotGenerator.slotDateKey(s) == '2027-01-03',
      );
      final apr4 = slots.firstWhere(
        (s) => SponsorshipSlotGenerator.slotDateKey(s) == '2027-04-04',
      );

      // 8:00 AM PST = 16:00 UTC; 8:00 AM PDT = 15:00 UTC.
      expect(jan3.startAt!.hour, 16);
      expect(apr4.startAt!.hour, 15);
      expect(utcToWallClock(jan3.startAt!, EventTimezone.pacific).hour, 8);
      expect(utcToWallClock(apr4.startAt!, EventTimezone.pacific).hour, 8);
    });

    test('running twice skips existing slots without creating duplicates', () {
      final firstRun = SponsorshipSlotGenerator.generateSundays(
        startYear: 2027,
        startMonth: 1,
        endYear: 2027,
        endMonth: 1,
      );
      expect(firstRun.length, 10);

      final secondRun = SponsorshipSlotGenerator.generateSundays(
        startYear: 2027,
        startMonth: 1,
        endYear: 2027,
        endMonth: 2,
        skipDates: {'2027-02-28'},
        existingSlots: firstRun,
      );
      // Only the 3 open Feb Sundays * 2 sevas = 6 new slots.
      expect(secondRun.length, 6);
    });
  });
}
