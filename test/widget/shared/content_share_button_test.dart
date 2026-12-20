// The platform interface comes with share_plus.
// ignore_for_file: depend_on_referenced_packages

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_share_button.dart';
import 'package:share_plus/share_plus.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

const _path = 'resources/texts/a/b.json';
const _link = 'https://gajananmaharajsevekari.org/content/a/b';

class _FakeSharePlatform extends SharePlatform {
  _FakeSharePlatform({this.failure});

  final Exception? failure;
  final sent = <ShareParams>[];

  @override
  Future<ShareResult> share(ShareParams params) async {
    sent.add(params);
    if (failure case final failure?) throw failure;
    return const ShareResult('', ShareResultStatus.success);
  }
}

void main() {
  Future<_FakeSharePlatform> pump(
    WidgetTester tester, {
    Map<String, dynamic>? content = const {
      'title_en': 'Title',
      'content_en': 'Body',
    },
    Exception? failure,
  }) async {
    final platform = _FakeSharePlatform(failure: failure);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: ContentShareButton(
            content: content,
            assetPath: _path,
            sharing: SharePlus.custom(platform),
          ),
        ),
      ),
    );
    return platform;
  }

  for (final (name, content) in [
    ('the text is still loading', null),
    ('there is neither title nor text', <String, dynamic>{'names': []}),
  ]) {
    testWidgets('is not shown while $name', (tester) async {
      await pump(tester, content: content);

      expect(find.byType(FloatingActionButton), findsNothing);
    });
  }

  testWidgets('never hands a whole text to an email link', (tester) async {
    final platform = await pump(tester);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();

    final sent = platform.sent.single;
    expect(sent.text, 'Title\n\n$_link\n\nBody');
    expect(sent.mailToFallbackEnabled, isFalse);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('copies the text when it cannot be shared', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await pump(tester, failure: Exception('Navigator.share() is unsupported'));

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump();
    await tester.pump();

    expect(copied, 'Title\n\n$_link\n\nBody');
    expect(find.text('Text copied to clipboard'), findsOneWidget);
  });
}
