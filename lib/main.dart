import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/utils/locale_extensions.dart';
import 'package:gajanan_maharaj_sevekari/about_maharaj/about_maharaj_screen.dart';
import 'package:gajanan_maharaj_sevekari/aarti/aarti_screen.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/donations/donations_screen.dart';
import 'package:gajanan_maharaj_sevekari/event_calendar/event_calendar_screen.dart';
import 'package:gajanan_maharaj_sevekari/firebase_options.dart';
import 'package:gajanan_maharaj_sevekari/gallery/gallery_screen.dart';
import 'package:gajanan_maharaj_sevekari/home/home_screen.dart';
import 'package:gajanan_maharaj_sevekari/home/nityopasana_consolidated_screen.dart';
import 'package:gajanan_maharaj_sevekari/models/admin_user.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/namavali/namavali_screen.dart';
import 'package:gajanan_maharaj_sevekari/notifications/notification_manager.dart';
import 'package:gajanan_maharaj_sevekari/parayan/parayan_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/shared/gajanan_maharaj_group_screen.dart';
import 'package:gajanan_maharaj_sevekari/parayan/parayan_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/parayan/preallocated_parayan_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/models/parayan_event.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/providers/app_config_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/group_selection_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/playlist_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/group_namjap_service.dart';
import 'package:gajanan_maharaj_sevekari/providers/group_namjap_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/vaari_service.dart';
import 'package:gajanan_maharaj_sevekari/providers/vaari_provider.dart';
import 'package:gajanan_maharaj_sevekari/sankalp/sankalp_screen.dart';
import 'package:gajanan_maharaj_sevekari/providers/festival_provider.dart';
import 'package:gajanan_maharaj_sevekari/widgets/festival_overlay.dart';
import 'package:gajanan_maharaj_sevekari/settings/font_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/locale_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/settings_screen.dart';
import 'package:gajanan_maharaj_sevekari/settings/theme_provider.dart';
import 'package:gajanan_maharaj_sevekari/signups/signups_screen.dart';
import 'package:gajanan_maharaj_sevekari/signups/signups_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/signups/signup_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/signups/admin_signups_dashboard.dart';
import 'package:gajanan_maharaj_sevekari/admin/signups/admin_create_signup_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/signups/admin_signup_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/social_media/social_media_screen.dart';
import 'package:gajanan_maharaj_sevekari/splash/splash_screen.dart';
import 'package:gajanan_maharaj_sevekari/jap_mala/namjap_screen.dart';
import 'package:gajanan_maharaj_sevekari/jap_mala/individual_namjap_screen.dart';
import 'package:gajanan_maharaj_sevekari/jap_mala/group_namjap_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/jap_mala/group_namjap_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/vaari/vaari_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/vaari/vaari_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_add_group_admin_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_login_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_dashboard_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_temple_notifications_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_typo_reports_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_parayan_coordination_dashboard_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_manage_group_admins_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_parayan_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_parayan_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_gajanan_maharaj_group_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_parayan_create_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_parayan_create_with_allocation_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/group_namjap/admin_group_namjap_dashboard.dart';
import 'package:gajanan_maharaj_sevekari/admin/group_namjap/admin_group_namjap_create_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/group_namjap/admin_group_namjap_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/group_namjap/admin_group_namjap_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/vaari/admin_vaari_dashboard.dart';
import 'package:gajanan_maharaj_sevekari/admin/vaari/admin_vaari_create_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/vaari/admin_vaari_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/vaari/admin_vaari_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/notifications/user_notifications_screen.dart';
import 'package:gajanan_maharaj_sevekari/onboarding/group_selection_screen.dart';
import 'package:gajanan_maharaj_sevekari/providers/event_provider.dart';
import 'package:gajanan_maharaj_sevekari/other/favorites_screen.dart';
import 'package:gajanan_maharaj_sevekari/other/favorite_item_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/story/story_type_picker_screen.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';
import 'package:gajanan_maharaj_sevekari/utils/navigator_service.dart';
import 'package:gajanan_maharaj_sevekari/utils/deeplink_manager.dart';
import 'package:gajanan_maharaj_sevekari/shared/linked_content_screen.dart';
import 'package:gajanan_maharaj_sevekari/utils/content_link.dart';
import 'package:gajanan_maharaj_sevekari/utils/notification_service_helper.dart';
import 'package:gajanan_maharaj_sevekari/utils/group_utils.dart';
import 'package:provider/provider.dart';
import 'package:app_links/app_links.dart';
import 'dart:async';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Register background handler at the very top (must be top-level function)
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (!kIsWeb) {
    try {
      await FirebaseAppCheck.instance.activate(
        providerAndroid: kDebugMode
            ? const AndroidDebugProvider()
            : const AndroidPlayIntegrityProvider(),
        providerApple: kDebugMode
            ? const AppleDebugProvider()
            : const AppleDeviceCheckProvider(),
      );
    } catch (e) {
      debugPrint('Firebase App Check failed to activate: $e');
    }
  }

  await GoogleSignIn.instance.initialize();

  await NotificationManager.initialize(NavigatorService.navigatorKey);

  // Process any pending FCM subscriptions from previous sessions
  await NotificationServiceHelper.processOnStartup();

  final themeProvider = ThemeProvider();
  final localeProvider = LocaleProvider();
  final fontProvider = FontProvider();
  final appConfigProvider = AppConfigProvider();
  final playlistProvider = PlaylistProvider();
  final festivalProvider = FestivalProvider();
  final groupSelectionProvider = GroupSelectionProvider();

  await Future.wait([
    themeProvider.loadTheme(),
    localeProvider.loadLocale(),
    fontProvider.loadFonts(),
    appConfigProvider.loadAppConfig(),
    playlistProvider.init(),
    festivalProvider.loadFestivals(),
    groupSelectionProvider.loadPreferences(),
  ]);

  // After loading, check if we need to auto-apply a festival theme
  await themeProvider.checkAndApplyFestivalTheme(
    festivalProvider.activeFestival,
  );

  runApp(
    MultiProvider(
      providers: [
        Provider<FirebaseFirestore>.value(value: FirebaseFirestore.instance),
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider.value(value: localeProvider),
        ChangeNotifierProvider.value(value: fontProvider),
        ChangeNotifierProvider.value(value: appConfigProvider),
        ChangeNotifierProvider.value(value: playlistProvider),
        ChangeNotifierProvider(create: (_) => GroupNamjapService()),
        ChangeNotifierProxyProvider<GroupNamjapService, GroupNamjapProvider>(
          create: (context) =>
              GroupNamjapProvider(service: context.read<GroupNamjapService>()),
          update: (context, service, previous) =>
              previous ?? GroupNamjapProvider(service: service),
        ),
        Provider<VaariService>(create: (_) => VaariService()),
        ChangeNotifierProxyProvider<VaariService, VaariProvider>(
          create: (context) =>
              VaariProvider(service: context.read<VaariService>()),
          update: (context, service, previous) =>
              previous ?? VaariProvider(service: service),
        ),
        ChangeNotifierProvider.value(value: festivalProvider),
        ChangeNotifierProvider.value(value: groupSelectionProvider),
        ChangeNotifierProvider(
          create: (context) => EventProvider(
            groupSelectionProvider: context.read<GroupSelectionProvider>(),
          ),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late AppLinks _appLinks;
  StreamSubscription<Uri>? _linkSubscription;

  @override
  void initState() {
    super.initState();
    _initDeepLinks();
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  Future<void> _initDeepLinks() async {
    _appLinks = AppLinks();

    // Check initial link if app was closed
    final appLink = await _appLinks.getInitialLink();
    if (appLink != null) {
      _handleDeepLink(appLink);
    }

    // Handle link when app is in background or foreground
    _linkSubscription = _appLinks.uriLinkStream.listen((uri) {
      _handleDeepLink(uri);
    });
  }

  void _handleDeepLink(Uri uri) {
    // 0. Deduplicate links (prevents Android cold-boot double-triggers)
    if (!DeepLinkManager.shouldHandle(uri)) return;

    debugPrint('Deep Link Received: $uri');

    final contentPath = assetPathFromContentLink(uri);
    if (contentPath != null) {
      _openLinkedRoute(Routes.linkedContent, {'assetPath': contentPath});
      return;
    }

    String? id;

    const knownFeatures = ['parayan', 'namjap', 'vaari', 'signup'];

    // 1. Handle Custom Scheme: gmsevekari://parayan/ID or gmsevekari:///parayan/ID
    if (uri.scheme == 'gmsevekari') {
      if (knownFeatures.contains(uri.host) && uri.pathSegments.isNotEmpty) {
        id = uri.pathSegments.first;
      } else if (uri.pathSegments.length >= 2 &&
          knownFeatures.contains(uri.pathSegments[0])) {
        id = uri.pathSegments[1];
      }
    }
    // 2. Handle Web Links: https://gajananmaharajsevekari.org/parayan/ID,
    // /namjap/ID, or /vaari/ID
    else if (uri.pathSegments.length >= 2 &&
        knownFeatures.contains(uri.pathSegments[0])) {
      id = uri.pathSegments[1];
    }
    // 3. Handle Legacy Query Parameters: /parayan_detail?id=ID
    else if (uri.path == '/parayan_detail' ||
        uri.path.endsWith('/parayan_detail')) {
      id = uri.queryParameters['id'];
    }

    String? joinCode =
        uri.queryParameters['joinCode'] ?? uri.queryParameters['code'];

    final idRegExp = RegExp(r'^[a-zA-Z0-9_\-]+$');
    final codeRegExp = RegExp(r'^[a-zA-Z0-9]{6}$');

    if (id != null && !idRegExp.hasMatch(id)) {
      debugPrint('Deep Link: Invalid id rejected: $id');
      return;
    }
    if (joinCode != null && !codeRegExp.hasMatch(joinCode)) {
      debugPrint('Deep Link: Invalid joinCode rejected: $joinCode');
      return;
    }

    final bool isNamjap =
        uri.toString().contains('/namjap/') || uri.host == 'namjap';
    final bool isVaari =
        uri.toString().contains('/vaari/') || uri.host == 'vaari';
    final bool isSignup =
        uri.toString().contains('/signup/') || uri.host == 'signup';

    final String routeName = isVaari
        ? Routes.vaariDetail
        : isNamjap
        ? Routes.groupNamjapDetail
        : isSignup
        ? Routes.signupDetail
        : Routes.parayanDetail;

    if (id != null) {
      debugPrint(
        'Deep Link: Navigating to ${isVaari
            ? "Vaari"
            : isNamjap
            ? "Namjap"
            : isSignup
            ? "Signup"
            : "Parayan"} ID: $id with code: $joinCode',
      );
      _openLinkedRoute(routeName, {'id': id, 'joinCode': joinCode});
    }
  }

  /// Opens [routeName] now, or leaves it for the splash screen at startup.
  void _openLinkedRoute(String routeName, Map<String, String?> arguments) {
    DeepLinkManager.setPendingRoute(routeName, arguments);

    // ONLY navigate directly if the app is already past the Splash screen.
    // During startup, SplashScreen will consume the result from consumePendingRoute().
    final navState = NavigatorService.navigatorKey.currentState;
    bool isAtSplash = true;
    navState?.popUntil((route) {
      if (route.settings.name != Routes.splash) {
        isAtSplash = false;
      }
      return true;
    });

    if (navState != null && !isAtSplash) {
      _safeNavigate(routeName, arguments);
    } else {
      debugPrint(
        '[DeepLinkManager] App is starting. Deferring navigation to SplashScreen.',
      );
    }
  }

  void _safeNavigate(String routeName, dynamic arguments) {
    final state = NavigatorService.navigatorKey.currentState;
    if (state == null) {
      debugPrint('Navigator state is null, retrying in 500ms...');
      Future.delayed(const Duration(milliseconds: 500), () {
        _safeNavigate(routeName, arguments);
      });
      return;
    }
    state.pushNamed(routeName, arguments: arguments);
  }

  @override
  Widget build(BuildContext context) {
    return Consumer5<
      ThemeProvider,
      LocaleProvider,
      FontProvider,
      AppConfigProvider,
      FestivalProvider
    >(
      builder:
          (
            context,
            themeProvider,
            localeProvider,
            fontProvider,
            appConfigProvider,
            festivalProvider,
            child,
          ) {
            final isMarathi = localeProvider.locale.useMarathiContent;
            final fontFamily = isMarathi
                ? fontProvider.marathiFontFamily
                : fontProvider.englishFontFamily;

            final activePreset = themeProvider.themePreset;

            final lightTextTheme = FontProvider.getTextTheme(
              fontFamily,
              AppTheme.getTheme(
                activePreset,
                false,
                customColor: themeProvider.customColor,
              ).textTheme,
            );
            final darkTextTheme = FontProvider.getTextTheme(
              fontFamily,
              AppTheme.getTheme(
                activePreset,
                true,
                customColor: themeProvider.customColor,
              ).textTheme,
            );

            return MaterialApp(
              navigatorKey: NavigatorService.navigatorKey,
              scaffoldMessengerKey: NavigatorService.scaffoldMessengerKey,
              builder: (context, child) =>
                  FestivalOverlay(child: child ?? const SizedBox.shrink()),
              onGenerateTitle: (context) =>
                  AppLocalizations.of(context)!.appName,
              theme: AppTheme.getTheme(
                activePreset,
                false,
                customColor: themeProvider.customColor,
              ).copyWith(textTheme: lightTextTheme),
              darkTheme: AppTheme.getTheme(
                activePreset,
                true,
                customColor: themeProvider.customColor,
              ).copyWith(textTheme: darkTextTheme),
              themeMode: themeProvider.themeMode,
              locale: localeProvider.locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              initialRoute: Routes.splash,
              routes: {
                Routes.splash: (context) => const SplashScreen(),
                Routes.home: (context) => const HomeScreen(),
                Routes.calendar: (context) => const EventCalendarScreen(),
                Routes.gallery: (context) => const GalleryScreen(),
                Routes.settings: (context) => const SettingsScreen(),
                Routes.sankalp: (context) => const SankalpScreen(),
                Routes.naamjap: (context) => const NamjapScreen(),
                Routes.individualNamjap: (context) =>
                    const IndividualNamjapScreen(),
                Routes.groupNamjap: (context) {
                  final args =
                      ModalRoute.of(context)?.settings.arguments as Map?;
                  return GroupNamjapListScreen(
                    groupId: args?['groupId'],
                    groupName: args?['groupName'],
                  );
                },
                Routes.groupNamjapDetail: (context) {
                  final args = ModalRoute.of(context)?.settings.arguments;
                  String? eventId;
                  String? joinCode;

                  if (args is String) {
                    eventId = args;
                  } else if (args is Map) {
                    eventId = args['id'] as String?;
                    joinCode = args['joinCode'] as String?;
                  }

                  if (eventId == null) {
                    return const Scaffold(
                      body: Center(
                        child: Text(
                          'Error: Missing or invalid GroupNamjapDetail arguments',
                        ),
                      ),
                    );
                  }

                  return GroupNamjapDetailScreen(
                    eventId: eventId,
                    prefilledJoinCode: joinCode,
                  );
                },
                Routes.vaariList: (context) {
                  final args =
                      ModalRoute.of(context)?.settings.arguments as Map?;
                  return VaariListScreen(
                    groupId: args?['groupId'],
                    groupName: args?['groupName'],
                  );
                },
                Routes.vaariDetail: (context) {
                  final args = ModalRoute.of(context)?.settings.arguments;
                  String? eventId;
                  String? joinCode;

                  if (args is String) {
                    eventId = args;
                  } else if (args is Map) {
                    eventId = args['id'] as String?;
                    joinCode = args['joinCode'] as String?;
                  }

                  if (eventId == null) {
                    return const Scaffold(
                      body: Center(
                        child: Text(
                          'Error: Missing or invalid VaariDetail arguments',
                        ),
                      ),
                    );
                  }

                  return VaariDetailScreen(
                    eventId: eventId,
                    prefilledJoinCode: joinCode,
                  );
                },
                Routes.adminLogin: (context) => const AdminLoginScreen(),
                Routes.adminDashboard: (context) =>
                    const AdminDashboardScreen(),
                Routes.adminTempleNotifications: (context) {
                  final args = ModalRoute.of(context)?.settings.arguments;
                  if (args is! AdminUser || !args.hasRole('temple_admin')) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return const AdminTempleNotificationsScreen();
                },
                Routes.adminParayanCoordination: (context) {
                  final args = ModalRoute.of(context)?.settings.arguments;
                  if (args is! AdminUser ||
                      !args.hasAnyRole([
                        'parayan_coordinator',
                        'group_admin',
                      ])) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return AdminParayanCoordinationDashboardScreen(
                    adminUser: args,
                  );
                },
                Routes.adminCreateParayan: (context) {
                  final args = ModalRoute.of(context)?.settings.arguments;
                  if (args is! AdminUser ||
                      !args.hasAnyRole([
                        'parayan_coordinator',
                        'group_admin',
                      ])) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return AdminParayanCreateScreen(adminUser: args);
                },
                Routes.adminCreateParayanWithAllocation: (context) {
                  final args = ModalRoute.of(context)?.settings.arguments;
                  if (args is! AdminUser ||
                      !args.hasAnyRole([
                        'parayan_coordinator',
                        'group_admin',
                      ])) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return AdminParayanCreateWithAllocationScreen(
                    adminUser: args,
                  );
                },
                Routes.adminGajananMaharajGroups: (context) {
                  final args = ModalRoute.of(context)?.settings.arguments;
                  AdminUser? adminUser;
                  String? mode;
                  if (args is Map<String, dynamic>) {
                    adminUser = args['adminUser'] as AdminUser?;
                    mode = args['mode'] as String?;
                  } else if (args is AdminUser) {
                    adminUser = args;
                  }
                  if (adminUser == null) {
                    return const Scaffold(
                      body: Center(
                        child: Text('Error: Missing AdminUser arguments'),
                      ),
                    );
                  }
                  if (!adminUser.hasAnyRole([
                    'parayan_coordinator',
                    'namjap_coordinator',
                    'vaari_coordinator',
                    'signup_coordinator',
                    'group_admin',
                  ])) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return AdminGajananMaharajGroupScreen(
                    adminUser: adminUser,
                    mode: mode ?? '',
                  );
                },
                Routes.userNotifications: (context) =>
                    const UserNotificationsScreen(),
                Routes.gajananMaharajGroups: (context) =>
                    const GajananMaharajGroupScreen(),
                Routes.parayanList: (context) {
                  final args =
                      ModalRoute.of(context)?.settings.arguments as Map?;
                  return ParayanListScreen(
                    groupId: args?['groupId'],
                    groupName: args?['groupName'],
                  );
                },
                Routes.nityopasanaConsolidated: (context) =>
                    const NityopasanaConsolidatedScreen(),
                Routes.favorites: (context) => const FavoritesScreen(),
                Routes.favoriteItemList: (context) =>
                    const FavoriteItemListScreen(),
                Routes.adminTypoReports: (context) {
                  final args = ModalRoute.of(context)?.settings.arguments;
                  if (args is! AdminUser || !args.hasRole('app_developer')) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return const AdminTypoReportsScreen();
                },
                Routes.adminGroupNamjapDashboard: (context) {
                  final args = ModalRoute.of(context)?.settings.arguments;
                  AdminUser? adminUser;
                  if (args is Map<String, dynamic>) {
                    adminUser = args['adminUser'] as AdminUser?;
                  } else if (args is AdminUser) {
                    adminUser = args;
                  }
                  if (adminUser == null) {
                    return const Scaffold(
                      body: Center(
                        child: Text('Error: Missing AdminUser arguments'),
                      ),
                    );
                  }
                  if (!adminUser.hasAnyRole([
                    'namjap_coordinator',
                    'group_admin',
                  ])) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return AdminGroupNamjapDashboard(adminUser: adminUser);
                },
                Routes.adminCreateGroupNamjap: (context) {
                  final args = ModalRoute.of(context)!.settings.arguments;
                  if (args is! AdminUser ||
                      !args.hasAnyRole(['namjap_coordinator', 'group_admin'])) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return AdminGroupNamjapCreateScreen(adminUser: args);
                },
                Routes.adminVaariDashboard: (context) {
                  final args = ModalRoute.of(context)?.settings.arguments;
                  AdminUser? adminUser;
                  if (args is Map<String, dynamic>) {
                    adminUser = args['adminUser'] as AdminUser?;
                  } else if (args is AdminUser) {
                    adminUser = args;
                  }
                  if (adminUser == null) {
                    return const Scaffold(
                      body: Center(
                        child: Text('Error: Missing AdminUser arguments'),
                      ),
                    );
                  }
                  if (!adminUser.hasAnyRole([
                    'vaari_coordinator',
                    'group_admin',
                  ])) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return AdminVaariDashboard(adminUser: adminUser);
                },
                Routes.adminCreateVaari: (context) {
                  final args = ModalRoute.of(context)!.settings.arguments;
                  if (args is! AdminUser ||
                      !args.hasAnyRole(['vaari_coordinator', 'group_admin'])) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return AdminVaariCreateScreen(adminUser: args);
                },
                Routes.signupsList: (context) {
                  final args =
                      ModalRoute.of(context)?.settings.arguments as Map?;
                  return SignupsListScreen(
                    groupId: args?['groupId'],
                    groupName: args?['groupName'],
                  );
                },
                Routes.signupDetail: (context) {
                  final args = ModalRoute.of(context)?.settings.arguments;
                  String? signupId;
                  if (args is String) {
                    signupId = args;
                  } else if (args is Map) {
                    signupId =
                        args['signupId'] as String? ?? args['id'] as String?;
                  }
                  if (signupId == null) {
                    return const Scaffold(
                      body: Center(
                        child: Text('Error: Missing SignupDetail arguments'),
                      ),
                    );
                  }
                  return SignupDetailScreen(signupId: signupId);
                },
                Routes.adminSignupsDashboard: (context) {
                  final args = ModalRoute.of(context)?.settings.arguments;
                  AdminUser? adminUser;
                  if (args is Map<String, dynamic>) {
                    adminUser = args['adminUser'] as AdminUser?;
                  } else if (args is AdminUser) {
                    adminUser = args;
                  }
                  if (adminUser == null) {
                    return const Scaffold(
                      body: Center(
                        child: Text('Error: Missing AdminUser arguments'),
                      ),
                    );
                  }
                  if (!adminUser.hasAnyRole([
                    'signup_coordinator',
                    'group_admin',
                  ])) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return AdminSignupsDashboard(adminUser: adminUser);
                },
                Routes.adminCreateSignup: (context) {
                  final args = ModalRoute.of(context)!.settings.arguments;
                  if (args is! AdminUser ||
                      !args.hasAnyRole(['signup_coordinator', 'group_admin'])) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return AdminCreateSignupScreen(adminUser: args);
                },
                Routes.onboarding: (context) => const GroupSelectionScreen(),
                Routes.adminManageGroupAdmins: (context) {
                  final admin =
                      ModalRoute.of(context)!.settings.arguments as AdminUser;
                  if (!admin.hasRole('super_admin') &&
                      (!admin.hasRole('group_admin') ||
                          admin.groupId == null)) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return AdminManageGroupAdminsScreen(currentAdmin: admin);
                },
                Routes.adminAddGroupAdmin: (context) {
                  final args = ModalRoute.of(context)!.settings.arguments;
                  AdminUser? currentAdmin;
                  AdminUser? adminToEdit;
                  if (args is Map<String, dynamic>) {
                    currentAdmin = args['currentAdmin'] as AdminUser?;
                    adminToEdit = args['adminToEdit'] as AdminUser?;
                  } else if (args is AdminUser) {
                    currentAdmin = args;
                  }
                  if (currentAdmin == null) {
                    return const Scaffold(
                      body: Center(
                        child: Text('Error: Missing AdminUser arguments'),
                      ),
                    );
                  }
                  if (!currentAdmin.hasRole('super_admin') &&
                      (!currentAdmin.hasRole('group_admin') ||
                          currentAdmin.groupId == null)) {
                    return const Scaffold(
                      body: Center(child: Text('Access Denied')),
                    );
                  }
                  return AdminAddGroupAdminScreen(
                    currentAdmin: currentAdmin,
                    adminToEdit: adminToEdit,
                  );
                },
              },
              onGenerateRoute: (settings) {
                final DeityConfig? deity = settings.arguments is DeityConfig
                    ? settings.arguments as DeityConfig
                    : null;

                switch (settings.name) {
                  case Routes.aarti:
                  case Routes.aboutMaharaj:
                  case Routes.donations:
                  case Routes.signups:
                  case Routes.socialMedia:
                  case Routes.namavali:
                  case Routes.stories:
                  case Routes.songs:
                    if (deity == null) {
                      return MaterialPageRoute(
                        builder: (context) => const Scaffold(
                          body: Center(
                            child: Text('Error: Missing DeityConfig arguments'),
                          ),
                        ),
                      );
                    }
                    break;
                }

                switch (settings.name) {
                  case Routes.linkedContent:
                    final args = settings.arguments;
                    return MaterialPageRoute(
                      builder: (context) => LinkedContentScreen(
                        assetPath: args is Map ? '${args['assetPath']}' : '',
                      ),
                    );
                  case Routes.aarti:
                    return MaterialPageRoute(
                      builder: (context) => AartiScreen(deity: deity!),
                    );
                  case Routes.aboutMaharaj:
                    return MaterialPageRoute(
                      builder: (context) => AboutMaharajScreen(deity: deity!),
                    );
                  case Routes.donations:
                    return MaterialPageRoute(
                      builder: (context) => DonationsScreen(deity: deity!),
                    );
                  case Routes.signups:
                    return MaterialPageRoute(
                      builder: (context) => SignupsScreen(deity: deity!),
                    );
                  case Routes.socialMedia:
                    return MaterialPageRoute(
                      builder: (context) => SocialMediaScreen(deity: deity!),
                    );
                  case Routes.namavali:
                    return MaterialPageRoute(
                      builder: (context) => NamavaliScreen(deity: deity!),
                    );
                  case Routes.stories:
                    return MaterialPageRoute(
                      builder: (context) =>
                          StoryTypePickerScreen(deity: deity!),
                    );
                  case Routes.songs:
                    return MaterialPageRoute(
                      builder: (context) => ContentListScreen(
                        deity: deity!,
                        title: AppLocalizations.of(context)!.songTitle,
                        contentType: ContentType.song,
                        content: deity.songs!,
                      ),
                    );
                  case Routes.parayanDetail:
                    String? eventId;
                    ParayanEvent? event;
                    String? joinCode;

                    if (settings.arguments is ParayanEvent) {
                      event = settings.arguments as ParayanEvent;
                      eventId = event.id;
                    } else if (settings.arguments is Map) {
                      final args = settings.arguments as Map;
                      eventId = args['id'];
                      joinCode = args['joinCode'];
                    }

                    if (eventId != null &&
                        eventId.startsWith(GroupConstants.gunjan)) {
                      return MaterialPageRoute(
                        builder: (context) => PreallocatedParayanDetailScreen(
                          event: event,
                          eventId: eventId,
                        ),
                      );
                    }

                    if (event != null) {
                      return MaterialPageRoute(
                        builder: (context) => ParayanDetailScreen(event: event),
                      );
                    } else if (eventId != null) {
                      return MaterialPageRoute(
                        builder: (context) => ParayanDetailScreen(
                          eventId: eventId,
                          prefilledJoinCode: joinCode,
                        ),
                      );
                    }
                    return null;
                  case Routes.adminParayanDetail:
                    final event = settings.arguments as ParayanEvent;
                    return MaterialPageRoute(
                      builder: (context) =>
                          AdminParayanDetailScreen(event: event),
                    );
                  case Routes.adminParayanList:
                    final args = settings.arguments as Map<String, dynamic>;
                    return MaterialPageRoute(
                      builder: (context) => AdminParayanListScreen(
                        title: args['title'] as String,
                        statusFilter: args['statusFilter'] as String,
                        groupId: args['groupId'] as String?,
                      ),
                    );
                  case Routes.adminGroupNamjapDetail:
                    final args = settings.arguments;
                    if (args is Map<String, dynamic>) {
                      final adminUser = args['adminUser'] as AdminUser?;
                      if (adminUser == null ||
                          !adminUser.hasAnyRole([
                            'namjap_coordinator',
                            'group_admin',
                          ])) {
                        return MaterialPageRoute(
                          builder: (context) => const Scaffold(
                            body: Center(child: Text('Access Denied')),
                          ),
                        );
                      }
                      return MaterialPageRoute(
                        builder: (context) => AdminGroupNamjapDetailScreen(
                          eventId: args['eventId'] as String,
                          adminUser: args['adminUser'] as AdminUser,
                        ),
                      );
                    }
                    return MaterialPageRoute(
                      builder: (context) => const Scaffold(
                        body: Center(
                          child: Text(
                            'Error: Missing AdminGroupNamjapDetailScreen arguments',
                          ),
                        ),
                      ),
                    );
                  case Routes.adminGroupNamjapList:
                    final args = settings.arguments;
                    if (args is Map<String, dynamic>) {
                      final adminUser = args['adminUser'] as AdminUser?;
                      if (adminUser == null ||
                          !adminUser.hasAnyRole([
                            'namjap_coordinator',
                            'group_admin',
                          ])) {
                        return MaterialPageRoute(
                          builder: (context) => const Scaffold(
                            body: Center(child: Text('Access Denied')),
                          ),
                        );
                      }
                      return MaterialPageRoute(
                        builder: (context) => AdminGroupNamjapListScreen(
                          status: args['status'] as String,
                          adminUser: args['adminUser'] as AdminUser,
                        ),
                      );
                    }
                    return MaterialPageRoute(
                      builder: (context) => const Scaffold(
                        body: Center(
                          child: Text(
                            'Error: Missing AdminGroupNamjapListScreen arguments',
                          ),
                        ),
                      ),
                    );
                  case Routes.adminVaariDetail:
                    final args = settings.arguments;
                    if (args is Map<String, dynamic>) {
                      final adminUser = args['adminUser'] as AdminUser?;
                      if (adminUser == null ||
                          !adminUser.hasAnyRole([
                            'vaari_coordinator',
                            'group_admin',
                          ])) {
                        return MaterialPageRoute(
                          builder: (context) => const Scaffold(
                            body: Center(child: Text('Access Denied')),
                          ),
                        );
                      }
                      return MaterialPageRoute(
                        builder: (context) => AdminVaariDetailScreen(
                          eventId: args['eventId'] as String,
                          adminUser: args['adminUser'] as AdminUser,
                        ),
                      );
                    }
                    return MaterialPageRoute(
                      builder: (context) => const Scaffold(
                        body: Center(
                          child: Text(
                            'Error: Missing AdminVaariDetailScreen arguments',
                          ),
                        ),
                      ),
                    );
                  case Routes.adminVaariList:
                    final args = settings.arguments;
                    if (args is Map<String, dynamic>) {
                      final adminUser = args['adminUser'] as AdminUser?;
                      if (adminUser == null ||
                          !adminUser.hasAnyRole([
                            'vaari_coordinator',
                            'group_admin',
                          ])) {
                        return MaterialPageRoute(
                          builder: (context) => const Scaffold(
                            body: Center(child: Text('Access Denied')),
                          ),
                        );
                      }
                      return MaterialPageRoute(
                        builder: (context) => AdminVaariListScreen(
                          status: args['status'] as String,
                          adminUser: args['adminUser'] as AdminUser,
                        ),
                      );
                    }
                    return MaterialPageRoute(
                      builder: (context) => const Scaffold(
                        body: Center(
                          child: Text(
                            'Error: Missing AdminVaariListScreen arguments',
                          ),
                        ),
                      ),
                    );
                  case Routes.adminSignupDetail:
                    final args = settings.arguments;
                    if (args is Map<String, dynamic>) {
                      final adminUser = args['adminUser'] as AdminUser?;
                      if (adminUser == null ||
                          !adminUser.hasAnyRole([
                            'signup_coordinator',
                            'group_admin',
                          ])) {
                        return MaterialPageRoute(
                          builder: (context) => const Scaffold(
                            body: Center(child: Text('Access Denied')),
                          ),
                        );
                      }
                      return MaterialPageRoute(
                        builder: (context) => AdminSignupDetailScreen(
                          signupId: args['signupId'] as String?,
                          adminUser: args['adminUser'] as AdminUser,
                        ),
                      );
                    }
                    return MaterialPageRoute(
                      builder: (context) => const Scaffold(
                        body: Center(
                          child: Text(
                            'Error: Missing AdminSignupDetailScreen arguments',
                          ),
                        ),
                      ),
                    );
                  default:
                    return null;
                }
              },
            );
          },
    );
  }
}
