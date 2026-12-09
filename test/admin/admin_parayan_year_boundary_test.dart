import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_parayan_coordination_dashboard_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_parayan_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/admin_user.dart';
import 'package:gajanan_maharaj_sevekari/providers/app_config_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/festival_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/group_selection_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/parayan_service.dart';
import 'package:gajanan_maharaj_sevekari/settings/font_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/locale_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/theme_provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';
import 'package:provider/provider.dart';

class MockFirebaseFunctions extends Mock implements FirebaseFunctions {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const groupId = 'gajanan_maharaj_seattle';
  const adminUser = AdminUser(
    email: 'admin@test.com',
    roles: ['group_admin'],
    groupId: groupId,
  );
  final thisYear = DateTime.now().year;

  late FakeFirebaseFirestore firestore;
  late ParayanService service;

  setUpAll(() async {
    await initializeDateFormatting('en', null);
  });

  setUp(() {
    firestore = FakeFirebaseFirestore();
    service = ParayanService(
      firestore: firestore,
      functions: MockFirebaseFunctions(),
    );
  });

  Future<void> addParayan(
    String title,
    String status,
    DateTime start,
    DateTime end,
  ) => firestore.collection('parayan_events').add({
    'title_en': title,
    'title_mr': title,
    'description_en': '',
    'description_mr': '',
    'type': 'oneDay',
    'startDate': Timestamp.fromDate(start),
    'endDate': Timestamp.fromDate(end),
    'status': status,
    'reminderTimes': <String>[],
    'createdAt': Timestamp.now(),
    'groupId': groupId,
  });

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AppConfigProvider()),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ChangeNotifierProvider(create: (_) => FontProvider()),
          ChangeNotifierProvider(create: (_) => FestivalProvider()),
          ChangeNotifierProvider(create: (_) => GroupSelectionProvider()),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: screen,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget list(String statusFilter) => AdminParayanListScreen(
    title: 'Parayans',
    statusFilter: statusFilter,
    groupId: groupId,
    parayanService: service,
  );

  Widget dashboard() => AdminParayanCoordinationDashboardScreen(
    adminUser: adminUser,
    parayanService: service,
  );

  group('AdminParayanListScreen', () {
    testWidgets('lists the upcoming parayans of this year', (tester) async {
      await addParayan(
        'Guru Pushya',
        'upcoming',
        DateTime(thisYear, 12, 30),
        DateTime(thisYear, 12, 30),
      );

      await pumpScreen(tester, list('upcoming'));

      expect(find.text('Guru Pushya'), findsOneWidget);
    });

    testWidgets('lists an upcoming parayan that starts next year', (
      tester,
    ) async {
      await addParayan(
        'Next January',
        'upcoming',
        DateTime(thisYear + 1, 1, 15),
        DateTime(thisYear + 1, 1, 15),
      );

      await pumpScreen(tester, list('upcoming'));

      expect(find.text('Next January'), findsOneWidget);
    });

    testWidgets('leaves out an upcoming parayan from a past year', (
      tester,
    ) async {
      await addParayan(
        'Stale upcoming',
        'upcoming',
        DateTime(thisYear - 1, 6, 1),
        DateTime(thisYear - 1, 6, 1),
      );

      await pumpScreen(tester, list('upcoming'));

      expect(find.text('Stale upcoming'), findsNothing);
    });
  });

  group('AdminParayanCoordinationDashboardScreen', () {
    testWidgets('shows an ongoing parayan of this year', (tester) async {
      await addParayan(
        'Three Day Parayan',
        'ongoing',
        DateTime(thisYear, 6, 1),
        DateTime(thisYear, 6, 3),
      );

      await pumpScreen(tester, dashboard());

      expect(find.text('Three Day Parayan'), findsOneWidget);
    });

    testWidgets('keeps an ongoing parayan that began last year and runs into '
        'this one', (tester) async {
      await addParayan(
        'Across New Year',
        'ongoing',
        DateTime(thisYear - 1, 12, 30),
        DateTime(thisYear, 1, 2),
      );

      await pumpScreen(tester, dashboard());

      expect(find.text('Across New Year'), findsOneWidget);
    });

    testWidgets('shows an enrolling parayan that starts next year', (
      tester,
    ) async {
      await addParayan(
        'Enrolling for January',
        'enrolling',
        DateTime(thisYear + 1, 1, 15),
        DateTime(thisYear + 1, 1, 17),
      );

      await pumpScreen(tester, dashboard());

      expect(find.text('Enrolling for January'), findsOneWidget);
    });

    testWidgets('leaves out an active parayan from a past year', (
      tester,
    ) async {
      await addParayan(
        'Stale ongoing',
        'ongoing',
        DateTime(thisYear - 2, 3, 1),
        DateTime(thisYear - 2, 3, 3),
      );

      await pumpScreen(tester, dashboard());

      expect(find.text('Stale ongoing'), findsNothing);
    });
  });
}
