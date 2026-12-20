import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/utils/locale_extensions.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/firebase_options.dart';
import 'package:gajanan_maharaj_sevekari/notifications/notification_manager.dart';
import 'package:gajanan_maharaj_sevekari/providers/app_config_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/group_selection_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/playlist_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/group_namjap_service.dart';
import 'package:gajanan_maharaj_sevekari/providers/group_namjap_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/vaari_service.dart';
import 'package:gajanan_maharaj_sevekari/providers/vaari_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/festival_provider.dart';
import 'package:gajanan_maharaj_sevekari/widgets/festival_overlay.dart';
import 'package:gajanan_maharaj_sevekari/settings/font_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/locale_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/theme_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/event_provider.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';
import 'package:gajanan_maharaj_sevekari/utils/navigator_service.dart';
import 'package:gajanan_maharaj_sevekari/utils/deeplink_manager.dart';
import 'package:gajanan_maharaj_sevekari/utils/content_link.dart';
import 'package:gajanan_maharaj_sevekari/utils/notification_service_helper.dart';
import 'package:gajanan_maharaj_sevekari/routing/admin_routes.dart';
import 'package:gajanan_maharaj_sevekari/routing/generated_routes.dart';
import 'package:gajanan_maharaj_sevekari/routing/public_routes.dart';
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
              routes: {...publicRoutes, ...adminRoutes},
              onGenerateRoute: onGenerateAppRoute,
            );
          },
    );
  }
}
