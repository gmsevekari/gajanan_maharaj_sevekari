import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/event_calendar/event_calendar_screen.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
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

  Future<void> addEvent(String title, DateTime start) =>
      firestore.collection('events').add({
        'title_en': title,
        'title_mr': title,
        'start_time': Timestamp.fromDate(start),
        'event_type': 'other',
      });

  // Tuesday 1 Dec 2026, mid-afternoon: a fixed "now" so the year rules do not
  // depend on the day the tests run.
  final fixedNow = DateTime(2026, 12, 1, 15, 30);

  Future<void> pumpScreen(
    WidgetTester tester, {
    DateTime? now,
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
            clock: () => now ?? fixedNow,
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

    testWidgets('Past lists earlier events, most recent first', (
      tester,
    ) async {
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
}
