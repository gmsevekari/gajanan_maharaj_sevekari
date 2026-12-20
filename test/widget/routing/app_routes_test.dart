/// Pins which screen each route opens, and what it does with bad arguments.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/main.dart';
import 'package:gajanan_maharaj_sevekari/models/admin_user.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/models/parayan_event.dart';
import 'package:gajanan_maharaj_sevekari/parayan/parayan_type.dart';
import 'package:gajanan_maharaj_sevekari/providers/app_config_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/festival_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/font_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/locale_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/theme_provider.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _messages = MethodChannel('com.llfbandit.app_links/messages');
const _events = EventChannel('com.llfbandit.app_links/events');
const _denied = 'Access Denied';
const _noAdmin = 'Error: Missing AdminUser arguments';

const _outsider = AdminUser(email: 'a@b.c', roles: ['nobody']);
AdminUser _admin(String role) => AdminUser(email: 'a@b.c', roles: [role]);

final _deity = DeityConfig.fromJson(const <String, dynamic>{
  'id': 'd',
  'name_en': 'D',
  'name_mr': 'D',
  'nityopasana': <String, dynamic>{},
  'songs': <String, dynamic>{
    'textResourceDirectory': 't',
    'imageResourceDirectory': 'i',
    'files': <dynamic>[],
  },
});

/// The app's own MaterialApp, read once and then dropped.
Future<MaterialApp> _materialApp(WidgetTester tester) async {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_messages, (_) async => null);
  messenger.setMockStreamHandler(
    _events,
    MockStreamHandler.inline(onListen: (_, _) {}),
  );
  addTearDown(() {
    messenger.setMockMethodCallHandler(_messages, null);
    messenger.setMockStreamHandler(_events, null);
  });
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => FontProvider()),
        ChangeNotifierProvider(create: (_) => AppConfigProvider()),
        ChangeNotifierProvider(create: (_) => FestivalProvider()),
      ],
      child: const MyApp(),
    ),
  );
  final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
  return app;
}

