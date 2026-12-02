import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/event_calendar/event_listing.dart';
import 'package:gajanan_maharaj_sevekari/models/event.dart';

Event event(
  String title,
  DateTime start, {
  String titleMr = '',
  EventType type = EventType.other,
}) => Event(
  titleEn: title,
  titleMr: titleMr,
  startTime: Timestamp.fromDate(start),
  eventType: type,
);

List<String> titles(List<Event> events) =>
    events.map((e) => e.titleEn).toList();

void main() {
  // Mid-afternoon on Tuesday 1 Dec 2026, local time.
  final now = DateTime(2026, 12, 1, 15, 30);

  group('upcomingEvents', () {
    test('keeps events from the start of today onwards, earliest first', () {
      final events = [
        event('later', DateTime(2027, 3, 1, 9)),
        event('today evening', DateTime(2026, 12, 1, 19)),
        event('today midnight', DateTime(2026, 12, 1)),
        event('yesterday night', DateTime(2026, 11, 30, 23, 59)),
        event('tomorrow', DateTime(2026, 12, 2, 8)),
      ];

      expect(titles(upcomingEvents(events, now)), [
        'today midnight',
        'today evening',
        'tomorrow',
        'later',
      ]);
    });

    test('keeps an event that already started earlier today', () {
      final events = [event('morning aarti', DateTime(2026, 12, 1, 6))];

      expect(titles(upcomingEvents(events, now)), ['morning aarti']);
    });

    test('is empty when there are no events', () {
      expect(upcomingEvents(const [], now), isEmpty);
    });

    test('does not change the list it is given', () {
      final events = [
        event('b', DateTime(2026, 12, 5)),
        event('a', DateTime(2026, 12, 3)),
      ];

      upcomingEvents(events, now);

      expect(titles(events), ['b', 'a']);
    });
  });

  group('pastEvents', () {
    test('keeps events before today, most recent first', () {
      final events = [
        event('oldest', DateTime(2024, 1, 5)),
        event('today', DateTime(2026, 12, 1, 6)),
        event('yesterday night', DateTime(2026, 11, 30, 23, 59)),
        event('last year', DateTime(2025, 8, 20)),
        event('tomorrow', DateTime(2026, 12, 2)),
      ];

      expect(titles(pastEvents(events, now)), [
        'yesterday night',
        'last year',
        'oldest',
      ]);
    });

    test('is empty when nothing has happened yet', () {
      final events = [event('soon', DateTime(2027, 1, 1))];

      expect(pastEvents(events, now), isEmpty);
    });

    test('a day is split at local midnight, not by time of day', () {
      final nearMidnight = DateTime(2026, 12, 1, 0, 0, 30);
      final events = [
        event('just before', DateTime(2026, 11, 30, 23, 59, 59)),
        event('just after', DateTime(2026, 12, 1, 0, 0, 1)),
      ];

      expect(titles(pastEvents(events, nearMidnight)), ['just before']);
      expect(titles(upcomingEvents(events, nearMidnight)), ['just after']);
    });
  });

  group('pastEventYears', () {
    test('lists each year with past events once, newest first', () {
      final past = [
        event('a', DateTime(2025, 3, 1)),
        event('b', DateTime(2026, 2, 1)),
        event('c', DateTime(2025, 11, 1)),
        event('d', DateTime(2023, 6, 1)),
      ];

      expect(pastEventYears(past), [2026, 2025, 2023]);
    });

    test('is empty when there are no past events', () {
      expect(pastEventYears(const []), isEmpty);
    });
  });

  group('defaultPastYear', () {
    test('is the current year when it has past events', () {
      expect(defaultPastYear([2026, 2025, 2023], now), 2026);
    });

    test('is the latest year that has events when this year has none yet', () {
      final earlyJanuary = DateTime(2027, 1, 2);

      expect(defaultPastYear([2026, 2025], earlyJanuary), 2026);
    });

    test('is null when there are no past events at all', () {
      expect(defaultPastYear(const [], now), isNull);
    });
  });

  group('eventsInYear', () {
    test('keeps only that year, in the order given', () {
      final past = [
        event('c', DateTime(2026, 11, 1)),
        event('b', DateTime(2026, 2, 1)),
        event('a', DateTime(2025, 12, 31, 23, 59)),
      ];

      expect(titles(eventsInYear(past, 2026)), ['c', 'b']);
      expect(titles(eventsInYear(past, 2025)), ['a']);
      expect(eventsInYear(past, 2024), isEmpty);
    });

    test('puts the first and last moments of a year in that year', () {
      final edges = [
        event('new year', DateTime(2026, 1, 1)),
        event('new year eve', DateTime(2025, 12, 31, 23, 59, 59)),
      ];

      expect(titles(eventsInYear(edges, 2026)), ['new year']);
      expect(titles(eventsInYear(edges, 2025)), ['new year eve']);
      expect(pastEventYears(edges), [2026, 2025]);
    });
  });

  group('searchEvents', () {
    final events = [
      event('Datta Jayanti', DateTime(2026, 12, 4), titleMr: 'दत्त जयंती'),
      event('Prakat Din', DateTime(2026, 2, 18), titleMr: 'प्रकट दिन'),
    ];

    test('matches the English title in any case', () {
      expect(titles(searchEvents(events, 'DATTA')), ['Datta Jayanti']);
    });

    test('matches the Marathi title', () {
      expect(titles(searchEvents(events, 'प्रकट')), ['Prakat Din']);
    });

    test('an empty search keeps everything', () {
      expect(searchEvents(events, ''), hasLength(2));
    });

    test('no match gives an empty list', () {
      expect(searchEvents(events, 'zzz'), isEmpty);
    });

    test('ignores spaces around the search', () {
      expect(titles(searchEvents(events, '  datta ')), ['Datta Jayanti']);
    });

    test('a search of only spaces keeps everything', () {
      expect(searchEvents(events, '   '), hasLength(2));
    });

    test('does not match across the end of one title and the start of the '
        'other', () {
      final joined = [event('cd', DateTime(2026, 1, 1), titleMr: 'ab')];

      expect(searchEvents(joined, 'bc'), isEmpty);
      expect(searchEvents(joined, 'ab'), hasLength(1));
      expect(searchEvents(joined, 'cd'), hasLength(1));
    });
  });

  group('eventsOfType', () {
    final events = [
      event('aarti 1', DateTime(2026, 11, 3), type: EventType.weeklyPooja),
      event('jayanti', DateTime(2026, 10, 9), type: EventType.specialEvent),
      event('aarti 2', DateTime(2026, 10, 2), type: EventType.weeklyPooja),
      event('meeting', DateTime(2026, 9, 1)),
    ];

    test('no type keeps every event', () {
      expect(titles(eventsOfType(events, null)), [
        'aarti 1',
        'jayanti',
        'aarti 2',
        'meeting',
      ]);
    });

    test('keeps only that type, in the order given', () {
      expect(titles(eventsOfType(events, EventType.weeklyPooja)), [
        'aarti 1',
        'aarti 2',
      ]);
      expect(titles(eventsOfType(events, EventType.specialEvent)), ['jayanti']);
      expect(titles(eventsOfType(events, EventType.other)), ['meeting']);
    });

    test('a type with no events gives an empty list', () {
      final onlyAarti = [events.first];

      expect(eventsOfType(onlyAarti, EventType.specialEvent), isEmpty);
    });
  });
}
