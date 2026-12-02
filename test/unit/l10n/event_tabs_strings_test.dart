import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';

/// The words for the Upcoming / Past tabs inside All Events, and the year
/// filter on the Past tab.
void main() {
  late AppLocalizations en;
  late AppLocalizations mr;
  late AppLocalizations enMr;

  setUpAll(() async {
    en = await AppLocalizations.delegate.load(const Locale('en'));
    mr = await AppLocalizations.delegate.load(const Locale('mr'));
    enMr = await AppLocalizations.delegate.load(const Locale('en', 'MR'));
  });

  test('English wording', () {
    expect(en.upcomingEventsTab, 'Upcoming Events');
    expect(en.pastEventsTab, 'Past Events');
    expect(en.pastEventsYearLabel, 'Year');
    expect(en.noPastEvents, 'No past events');
    expect(en.eventTypeLabel, 'Type');
    expect(en.allEventTypes, 'All types');
  });

  test('Marathi says उत्सव, like the other tabs (सर्व उत्सव, विशेष उत्सव)', () {
    expect(mr.upcomingEventsTab, 'आगामी उत्सव');
    expect(mr.pastEventsTab, 'मागील उत्सव');
    expect(mr.pastEventsYearLabel, 'वर्ष');
    expect(mr.noPastEvents, 'कोणतेही मागील उत्सव नाहीत');
    expect(mr.eventTypeLabel, 'प्रकार');
    expect(mr.allEventTypes, 'सर्व प्रकार');
  });

  test('Minglish has no English loanword here, so it matches Marathi', () {
    expect(enMr.upcomingEventsTab, mr.upcomingEventsTab);
    expect(enMr.pastEventsTab, mr.pastEventsTab);
    expect(enMr.pastEventsYearLabel, mr.pastEventsYearLabel);
    expect(enMr.noPastEvents, mr.noPastEvents);
    expect(enMr.eventTypeLabel, mr.eventTypeLabel);
    expect(enMr.allEventTypes, mr.allEventTypes);
  });

  test('every string is translated, not left as English', () {
    expect(mr.pastEventsTab, isNot(en.pastEventsTab));
    expect(mr.upcomingEventsTab, isNot(en.upcomingEventsTab));
    expect(mr.noPastEvents, isNot(en.noPastEvents));
    expect(mr.eventTypeLabel, isNot(en.eventTypeLabel));
    expect(mr.allEventTypes, isNot(en.allEventTypes));
  });
}