/// Runs [builder] for a route opened with [arguments], without mounting the
/// screen it returns.
Future<Widget> _build(
  WidgetTester tester,
  WidgetBuilder builder,
  Object? arguments,
) async {
  late Widget built;
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        settings: RouteSettings(arguments: arguments),
        builder: (context) {
          built = builder(context);
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  await tester.pump();
  return built;
}

/// The screen's type name, or the text of an error page.
String _describe(Widget widget) {
  if (widget case Scaffold(body: Center(child: Text(:final data?)))) {
    return data;
  }
  return widget.runtimeType.toString();
}

typedef _Case = (String route, Object? arguments, String expected);

List<_Case> _adminCases(
  String route,
  String screen, {
  required List<String> roles,
  Object? Function(AdminUser) args = _asIs,
  Object? missing,
  String missingMessage = _denied,
}) => [
  for (final role in [...roles, 'super_admin'])
    (route, args(_admin(role)), screen),
  (route, args(_outsider), _denied),
  (route, missing, missingMessage),
];

Object? _asIs(AdminUser admin) => admin;
Object? _inMap(AdminUser admin) => <String, dynamic>{
  'adminUser': admin,
  'eventId': 'e',
  'status': 's',
  'signupId': 'x',
};

final List<_Case> _named = [
  (Routes.splash, null, 'SplashScreen'),
  (Routes.home, null, 'HomeScreen'),
  (Routes.calendar, null, 'EventCalendarScreen'),
  (Routes.gallery, null, 'GalleryScreen'),
  (Routes.settings, null, 'SettingsScreen'),
  (Routes.sankalp, null, 'SankalpScreen'),
  (Routes.naamjap, null, 'NamjapScreen'),
  (Routes.individualNamjap, null, 'IndividualNamjapScreen'),
  (Routes.groupNamjap, null, 'GroupNamjapListScreen'),
  (Routes.groupNamjapDetail, 'e', 'GroupNamjapDetailScreen'),
  (Routes.groupNamjapDetail, {'id': 'e'}, 'GroupNamjapDetailScreen'),
  (
    Routes.groupNamjapDetail,
    null,
    'Error: Missing or invalid GroupNamjapDetail arguments',
  ),
  (Routes.vaariList, null, 'VaariListScreen'),
  (Routes.vaariDetail, 'e', 'VaariDetailScreen'),
  (Routes.vaariDetail, {'id': 'e'}, 'VaariDetailScreen'),
  (Routes.vaariDetail, null, 'Error: Missing or invalid VaariDetail arguments'),
  (Routes.adminLogin, null, 'AdminLoginScreen'),
  (Routes.adminDashboard, null, 'AdminDashboardScreen'),
  ..._adminCases(
    Routes.adminTempleNotifications,
    'AdminTempleNotificationsScreen',
    roles: ['temple_admin'],
  ),
  ..._adminCases(
    Routes.adminParayanCoordination,
    'AdminParayanCoordinationDashboardScreen',
    roles: ['parayan_coordinator', 'group_admin'],
  ),
  ..._adminCases(
    Routes.adminCreateParayan,
    'AdminParayanCreateScreen',
    roles: ['parayan_coordinator', 'group_admin'],
  ),
  ..._adminCases(
    Routes.adminCreateParayanWithAllocation,
    'AdminParayanCreateWithAllocationScreen',
    roles: ['parayan_coordinator', 'group_admin'],
  ),
  for (final args in [_asIs, _inMap])
    ..._adminCases(
      Routes.adminGajananMaharajGroups,
      'AdminGajananMaharajGroupScreen',
      roles: [
        'parayan_coordinator',
        'namjap_coordinator',
        'vaari_coordinator',
        'signup_coordinator',
        'group_admin',
      ],
      args: args,
      missingMessage: _noAdmin,
    ),
  (Routes.userNotifications, null, 'UserNotificationsScreen'),
  (Routes.gajananMaharajGroups, null, 'GajananMaharajGroupScreen'),
  (Routes.parayanList, null, 'ParayanListScreen'),
  (Routes.nityopasanaConsolidated, null, 'NityopasanaConsolidatedScreen'),
  (Routes.favorites, null, 'FavoritesScreen'),
  (Routes.favoriteItemList, null, 'FavoriteItemListScreen'),
  ..._adminCases(
    Routes.adminTypoReports,
    'AdminTypoReportsScreen',
    roles: ['app_developer'],
  ),
  for (final args in [_asIs, _inMap]) ...[
    ..._adminCases(
      Routes.adminGroupNamjapDashboard,
      'AdminGroupNamjapDashboard',
      roles: ['namjap_coordinator', 'group_admin'],
      args: args,
      missingMessage: _noAdmin,
    ),
    ..._adminCases(
      Routes.adminVaariDashboard,
      'AdminVaariDashboard',
      roles: ['vaari_coordinator', 'group_admin'],
      args: args,
      missingMessage: _noAdmin,
    ),
    ..._adminCases(
      Routes.adminSignupsDashboard,
      'AdminSignupsDashboard',
      roles: ['signup_coordinator', 'group_admin'],
      args: args,
      missingMessage: _noAdmin,
    ),
  ],
  ..._adminCases(
    Routes.adminCreateGroupNamjap,
    'AdminGroupNamjapCreateScreen',
    roles: ['namjap_coordinator', 'group_admin'],
  ),
  ..._adminCases(
    Routes.adminCreateVaari,
    'AdminVaariCreateScreen',
    roles: ['vaari_coordinator', 'group_admin'],
  ),
  ..._adminCases(
    Routes.adminCreateSignup,
    'AdminCreateSignupScreen',
    roles: ['signup_coordinator', 'group_admin'],
  ),
  (Routes.signupsList, null, 'SignupsListScreen'),
  (Routes.signupDetail, 'x', 'SignupDetailScreen'),
  (Routes.signupDetail, {'signupId': 'x'}, 'SignupDetailScreen'),
  (Routes.signupDetail, {'id': 'x'}, 'SignupDetailScreen'),
  (Routes.signupDetail, null, 'Error: Missing SignupDetail arguments'),
  (Routes.onboarding, null, 'GroupSelectionScreen'),
  (
    Routes.adminManageGroupAdmins,
    _admin('super_admin'),
    'AdminManageGroupAdminsScreen',
  ),
  (
    Routes.adminManageGroupAdmins,
    const AdminUser(email: 'a@b.c', roles: ['group_admin'], groupId: 'g'),
    'AdminManageGroupAdminsScreen',
  ),
  (Routes.adminManageGroupAdmins, _admin('group_admin'), _denied),
  (Routes.adminManageGroupAdmins, _outsider, _denied),
  (
    Routes.adminAddGroupAdmin,
    _admin('super_admin'),
    'AdminAddGroupAdminScreen',
  ),
  (
    Routes.adminAddGroupAdmin,
    <String, dynamic>{
      'currentAdmin': const AdminUser(
        email: 'a@b.c',
        roles: ['group_admin'],
        groupId: 'g',
      ),
    },
    'AdminAddGroupAdminScreen',
  ),
  (Routes.adminAddGroupAdmin, _admin('group_admin'), _denied),
  (Routes.adminAddGroupAdmin, null, _noAdmin),
];

final _event = ParayanEvent(
  id: 'e',
  titleEn: 'T',
  titleMr: 'T',
  descriptionEn: '',
  descriptionMr: '',
  type: ParayanType.oneDay,
  startDate: DateTime(2026),
  endDate: DateTime(2026),
  status: 'upcoming',
  reminderTimes: const [],
  createdAt: DateTime(2026),
  groupId: 'g',
);

final List<_Case> _generated = [
  (Routes.linkedContent, {'assetPath': 'p'}, 'LinkedContentScreen'),
  (Routes.linkedContent, null, 'LinkedContentScreen'),
  (Routes.aarti, _deity, 'AartiScreen'),
  (Routes.aboutMaharaj, _deity, 'AboutMaharajScreen'),
  (Routes.donations, _deity, 'DonationsScreen'),
  (Routes.signups, _deity, 'SignupsScreen'),
  (Routes.socialMedia, _deity, 'SocialMediaScreen'),
  (Routes.namavali, _deity, 'NamavaliScreen'),
  (Routes.stories, _deity, 'StoryTypePickerScreen'),
  (Routes.songs, _deity, 'ContentListScreen'),
  for (final route in [
    Routes.aarti,
    Routes.aboutMaharaj,
    Routes.donations,
    Routes.signups,
    Routes.socialMedia,
    Routes.namavali,
    Routes.stories,
    Routes.songs,
  ])
    (route, null, 'Error: Missing DeityConfig arguments'),
  (
    Routes.parayanDetail,
    {'id': 'gajanan_gunjan-x'},
    'PreallocatedParayanDetailScreen',
  ),
  (Routes.parayanDetail, {'id': 'seattle-x'}, 'ParayanDetailScreen'),
  (Routes.parayanDetail, _event, 'ParayanDetailScreen'),
  (Routes.adminParayanDetail, _event, 'AdminParayanDetailScreen'),
  (
    Routes.adminParayanList,
    <String, dynamic>{'title': 't', 'statusFilter': 's'},
    'AdminParayanListScreen',
  ),
  for (final (route, screen, roles) in [
    (
      Routes.adminGroupNamjapDetail,
      'AdminGroupNamjapDetailScreen',
      ['namjap_coordinator', 'group_admin'],
    ),
    (
      Routes.adminGroupNamjapList,
      'AdminGroupNamjapListScreen',
      ['namjap_coordinator', 'group_admin'],
    ),
    (
      Routes.adminVaariDetail,
      'AdminVaariDetailScreen',
      ['vaari_coordinator', 'group_admin'],
    ),
    (
      Routes.adminVaariList,
      'AdminVaariListScreen',
      ['vaari_coordinator', 'group_admin'],
    ),
    (
      Routes.adminSignupDetail,
      'AdminSignupDetailScreen',
      ['signup_coordinator', 'group_admin'],
    ),
  ])
    ..._adminCases(
      route,
      screen,
      roles: roles,
      args: _inMap,
      missingMessage: 'Error: Missing $screen arguments',
    ),
];

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('every named route opens its screen', (tester) async {
    final app = await _materialApp(tester);
    final routes = app.routes!;

    for (final (route, arguments, expected) in _named) {
      final built = await _build(tester, routes[route]!, arguments);
      expect(_describe(built), expected, reason: '$route with $arguments');
    }
    expect({for (final c in _named) c.$1}, routes.keys.toSet());
  });

  testWidgets('every generated route opens its screen', (tester) async {
    final app = await _materialApp(tester);

    for (final (route, arguments, expected) in _generated) {
      final generated =
          app.onGenerateRoute!(
                RouteSettings(name: route, arguments: arguments),
              )!
              as MaterialPageRoute<dynamic>;
      final built = await _build(tester, generated.builder, arguments);
      expect(_describe(built), expected, reason: '$route with $arguments');
    }
  });

  testWidgets('gives nothing for a route it does not know', (tester) async {
    final app = await _materialApp(tester);

    expect(app.onGenerateRoute!(const RouteSettings(name: '/nope')), isNull);
    expect(
      app.onGenerateRoute!(const RouteSettings(name: Routes.parayanDetail)),
      isNull,
    );
  });
}
