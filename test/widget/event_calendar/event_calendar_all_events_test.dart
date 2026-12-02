import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/event_calendar/event_calendar_screen.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/event.dart';
import 'package:gajanan_maharaj_sevekari/providers/festival_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/theme_provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore firestore;

  setUpAll(() async {
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('mr', null);
  });

  setUp(() => firestore = FakeFirebaseFirestore());

  Future<void> addEvent(
    String title,
    DateTime start, {
    String type = 'other',
  }) => firestore.collection('events').add({
    'title_en': title,
    'title_mr': title,
    'start_time': Timestamp.fromDate(start),
    'event_type': type,
  });

  // Tuesday 1 Dec 2026, mid-afternoon: a fixed "now" so the year rules do not
  // depend on the day the tests run.
  final fixedNow = DateTime(2026, 12, 1, 15, 30);

  Future<void> pumpScreen(
    WidgetTester tester, {
    DateTime? now,
    DateTime Function()? clock,
    Locale locale = const Locale('en'),
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<FestivalProvider>(
            create: (_) => FestivalProvider(),
          ),
          ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EventCalendarScreen(
            firestore: firestore,
            clock: clock ?? () => now ?? fixedNow,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openAllEvents(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(Tab, 'All Events'));
    await tester.pumpAndSettle();
  }

  group('All Events', () {
    testWidgets('lists upcoming events and not past ones', (tester) async {
      await addEvent('Datta Jayanti', fixedNow.add(const Duration(days: 3)));
      await addEvent('Old Utsav', fixedNow.subtract(const Duration(days: 3)));

      await pumpScreen(tester);
      await openAllEvents(tester);

      expect(find.text('Datta Jayanti'), findsOneWidget);
      expect(find.text('Old Utsav'), findsNothing);
    });

    testWidgets('searches the upcoming events by title', (tester) async {
      await addEvent('Datta Jayanti', fixedNow.add(const Duration(days: 3)));
      await addEvent('Prakat Din', fixedNow.add(const Duration(days: 5)));

      await pumpScreen(tester);
      await openAllEvents(tester);
      await tester.enterText(find.byType(TextField), 'prakat');
      await tester.pumpAndSettle();

      expect(find.text('Prakat Din'), findsOneWidget);
      expect(find.text('Datta Jayanti'), findsNothing);
    });
  });

  group('Upcoming and Past tabs', () {
    Future<void> seedYears() async {
      await addEvent('Datta Jayanti', DateTime(2026, 12, 4, 18));
      await addEvent('Early today', DateTime(2026, 12, 1, 6));
      await addEvent('Guru Pournima', DateTime(2026, 7, 29, 8));
      await addEvent('Prakat Din', DateTime(2026, 2, 18, 8));
      await addEvent('Ram Navami', DateTime(2025, 4, 6, 8));
      await addEvent('Old Utsav', DateTime(2023, 3, 3, 8));
    }

    Future<void> openPast(WidgetTester tester) async {
      await openAllEvents(tester);
      await tester.tap(find.widgetWithText(Tab, 'Past Events'));
      await tester.pumpAndSettle();
    }

    final yearDropdown = find.byKey(const Key('pastEventsYearDropdown'));

    Future<void> pickYear(WidgetTester tester, String year) async {
      await tester.tap(yearDropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text(year).last);
      await tester.pumpAndSettle();
    }

    testWidgets('All Events has an Upcoming and a Past tab', (tester) async {
      await seedYears();

      await pumpScreen(tester);
      await openAllEvents(tester);

      expect(find.widgetWithText(Tab, 'Upcoming Events'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Past Events'), findsOneWidget);
    });

    testWidgets('Upcoming is open first and shows today onwards', (
      tester,
    ) async {
      await seedYears();

      await pumpScreen(tester);
      await openAllEvents(tester);

      expect(find.text('Datta Jayanti'), findsOneWidget);
      expect(find.text('Early today'), findsOneWidget); // started this morning
      expect(find.text('Guru Pournima'), findsNothing);
      expect(yearDropdown, findsNothing); // the year filter is for Past only
    });

    testWidgets('Past lists earlier events, most recent first', (tester) async {
      await seedYears();

      await pumpScreen(tester);
      await openPast(tester);

      expect(find.text('Datta Jayanti'), findsNothing);
      expect(find.text('Early today'), findsNothing);
      final recent = tester.getTopLeft(find.text('Guru Pournima')).dy;
      final older = tester.getTopLeft(find.text('Prakat Din')).dy;
      expect(recent, lessThan(older));
    });

    testWidgets('Past opens on the current year', (tester) async {
      await seedYears();

      await pumpScreen(tester);
      await openPast(tester);

      expect(yearDropdown, findsOneWidget);
      expect(find.text('2026'), findsOneWidget);
      expect(find.text('Guru Pournima'), findsOneWidget);
      expect(find.text('Prakat Din'), findsOneWidget);
      expect(find.text('Ram Navami'), findsNothing); // 2025
    });

    testWidgets('picking another year shows that year', (tester) async {
      await seedYears();

      await pumpScreen(tester);
      await openPast(tester);
      await pickYear(tester, '2025');

      expect(find.text('Ram Navami'), findsOneWidget);
      expect(find.text('Guru Pournima'), findsNothing);
    });

    testWidgets('the year list has only years with past events, newest first', (
      tester,
    ) async {
      await seedYears();

      await pumpScreen(tester);
      await openPast(tester);

      final years = tester
          .widget<DropdownButton<int>>(yearDropdown)
          .items!
          .map((item) => (item.child as Text).data)
          .toList();
      expect(years, ['2026', '2025', '2023']);
    });

    testWidgets('early in the year, Past opens on the latest year that has '
        'events instead of an empty one', (tester) async {
      await seedYears();

      await pumpScreen(tester, now: DateTime(2027, 1, 2, 9));
      await openPast(tester);

      // 2027 has no past events yet, so it opens on 2026: its newest event is
      // at the top, and 2025 is not shown.
      expect(find.text('Datta Jayanti'), findsOneWidget);
      expect(find.text('Ram Navami'), findsNothing);
      expect(find.text('No past events'), findsNothing);
      expect(find.text('2026'), findsOneWidget);
    });

    testWidgets('searching Past looks in every year', (tester) async {
      await seedYears();

      await pumpScreen(tester);
      await openPast(tester);
      await tester.enterText(find.byType(TextField), 'ram');
      await tester.pumpAndSettle();

      expect(find.text('Ram Navami'), findsOneWidget); // from 2025
      expect(find.text('Guru Pournima'), findsNothing);
      expect(yearDropdown, findsNothing); // the search replaces the year
    });

    testWidgets('the search text carries over between the tabs', (
      tester,
    ) async {
      await seedYears();

      await pumpScreen(tester);
      await openAllEvents(tester);
      await tester.enterText(find.byType(TextField), 'datta');
      await tester.tap(find.widgetWithText(Tab, 'Past Events'));
      await tester.pumpAndSettle();

      expect(find.text('Datta Jayanti'), findsNothing); // upcoming, not past
      expect(find.text('No past events'), findsOneWidget);
    });

    testWidgets('Past says so, and has no year filter, when nothing has '
        'happened', (tester) async {
      await addEvent('Datta Jayanti', DateTime(2026, 12, 4, 18));

      await pumpScreen(tester);
      await openPast(tester);

      expect(find.text('No past events'), findsOneWidget);
      expect(yearDropdown, findsNothing);
    });

    testWidgets('Upcoming says so when nothing is coming', (tester) async {
      await addEvent('Old Utsav', DateTime(2023, 3, 3, 8));

      await pumpScreen(tester);
      await openAllEvents(tester);

      expect(find.text('No upcoming events'), findsOneWidget);
    });

    testWidgets('in Marathi the tabs and the year are in Marathi', (
      tester,
    ) async {
      await seedYears();

      await pumpScreen(tester, locale: const Locale('mr'));
      await tester.tap(find.widgetWithText(Tab, 'सर्व उत्सव'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(Tab, 'आगामी उत्सव'), findsOneWidget);

      await tester.tap(find.widgetWithText(Tab, 'मागील उत्सव'));
      await tester.pumpAndSettle();

      expect(find.text('२०२६'), findsOneWidget);
      expect(find.text('2026'), findsNothing);
    });
  });

  group('Time passing', () {
    testWidgets('an event moves from Upcoming to Past once its day is over', (
      tester,
    ) async {
      await addEvent('Early today', DateTime(2026, 12, 1, 6));
      var now = fixedNow;
      await pumpScreen(tester, clock: () => now);
      await openAllEvents(tester);
      expect(find.text('Early today'), findsOneWidget);

      now = DateTime(2026, 12, 2, 0, 5); // midnight passes, no new snapshot
      await tester.tap(find.widgetWithText(Tab, 'Past Events'));
      await tester.pumpAndSettle();
      expect(find.text('Early today'), findsOneWidget);

      await tester.tap(find.widgetWithText(Tab, 'Upcoming Events'));
      await tester.pumpAndSettle();
      expect(find.text('Early today'), findsNothing);
    });

    testWidgets('the calendar opens on the month of the injected clock', (
      tester,
    ) async {
      await pumpScreen(tester, now: DateTime(2026, 3, 10, 9));

      expect(find.text('March 2026'), findsOneWidget);
    });
  });

  group('Past events type filter', () {
    Future<void> seedTypes() async {
      await addEvent(
        'Aarti A',
        DateTime(2026, 11, 10, 18),
        type: 'weeklyPooja',
      );
      await addEvent(
        'Aarti B',
        DateTime(2026, 10, 20, 18),
        type: 'weeklyPooja',
      );
      await addEvent(
        'Prakat Din',
        DateTime(2026, 11, 20, 8),
        type: 'specialEvent',
      );
      await addEvent(
        'Ram Navami',
        DateTime(2025, 4, 6, 8),
        type: 'specialEvent',
      );
      await addEvent('Old Meeting', DateTime(2023, 3, 3, 8));
      await addEvent(
        'Datta Jayanti',
        DateTime(2026, 12, 4, 18),
        type: 'specialEvent',
      );
    }

    final typeDropdown = find.byKey(const Key('pastEventsTypeDropdown'));
    final yearDropdown = find.byKey(const Key('pastEventsYearDropdown'));

    Future<void> openPast(WidgetTester tester, {Locale? locale}) async {
      await pumpScreen(tester, locale: locale ?? const Locale('en'));
      final isMarathi = locale?.languageCode == 'mr';
      await tester.tap(
        find.widgetWithText(Tab, isMarathi ? 'सर्व उत्सव' : 'All Events'),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(Tab, isMarathi ? 'मागील उत्सव' : 'Past Events'),
      );
      await tester.pumpAndSettle();
    }

    Future<void> pick(WidgetTester tester, Finder dropdown, String text) async {
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tester.tap(find.text(text).last);
      await tester.pumpAndSettle();
    }

    List<String?> optionsOf<T>(WidgetTester tester, Finder dropdown) => tester
        .widget<DropdownButton<T>>(dropdown)
        .items!
        .map((item) => (item.child as Text).data)
        .toList();

    testWidgets('offers All types and each type that has past events', (
      tester,
    ) async {
      await seedTypes();

      await openPast(tester);

      expect(optionsOf<EventType?>(tester, typeDropdown), [
        'All types',
        'Weekly Pooja',
        'Special Events',
        'Other',
      ]);
    });

    testWidgets('leaves out a type that has no past events', (tester) async {
      await addEvent(
        'Prakat Din',
        DateTime(2026, 2, 18, 8),
        type: 'specialEvent',
      );

      await openPast(tester);

      expect(optionsOf<EventType?>(tester, typeDropdown), [
        'All types',
        'Special Events',
      ]);
    });

    testWidgets('starts on All types, showing every type', (tester) async {
      await seedTypes();

      await openPast(tester);

      expect(find.text('All types'), findsOneWidget);
      expect(find.text('Aarti A'), findsOneWidget);
      expect(find.text('Prakat Din'), findsOneWidget);
    });

    testWidgets('choosing a type shows only that type', (tester) async {
      await seedTypes();

      await openPast(tester);
      await pick(tester, typeDropdown, 'Weekly Pooja');

      expect(find.text('Aarti A'), findsOneWidget);
      expect(find.text('Aarti B'), findsOneWidget);
      expect(find.text('Prakat Din'), findsNothing);
    });

    testWidgets('the years offered follow the chosen type', (tester) async {
      await seedTypes();

      await openPast(tester);
      expect(optionsOf<int>(tester, yearDropdown), ['2026', '2025', '2023']);

      await pick(tester, typeDropdown, 'Special Events');

      expect(optionsOf<int>(tester, yearDropdown), ['2026', '2025']);
    });

    testWidgets('moves to a year that has the chosen type when the picked '
        'year has none', (tester) async {
      await seedTypes();

      await openPast(tester);
      await pick(tester, typeDropdown, 'Other'); // only 2023 has one

      expect(find.text('Old Meeting'), findsOneWidget);
      expect(optionsOf<int>(tester, yearDropdown), ['2023']);
    });

    testWidgets('keeps the type when the year changes', (tester) async {
      await seedTypes();

      await openPast(tester);
      await pick(tester, typeDropdown, 'Special Events');
      await pick(tester, yearDropdown, '2025');

      expect(find.text('Ram Navami'), findsOneWidget);
      expect(find.text('Aarti A'), findsNothing);
    });

    testWidgets('going back to All types brings every type back', (
      tester,
    ) async {
      await seedTypes();

      await openPast(tester);
      await pick(tester, typeDropdown, 'Weekly Pooja');
      await pick(tester, typeDropdown, 'All types');

      expect(find.text('Prakat Din'), findsOneWidget);
    });

    testWidgets('searching stays within the chosen type, across years', (
      tester,
    ) async {
      await seedTypes();

      await openPast(tester);
      await pick(tester, typeDropdown, 'Special Events');
      await tester.enterText(find.byType(TextField), 'ram');
      await tester.pumpAndSettle();

      expect(find.text('Ram Navami'), findsOneWidget); // from 2025
      expect(typeDropdown, findsOneWidget); // still there to change
      expect(yearDropdown, findsNothing); // the search replaces the year

      await tester.enterText(find.byType(TextField), 'aarti');
      await tester.pumpAndSettle();

      expect(find.text('Aarti A'), findsNothing); // wrong type
      expect(find.text('No past events'), findsOneWidget);
    });

    testWidgets('is only on the Past tab', (tester) async {
      await seedTypes();

      await pumpScreen(tester);
      await tester.tap(find.widgetWithText(Tab, 'All Events'));
      await tester.pumpAndSettle();

      expect(typeDropdown, findsNothing);
    });

    testWidgets('is not shown when there are no past events', (tester) async {
      await addEvent('Datta Jayanti', DateTime(2026, 12, 4, 18));

      await openPast(tester);

      expect(find.text('No past events'), findsOneWidget);
      expect(typeDropdown, findsNothing);
    });

    Future<void> deleteEvent(String title) async {
      final found = await firestore
          .collection('events')
          .where('title_en', isEqualTo: title)
          .get();
      for (final doc in found.docs) {
        await doc.reference.delete();
      }
    }

    testWidgets('goes back to All types when the chosen type loses its last '
        'past event', (tester) async {
      await seedTypes();
      await openPast(tester);
      await pick(tester, typeDropdown, 'Other');
      expect(find.text('Old Meeting'), findsOneWidget);

      await deleteEvent('Old Meeting'); // the only past "Other" event
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        tester.widget<DropdownButton<EventType?>>(typeDropdown).value,
        isNull,
      );
      expect(optionsOf<EventType?>(tester, typeDropdown), [
        'All types',
        'Weekly Pooja',
        'Special Events',
      ]);
      expect(find.text('Prakat Din'), findsOneWidget);
    });

    testWidgets('moves to the default year when the picked year loses its '
        'events', (tester) async {
      await seedTypes();
      await openPast(tester);
      await pick(tester, yearDropdown, '2025');
      expect(find.text('Ram Navami'), findsOneWidget);

      await deleteEvent('Ram Navami'); // the only 2025 event
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(optionsOf<int>(tester, yearDropdown), ['2026', '2023']);
      expect(find.text('Prakat Din'), findsOneWidget);
    });

    testWidgets('a screen reader hears each dropdown with its label', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await seedTypes();

      await openPast(tester);

      expect(tester.getSemantics(yearDropdown).label, contains('Year'));
      expect(tester.getSemantics(typeDropdown).label, contains('Type'));
      semantics.dispose();
    });

    testWidgets('has its labels in Marathi', (tester) async {
      await seedTypes();

      await openPast(tester, locale: const Locale('mr'));

      expect(find.text('प्रकार'), findsOneWidget);
      expect(find.text('सर्व प्रकार'), findsOneWidget);
      expect(optionsOf<EventType?>(tester, typeDropdown), [
        'सर्व प्रकार',
        'साप्ताहिक पूजा',
        'विशेष उत्सव',
        'इतर',
      ]);
    });
  });
}
