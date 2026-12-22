import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _configDir = 'resources/config';
const _requiredTextKeys = ['title_mr', 'title_en', 'content_mr', 'content_en'];
const _kavachamFile =
    'resources/texts/datta_maharaj/stotras/dattatreya_kavacham.json';
const _kavachamVerseCount = 12;
const _stutiFile = 'resources/texts/datta_maharaj/stotras/datta_stuti.json';
const _stutiOpening = 'अत्रिपुत्रो महातेजो । दत्तात्रेयो महामुनि: ।';
const _stutiClosing = 'अवधूत चिंतन श्री गुरुदेव दत्त !!';
const _stutiBlockCount = 6; // five two-line stanzas and the closing line
const _prasadFile =
    'resources/texts/other/other_stotras/prasad_ha_maja_dyava.json';
const _prasadVideoId = 'UGMN4_6Ozq4';
const _prasadStanzaCount = 5;
const _shubhamFile =
    'resources/texts/other/other_stotras/shubham_karoti_kalyanam.json';
const _defaultVideoId = 'M0HQiZi36uk';
const _swapnatFile =
    'resources/texts/datta_maharaj/bhajans/swapnat_ale_majhya_guru_dev_datta.json';
const _swapnatStanzaCount = 6;
const _pradakshinaVideoId = 'e9imwZ80-pU';
const _swapnatVideoId = 'HLDHhc71uYk';
const _palkhiVideoId = 'LN-vI8Q5Zes';
const _digambaraFile =
    'resources/texts/datta_maharaj/bhajans/datta_digambara_ya_ho.json';
const _digambaraVideoId = 'CSbRFJeXJHg';
const _avadhutaFile =
    'resources/texts/datta_maharaj/bhajans/maj_bhetuni_ja_ho_avadhuta.json';
const _avadhutaVideoId = 'TCJUBOdGQ6o';
const _disaleFile =
    'resources/texts/datta_maharaj/bhajans/mala_he_dattaguru_disale.json';
const _disaleVideoId = 'EHQ1bqT7tSs';
const _saarFile =
    'resources/texts/datta_maharaj/bhajans/shri_gurucharitra_saar.json';
const _saarVideoId = 'Lnu1Hb2nW1E';
const _saarCoupletCount = 50;
// Heading, refrain couplet, six stanzas of eight lines, closing line.
const _saarStanzaSizes = [1, 2, 8, 8, 8, 8, 8, 8, 1];
const _gajananaAartiFile =
    'resources/texts/gajanan_maharaj/aartis/other/jai_gajanana_aarti.json';
// Stays in the Other folder, so that shared links and favorites still find it.
const _satchitAartiFile =
    'resources/texts/other/other_aartis/gajanan_maharaj_aarti.json';
const _satchitAartiTitle = 'गजानन महाराज आरती - जय जय सत्चितस्वरूपा';
const _gajananaAartiTitle = 'Gajanan Maharaj Aarti - जय देव जय देव जय गजानना';
const _palkhiFile =
    'resources/texts/datta_maharaj/bhajans/nighalo_ghevun_dattachi_palkhi.json';
const _palkhiBlockCount = 10; // five stanzas and five Digambara refrains
const _pradakshinaFile =
    'resources/texts/datta_maharaj/bhajans/dhanya_dhanya_ho_pradakshina.json';

Map<String, dynamic> _readJson(String path) =>
    json.decode(File(path).readAsStringSync()) as Map<String, dynamic>;

/// Every text file a deity config lists under `nityopasana`, as a path.
List<String> _listedTextFiles(Map<String, dynamic> config) {
  final nityopasana = config['nityopasana'] as Map<String, dynamic>?;
  if (nityopasana == null) return const [];
  final paths = <String>[];
  for (final section in nityopasana.values) {
    if (section is! Map<String, dynamic>) continue;
    final dir = section['textResourceDirectory'] as String?;
    final files = section['files'] as List<dynamic>?;
    if (dir == null || files == null) continue;
    for (final entry in files) {
      paths.add('$dir/${(entry as Map<String, dynamic>)['file']}');
    }
  }
  return paths;
}

