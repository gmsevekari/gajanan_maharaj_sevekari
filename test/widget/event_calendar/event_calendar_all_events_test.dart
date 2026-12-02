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

  Future<void> pumpScreen(WidgetTester tester) async {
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
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EventCalendarScreen(firestore: firestore),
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
      final now = DateTime.now();
      await addEvent('Datta Jayanti', now.add(const Duration(days: 3)));
      await addEvent('Old Utsav', now.subtract(const Duration(days: 3)));

      await pumpScreen(tester);
      await openAllEvents(tester);

      expect(find.text('Datta Jayanti'), findsOneWidget);
      expect(find.text('Old Utsav'), findsNothing);
    });

    testWidgets('searches the upcoming events by title', (tester) async {
      final now = DateTime.now();
      await addEvent('Datta Jayanti', now.add(const Duration(days: 3)));
      await addEvent('Prakat Din', now.add(const Duration(days: 5)));

      await pumpScreen(tester);
      await openAllEvents(tester);
      await tester.enterText(find.byType(TextField), 'prakat');
      await tester.pumpAndSettle();

      expect(find.text('Prakat Din'), findsOneWidget);
      expect(find.text('Datta Jayanti'), findsNothing);
    });
  });
}
