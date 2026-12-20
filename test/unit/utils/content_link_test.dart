import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/utils/content_link.dart';

const _asset = 'resources/texts/gajanan_maharaj/stotras/bavanni.json';
const _link =
    'https://gajananmaharajsevekari.org/content/gajanan_maharaj/stotras/bavanni';

String? _parse(String link) => assetPathFromContentLink(Uri.parse(link));

void main() {
  group('contentLinkFor', () {
    test('names the text by its place under resources/texts', () {
      expect(contentLinkFor(_asset).toString(), _link);
    });

    test('has no link for a file that is not a text', () {
      expect(contentLinkFor('resources/config/other.json'), isNull);
      expect(contentLinkFor('resources/texts/other/notes.txt'), isNull);
    });
  });

  group('assetPathFromContentLink', () {
    test('reads back a shared link', () {
      expect(_parse(_link), _asset);
    });

    test('accepts the www host, a trailing slash and a query', () {
      final www = _link.replaceFirst('//', '//www.');

      expect(_parse(www), _asset);
      expect(_parse('$_link/'), _asset);
      expect(_parse('$_link?utm=x'), _asset);
    });

    test('accepts the app scheme, with two or three slashes', () {
      const rest = 'gajanan_maharaj/stotras/bavanni';

      expect(_parse('gmsevekari://content/$rest'), _asset);
      expect(_parse('gmsevekari:///content/$rest'), _asset);
    });

    test('ignores other links', () {
      expect(_parse('https://gajananmaharajsevekari.org/parayan/abc'), isNull);
      expect(_parse('https://example.org/content/a/b'), isNull);
      expect(_parse('gmsevekari://parayan/abc'), isNull);
    });

    test('rejects a path that could leave the texts folder', () {
      const base = 'https://gajananmaharajsevekari.org/content';

      expect(_parse('$base/..%2F..%2Fconfig/other'), isNull);
      expect(_parse('$base/a%2Fb/c'), isNull);
      expect(_parse('$base/other/notes.txt'), isNull);
      expect(_parse('$base/only_one_part'), isNull);
      expect(_parse(base), isNull);
    });
  });

  group('contentShareText', () {
    // The link comes before the text, so that apps which cut long messages
    // short still keep it.
    test('puts the link under the title and keeps line breaks', () {
      final message = contentShareText(
        title: 'गजानन बावन्नी',
        body: 'ओळ एक\nओळ दोन\n\nओळ तीन\n',
        link: Uri.parse(_link),
      );

      expect(message, 'गजानन बावन्नी\n\n$_link\n\nओळ एक\nओळ दोन\n\nओळ तीन');
    });

    test('leaves out what is missing', () {
      expect(contentShareText(title: '', body: 'text'), 'text');
      expect(contentShareText(title: 'Title', body: ''), 'Title');
    });
  });

  group('platform setup for content links', () {
    test('Android lists only real signing certificates', () {
      final links = jsonDecode(
        File('web/.well-known/assetlinks.json').readAsStringSync(),
      );
      final fingerprints =
          (links[0]['target']['sha256_cert_fingerprints'] as List)
              .cast<String>();

      expect(fingerprints, isNotEmpty);
      // A made-up one counts upwards: 00:11:22:33...
      expect(fingerprints.where((f) => f.contains('00:11:22:33')), isEmpty);
    });

    test('iPhones open content links and still open the older ones', () {
      final association = jsonDecode(
        File('web/.well-known/apple-app-site-association').readAsStringSync(),
      );
      final details = association['applinks']['details'][0];

      // One for every kind of link the app shares.
      const paths = [
        '/parayan/*',
        '/namjap/*',
        '/vaari/*',
        '/content/*',
        '/signup/*',
      ];
      expect(details['paths'], paths);
      expect([
        for (final component in details['components']) component['/'],
      ], paths);
    });

    test('Android leaves links to app_links, as iOS does', () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();

      expect(
        manifest,
        matches(
          RegExp(
            'android:name="flutter_deeplinking_enabled"\\s+'
            'android:value="false"',
          ),
        ),
      );
    });
  });
}
