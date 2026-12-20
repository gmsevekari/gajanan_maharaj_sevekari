/// What a link does once the app is running: when it opens, when it waits, and
/// what is written to the log about it.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/main.dart';
import 'package:gajanan_maharaj_sevekari/providers/app_config_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/festival_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/group_selection_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/font_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/locale_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/theme_provider.dart';
import 'package:gajanan_maharaj_sevekari/shared/linked_content_screen.dart';
import 'package:gajanan_maharaj_sevekari/utils/deeplink_manager.dart';
import 'package:gajanan_maharaj_sevekari/utils/navigator_service.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _site = 'https://gajananmaharajsevekari.org';
const _messages = MethodChannel('com.llfbandit.app_links/messages');
const _events = EventChannel('com.llfbandit.app_links/events');

/// Starts the app on its splash screen and returns a way to send it a link.
Future<void Function(String)> _start(WidgetTester tester) async {
  late MockStreamHandlerEventSink sink;
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(_messages, (_) async => null);
  messenger.setMockStreamHandler(
    _events,
    MockStreamHandler.inline(
      onListen: (_, events) {
        sink = events;
      },
    ),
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
        ChangeNotifierProvider(create: (_) => GroupSelectionProvider()),
      ],
      child: const MyApp(),
    ),
  );
  await tester.pump();
  return (link) => sink.success(link);
}

/// Replaces the splash screen with a blank page under [routeName].
Future<void> _leaveSplash(WidgetTester tester, String routeName) async {
  NavigatorService.navigatorKey.currentState!.pushReplacement(
    // No transition, so the splash screen is gone before its timer fires.
    PageRouteBuilder<void>(
      settings: RouteSettings(name: routeName),
      transitionDuration: Duration.zero,
      pageBuilder: (_, _, _) => const Scaffold(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    DeepLinkManager.consumePendingRoute();
  });

  testWidgets('opens a link that arrives while the app is in use', (
    tester,
  ) async {
    final send = await _start(tester);
    await _leaveSplash(tester, Routes.home);

    send('$_site/content/other/warm/link');
    await tester.pumpAndSettle();

    expect(find.byType(LinkedContentScreen), findsOneWidget);
    expect(DeepLinkManager.hasPendingRoute, isFalse);
    await _finish(tester);
  });

  for (final (name, screen) in [
    ('splash', Routes.splash),
    ('onboarding', Routes.onboarding),
  ]) {
    testWidgets('holds a link that arrives on $name', (tester) async {
      final send = await _start(tester);
      if (screen != Routes.splash) await _leaveSplash(tester, screen);

      send('$_site/content/other/held_$name/link');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(LinkedContentScreen), findsNothing);
      expect(DeepLinkManager.hasPendingRoute, isTrue);
      await _finish(tester);
    });
  }

  for (final (name, link) in [
    ('a join link', '$_site/parayan/log1?joinCode=sec123'),
    ('a bad join code', '$_site/parayan/log2?joinCode=sec123-no'),
  ]) {
    testWidgets('keeps the code of $name out of the log', (tester) async {
      final log = <String>[];
      final original = debugPrint;
      debugPrint = (message, {wrapWidth}) => log.add('$message');
      try {
        final send = await _start(tester);

        send(link);
        send(link);
        await tester.pump();
        await _finish(tester);
      } finally {
        debugPrint = original;
      }

      expect(log, isNotEmpty);
      expect(log.where((line) => line.contains('sec123')), isEmpty);
    });
  }
}
