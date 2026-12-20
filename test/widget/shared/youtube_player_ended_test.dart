import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/shared/cross_platform_youtube_player.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

import '../../helpers/fake_webview_platform.dart';

void main() {
  setUpAll(() => WebViewPlatform.instance = FakeWebViewPlatform());

  late int ended;
  late YoutubePlayerController controller;

  Future<void> show(WidgetTester tester) async {
    ended = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CrossPlatformYoutubePlayer(
            videoId: 'dQw4w9WgXcQ',
            onEnded: () => ended++,
          ),
        ),
      ),
    );
    controller = tester
        .widget<YoutubePlayer>(find.byType(YoutubePlayer))
        .controller;
  }

  Future<void> finishVideo(WidgetTester tester) async {
    controller.update(playerState: PlayerState.ended);
    await tester.pump();
  }

  /// Drops the player and lets its ready-timeouts run out.
  Future<void> dispose(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 31));
  }

  testWidgets('reports the end of a video that is on screen', (tester) async {
    await show(tester);

    await finishVideo(tester);

    expect(ended, 1);
    await dispose(tester);
  });

  testWidgets('says nothing once another screen covers it', (tester) async {
    await show(tester);
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();

    await finishVideo(tester);

    // The listener would otherwise replace the screen on top.
    expect(ended, 0);
    await dispose(tester);
  });
}
