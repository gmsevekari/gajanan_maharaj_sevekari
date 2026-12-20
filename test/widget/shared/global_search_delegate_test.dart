import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:mocktail/mocktail.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/models/search_result.dart';
import 'package:gajanan_maharaj_sevekari/providers/app_config_provider.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';
import 'package:gajanan_maharaj_sevekari/shared/global_search_delegate.dart';

class MockAppConfigProvider extends Mock implements AppConfigProvider {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MockAppConfigProvider mockAppConfigProvider;

  setUp(() {
    mockAppConfigProvider = MockAppConfigProvider();
    when(
      () => mockAppConfigProvider.searchContent(any(), any()),
    ).thenAnswer((_) async => []);
  });

  Widget createSearchWidget(
    GlobalSearchDelegate delegate, {
    RouteFactory? onGenerateRoute,
  }) {
    return ChangeNotifierProvider<AppConfigProvider>.value(
      value: mockAppConfigProvider,
      child: MaterialApp(
        onGenerateRoute: onGenerateRoute,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return ElevatedButton(
                onPressed: () =>
                    showSearch(context: context, delegate: delegate),
                child: const Text('Open Search'),
              );
            },
          ),
        ),
      ),
    );
  }

  group('GlobalSearchDelegate Widget Tests', () {
    testWidgets('opens the namavali on its own screen', (tester) async {
      // Its file is a list of names, with no title or text of its own.
      final deity = DeityConfig.fromJson(const <String, dynamic>{
        'id': 'd',
        'name_en': 'Deity',
        'name_mr': 'Deity',
        'nityopasana': <String, dynamic>{
          'namavali': <String, dynamic>{'file': 'n.json'},
        },
      });
      when(() => mockAppConfigProvider.searchContent(any(), any())).thenAnswer(
        (_) async => [
          SearchResult(
            deity: deity,
            contentType: ContentType.namavali,
            titleEn: '',
            titleMr: '',
            imagePath: '',
            textResourcePath: 'resources/texts/d/namavali/n.json',
            youtubeVideoId: '',
          ),
        ],
      );
      final pushed = <Route<dynamic>>[];
      final delegate = GlobalSearchDelegate(hintText: 'Search...');
      await tester.pumpWidget(
        createSearchWidget(
          delegate,
          onGenerateRoute: (settings) {
            final route = MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => const Scaffold(),
            );
            pushed.add(route);
            return route;
          },
        ),
      );
      await tester.tap(find.text('Open Search'));
      await tester.pumpAndSettle();
      delegate.query = 'na';
      delegate.showResults(tester.element(find.byType(TextField)));
      await tester.pumpAndSettle();

      await tester.tap(find.text('108 Namavali'));
      await tester.pumpAndSettle();

      expect(pushed.single.settings.name, Routes.namavali);
      expect(pushed.single.settings.arguments, same(deity));
    });

    testWidgets('opens search bar and renders hint text and clear action', (
      WidgetTester tester,
    ) async {
      final delegate = GlobalSearchDelegate(hintText: 'Search Stotras...');
      await tester.pumpWidget(createSearchWidget(delegate));
      await tester.tap(find.text('Open Search'));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsOneWidget);

      delegate.query = 'Gajanan';
      await tester.pumpAndSettle();

      expect(
        delegate.buildActions(tester.element(find.byType(TextField))),
        isNotNull,
      );
    });

    testWidgets('buildSuggestions returns Container for short queries', (
      WidgetTester tester,
    ) async {
      final delegate = GlobalSearchDelegate(hintText: 'Search...');
      delegate.query = 'a'; // < 2 chars

      await tester.pumpWidget(createSearchWidget(delegate));
      await tester.tap(find.text('Open Search'));
      await tester.pumpAndSettle();

      final suggestionsWidget = delegate.buildSuggestions(
        tester.element(find.byType(TextField)),
      );
      expect(suggestionsWidget, isA<Container>());
    });
  });
}
