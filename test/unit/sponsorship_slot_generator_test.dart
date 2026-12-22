import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/models/event.dart';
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

    test('blockedSundaysFromEvents maps Saturday & multi-day special events', () {
      final events = [
        Event(
          titleEn: 'Gajanan Maharaj Prakat Din',
          titleMr: 'गजानन महाराज प्रकट दिन',
          eventType: EventType.specialEvent,
          startTime: Timestamp.fromDate(DateTime.utc(2027, 2, 27, 18, 0)),
          endTime: Timestamp.fromDate(DateTime.utc(2027, 2, 27, 22, 0)),
        ),
        Event(
          titleEn: 'Rukmini Mata Seva',
          titleMr: 'रुक्मिणी माता सेवा',
          eventType: EventType.specialEvent,
          startTime: Timestamp.fromDate(DateTime.utc(2027, 9, 30, 17, 0)),
          endTime: Timestamp.fromDate(DateTime.utc(2027, 10, 9, 3, 0)),
        ),
        Event(
          titleEn: 'Akshay Tritiya Celebration',
          titleMr: 'अक्षय तृतीया उत्सव',
          eventType: EventType.specialEvent,
          startTime: Timestamp.fromDate(DateTime.utc(2027, 5, 9, 17, 0)),
          endTime: Timestamp.fromDate(DateTime.utc(2027, 5, 9, 23, 0)),
        ),
        Event(
          titleEn: 'Weekly Pooja',
          titleMr: 'साप्ताहिक पूजा',
          eventType: EventType.weeklyPooja,
          startTime: Timestamp.fromDate(DateTime.utc(2027, 1, 10, 18, 0)),
          endTime: Timestamp.fromDate(DateTime.utc(2027, 1, 10, 20, 0)),
        ),
      ];

      final blocked = SponsorshipSlotGenerator.blockedSundaysFromEvents(events);
      expect(blocked, {
        '2027-02-28': 'Gajanan Maharaj Prakat Din',
        '2027-10-03': 'Rukmini Mata Seva',
        '2027-05-09': 'Akshay Tritiya Celebration',
      });
    });

    test('generatePrasadSundays creates 3 slots per non-blocked Sunday for 2027', () {
      const skip2027 = {
        '2027-02-28',
        '2027-04-11',
        '2027-05-09',
        '2027-07-11',
        '2027-09-12',
        '2027-10-03',
        '2027-10-24',
        '2027-11-14',
        '2027-12-12',
      };
      final slots = SponsorshipSlotGenerator.generatePrasadSundays(
        startYear: 2027,
        startMonth: 1,
        endYear: 2027,
        endMonth: 12,
        skipDates: skip2027,
      );
      // 52 Sundays in 2027 - 9 special event Sundays = 43 * 3 = 129 slots.
      expect(slots.length, 129);
      expect(slots.first.seva, 'prasad_1');
      expect(slots.first.labelEn, 'Prasad Slot 1');
      expect(slots.first.capacity, 1);
      expect(
        slots.any((s) => skip2027.contains(SponsorshipSlotGenerator.slotDateKey(s))),
        isFalse,
      );
      // Re-running creates zero duplicates.
      final rerun = SponsorshipSlotGenerator.generatePrasadSundays(
        startYear: 2027,
        startMonth: 1,
        endYear: 2027,
        endMonth: 12,
        skipDates: skip2027,
        existingSlots: slots,
      );
      expect(rerun, isEmpty);
    });
  });
}
