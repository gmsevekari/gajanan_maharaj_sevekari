import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/main.dart';
import 'package:gajanan_maharaj_sevekari/providers/app_config_provider.dart';
import 'package:gajanan_maharaj_sevekari/providers/festival_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/font_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/locale_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/theme_provider.dart';
import 'package:gajanan_maharaj_sevekari/utils/deeplink_manager.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _site = 'https://gajananmaharajsevekari.org';
const _messages = MethodChannel('com.llfbandit.app_links/messages');
const _events = EventChannel('com.llfbandit.app_links/events');

/// Starts the app as if the phone had opened it with [link], and returns what
/// it queued for the splash screen to open.
Future<Map<String, dynamic>?> _openWith(
  WidgetTester tester,
  String link,
) async {
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    _messages,
    (call) async => call.method == 'getInitialLink' ? link : null,
  );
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
  await tester.pump();

  final pending = DeepLinkManager.consumePendingRoute();

  // Drop the app before the splash timer fires, then let the timer run out.
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
  return pending;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // Links already sent out by coordinators, in every form the app accepts.
  final links = <String, (String, String, String?)>{
    '$_site/parayan/p1': (Routes.parayanDetail, 'p1', null),
    '$_site/parayan/p2?joinCode=abc123': (Routes.parayanDetail, 'p2', 'abc123'),
    'https://www.gajananmaharajsevekari.org/parayan/p3': (
      Routes.parayanDetail,
      'p3',
      null,
    ),
    '$_site/parayan/p4?code=ABC123': (Routes.parayanDetail, 'p4', 'ABC123'),
    'gmsevekari://parayan/p5': (Routes.parayanDetail, 'p5', null),
    'gmsevekari:///parayan/p6': (Routes.parayanDetail, 'p6', null),
    '$_site/parayan_detail?id=p7': (Routes.parayanDetail, 'p7', null),
    // A parayan whose id happens to be the word used by text links.
    '$_site/parayan/content': (Routes.parayanDetail, 'content', null),
    '$_site/namjap/n1?joinCode=abc123': (
      Routes.groupNamjapDetail,
      'n1',
      'abc123',
    ),
    '$_site/vaari/v1?joinCode=abc123': (Routes.vaariDetail, 'v1', 'abc123'),
    '$_site/signup/s1?code=abc123': (Routes.signupDetail, 's1', 'abc123'),
  };

  for (final MapEntry(key: link, value: (route, id, joinCode))
      in links.entries) {
    testWidgets('opens $link', (tester) async {
      final pending = await _openWith(tester, link);

      expect(pending?['route'], route);
      expect(pending?['arguments'], {'id': id, 'joinCode': joinCode});
    });
  }

  testWidgets('opens a link to a text', (tester) async {
    final pending = await _openWith(tester, '$_site/content/other/a/b');

    expect(pending?['route'], Routes.linkedContent);
    expect(pending?['arguments'], {
      'assetPath': 'resources/texts/other/a/b.json',
    });
  });

  testWidgets('ignores a link with a malformed join code', (tester) async {
    expect(await _openWith(tester, '$_site/parayan/p8?joinCode=no'), isNull);
  });

  testWidgets('ignores a link to the home page', (tester) async {
    expect(await _openWith(tester, '$_site/'), isNull);
  });
}