void main() {
  final deityConfigs = Directory(_configDir)
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .map((f) => json.decode(f.readAsStringSync()))
      .whereType<Map<String, dynamic>>()
      .where((c) => c.containsKey('nityopasana'))
      .toList();

  group('deity config text files', () {
    test('there are deity configs to check', () {
      expect(deityConfigs, isNotEmpty);
    });

    for (final config in deityConfigs) {
      final deityId = config['id'];
      for (final path in _listedTextFiles(config)) {
        test('$deityId: $path exists and has the required text', () {
          expect(File(path).existsSync(), isTrue, reason: '$path is missing');

          final data = _readJson(path);
          for (final key in _requiredTextKeys) {
            expect(
              (data[key] as String?)?.trim() ?? '',
              isNotEmpty,
              reason: '$path has no $key',
            );
          }
        });
      }
    }
  });

  group('Gajanan Maharaj other aartis', () {
    Map<String, dynamic> deity(String id) =>
        deityConfigs.firstWhere((c) => c['id'] == id);

    test('the Other Aartis section holds both aartis, in order', () {
      expect(_aartiCategoryFiles(deity('gajanan_maharaj'), 'other'), [
        _satchitAartiFile,
        _gajananaAartiFile,
      ]);
    });

    test('neither aarti is listed anywhere else', () {
      expect(
        _listedTextFiles(deity('other')),
        isNot(contains(_satchitAartiFile)),
      );
      expect(
        _aartiCategoryFiles(deity('gajanan_maharaj'), 'event'),
        isNot(contains(_gajananaAartiFile)),
      );
    });

    test('the Satchit aarti is titled like the Jai Gajanana one', () {
      final data = _readJson(_satchitAartiFile);

      expect(data['title_mr'], _satchitAartiTitle);
      expect(data['title_en'], 'Gajanan Maharaj Aarti - जय जय सत्चितस्वरूपा');
    });

    test('the Jai Gajanana aarti has its title, video and matching lines', () {
      final data = _readJson(_gajananaAartiFile);
      final marathi = (data['content_mr'] as String).split('\n');
      final english = (data['content_en'] as String).split('\n');

      expect(data['title_en'], _gajananaAartiTitle);
      expect(data['youtube_video_id'], _defaultVideoId);
      expect(
        english.map((line) => line.isEmpty),
        marathi.map((line) => line.isEmpty),
      );
    });
  });

  group('Datta Maharaj stotras', () {
    test('lists the Dattatreya Kavacham stotra', () {
      final datta = deityConfigs.firstWhere((c) => c['id'] == 'datta_maharaj');

      expect(_listedTextFiles(datta), contains(_kavachamFile));
    });

    test('Dattatreya Kavacham has verses 1..12 in order, in both scripts', () {
      final data = _readJson(_kavachamFile);
      const devanagariDigits = '०१२३४५६७८९';

      final marathiNumbers = RegExp(r'॥ ([०-९]+)॥')
          .allMatches(data['content_mr'] as String)
          .map((m) => int.parse(
                m.group(1)!.split('').map(devanagariDigits.indexOf).join(),
              ))
          .toList();
      final englishNumbers = RegExp(r'\|\| (\d+) \|\|')
          .allMatches(data['content_en'] as String)
          .map((m) => int.parse(m.group(1)!))
          .toList();
      final expected = List.generate(_kavachamVerseCount, (i) => i + 1);

      expect(marathiNumbers, expected);
      expect(englishNumbers, expected);
    });
  });

  group('Datta Stuti', () {
    List<String> blocks(String text) => text.split('\n\n');
    List<int> lineCounts(List<String> blocks) =>
        blocks.map((b) => b.split('\n').length).toList();

    test('is the stuti from Atriputro to the Avadhut closing line', () {
      final marathi = blocks(_readJson(_stutiFile)['content_mr'] as String);

      expect(marathi, hasLength(_stutiBlockCount));
      expect(marathi.first, startsWith(_stutiOpening));
      expect(marathi.last, _stutiClosing);
      expect(marathi.join(), isNot(contains('नारदोक्तं')));
    });

    test('has an English transliteration with the same shape', () {
      final data = _readJson(_stutiFile);
      final marathi = blocks(data['content_mr'] as String);
      final english = blocks(data['content_en'] as String);

      expect(english, hasLength(_stutiBlockCount));
      expect(lineCounts(english), lineCounts(marathi));
      expect(data['content_en'], isNot(contains('Nāradoktaṃ')));
    });
  });

  group('Other stotras', () {
    test('lists Shubham Karoti Kalyanam', () {
      final other = deityConfigs.firstWhere((c) => c['id'] == 'other');

      expect(_listedTextFiles(other), contains(_shubhamFile));
    });

    test('Shubham Karoti Kalyanam has its video and stanzas 1..3', () {
      final data = _readJson(_shubhamFile);
      final marathi = data['content_mr'] as String;

      expect(data['youtube_video_id'], _defaultVideoId);
      expect(marathi.split('\n\n'), hasLength(3));
      expect(
        RegExp(r'॥ ([१-३]) ॥').allMatches(marathi).map((m) => m.group(1)),
        ['१', '२', '३'],
      );
      expect((data['content_en'] as String).split('\n\n'), hasLength(3));
    });

    test('lists Prasad Ha Maja Dyava', () {
      final other = deityConfigs.firstWhere((c) => c['id'] == 'other');

      expect(_listedTextFiles(other), contains(_prasadFile));
    });

    test('Prasad Ha Maja Dyava has its video, refrain and stanzas 1..5', () {
      final data = _readJson(_prasadFile);
      final marathi = data['content_mr'] as String;

      expect(data['youtube_video_id'], _prasadVideoId);
      expect(marathi, contains('धृ.'));
      expect(
        RegExp(r'॥ ([१-५]) ॥').allMatches(marathi).map((m) => m.group(1)),
        ['१', '२', '३', '४', '५'],
      );
      expect(
        RegExp(r'\|\| (\d) \|\|')
            .allMatches(data['content_en'] as String)
            .length,
        _prasadStanzaCount,
      );
    });
  });

  group('Datta Maharaj bhajans', () {
    test('lists Dhanya Dhanya Ho Pradakshina', () {
      final datta = deityConfigs.firstWhere((c) => c['id'] == 'datta_maharaj');

      expect(_listedTextFiles(datta), contains(_pradakshinaFile));
    });

    test('Dhanya Dhanya Ho Pradakshina has its refrain and stanzas 1..5', () {
      final data = _readJson(_pradakshinaFile);
      final marathi = data['content_mr'] as String;

      expect(data['youtube_video_id'], _pradakshinaVideoId);
      expect(marathi, contains('धृ'));
      expect(
        RegExp(r'॥ ([१-५]) ॥').allMatches(marathi).map((m) => m.group(1)),
        ['१', '२', '३', '४', '५'],
      );
      expect(
        RegExp(r'\|\| (\d) \|\|')
            .allMatches(data['content_en'] as String)
            .map((m) => m.group(1)),
        ['1', '2', '3', '4', '5'],
      );
    });

    test('lists Swapnat Ale Majhya Guru Dev Datta', () {
      final datta = deityConfigs.firstWhere((c) => c['id'] == 'datta_maharaj');

      expect(_listedTextFiles(datta), contains(_swapnatFile));
    });

    test('Swapnat Ale Majhya Guru Dev Datta has its video and stanzas', () {
      final data = _readJson(_swapnatFile);

      expect(data['youtube_video_id'], _swapnatVideoId);
      for (final key in ['content_mr', 'content_en']) {
        expect(
          (data[key] as String).split('\n\n'),
          hasLength(_swapnatStanzaCount),
        );
      }
    });

    test('lists Nighalo Ghevun Dattachi Palkhi', () {
      final datta = deityConfigs.firstWhere((c) => c['id'] == 'datta_maharaj');

      expect(_listedTextFiles(datta), contains(_palkhiFile));
    });

    test('Nighalo Ghevun Dattachi Palkhi has its video and refrains', () {
      final data = _readJson(_palkhiFile);

      expect(data['youtube_video_id'], _palkhiVideoId);
      for (final key in ['content_mr', 'content_en']) {
        expect(
          (data[key] as String).split('\n\n'),
          hasLength(_palkhiBlockCount),
        );
      }
    });

    test('lists Datta Digambara Ya Ho', () {
      final datta = deityConfigs.firstWhere((c) => c['id'] == 'datta_maharaj');

      expect(_listedTextFiles(datta), contains(_digambaraFile));
    });

    test('Datta Digambara Ya Ho has its video and matching line breaks', () {
      final data = _readJson(_digambaraFile);
      final marathi = (data['content_mr'] as String).split('\n');
      final english = (data['content_en'] as String).split('\n');

      expect(data['youtube_video_id'], _digambaraVideoId);
      expect(
        english.map((line) => line.isEmpty),
        marathi.map((line) => line.isEmpty),
      );
    });

    test('lists Maj Bhetuni Ja Ho Avadhuta', () {
      final datta = deityConfigs.firstWhere((c) => c['id'] == 'datta_maharaj');

      expect(_listedTextFiles(datta), contains(_avadhutaFile));
    });

    test('Maj Bhetuni Ja Ho Avadhuta has its video and matching lines', () {
      final data = _readJson(_avadhutaFile);
      final marathi = (data['content_mr'] as String).split('\n');
      final english = (data['content_en'] as String).split('\n');

      expect(data['youtube_video_id'], _avadhutaVideoId);
      expect(
        english.map((line) => line.isEmpty),
        marathi.map((line) => line.isEmpty),
      );
    });

    test('lists Mala He Dattaguru Disale', () {
      final datta = deityConfigs.firstWhere((c) => c['id'] == 'datta_maharaj');

      expect(_listedTextFiles(datta), contains(_disaleFile));
    });

    test('Mala He Dattaguru Disale has its video and matching lines', () {
      final data = _readJson(_disaleFile);
      final marathi = (data['content_mr'] as String).split('\n');
      final english = (data['content_en'] as String).split('\n');

      expect(data['youtube_video_id'], _disaleVideoId);
      expect(
        english.map((line) => line.isEmpty),
        marathi.map((line) => line.isEmpty),
      );
    });

    test('lists Shri Gurucharitra Saar', () {
      final datta = deityConfigs.firstWhere((c) => c['id'] == 'datta_maharaj');

      expect(_listedTextFiles(datta), contains(_saarFile));
    });

    test('Shri Gurucharitra Saar has its video and every couplet', () {
      final data = _readJson(_saarFile);
      final marathi = (data['content_mr'] as String).split('\n');
      final english = (data['content_en'] as String).split('\n');

      expect(data['youtube_video_id'], _saarVideoId);
      for (final lines in [marathi, english]) {
        expect(
          lines.where((line) => line.endsWith('?')),
          hasLength(_saarCoupletCount),
        );
      }
    });

    test('Shri Gurucharitra Saar has an empty line after each stanza', () {
      final data = _readJson(_saarFile);

      for (final key in ['content_mr', 'content_en']) {
        final stanzas = (data[key] as String).split('\n\n');
        expect(
          stanzas.map((stanza) => stanza.split('\n').length),
          _saarStanzaSizes,
          reason: key,
        );
      }
    });
  });
}

/// The files listed in one aarti category of a deity config, as paths.
List<String> _aartiCategoryFiles(Map<String, dynamic> config, String id) {
  final aartis = (config['nityopasana'] as Map<String, dynamic>)['aartis'];
  final categories = (aartis as Map<String, dynamic>)['categories'] as List;
  final category = categories
      .cast<Map<String, dynamic>>()
      .firstWhere((c) => c['id'] == id);
  return [
    for (final entry in (category['files'] as List).cast<Map>())
      '${entry['textResourceDirectory'] ?? category['textResourceDirectory']}/'
          '${entry['file']}',
  ];
}
