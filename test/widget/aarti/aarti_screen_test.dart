import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/aarti/aarti_screen.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/providers/festival_provider.dart';
import 'package:gajanan_maharaj_sevekari/settings/theme_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('lists the three Gajanan Maharaj aarti sections', (tester) async {
    final deity = DeityConfig.fromJson(
      jsonDecode(
            File('resources/config/gajanan_maharaj.json').readAsStringSync(),
          )
          as Map<String, dynamic>,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => FestivalProvider()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: AartiScreen(deity: deity),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Daily Aartis'), findsOneWidget);
    expect(find.text('Event Aartis'), findsOneWidget);
    expect(find.text('Other Aartis'), findsOneWidget);
  });
}
