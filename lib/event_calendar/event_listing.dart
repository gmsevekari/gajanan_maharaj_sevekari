import 'package:gajanan_maharaj_sevekari/models/event.dart';

/// How the event lists are split and filtered: Upcoming and Past in All
/// Events, and the year choice on the Past tab. Plain functions on lists, so
/// the day boundary and the year rules can be tested without a screen.
///
/// A day starts at local midnight: an event that started earlier today is
/// still Upcoming, and one from last night is Past.

DateTime _startOfDay(DateTime moment) =>
    DateTime(moment.year, moment.month, moment.day);

DateTime _startOf(Event event) => event.startTime.toDate();

/// Events starting today or later, earliest first.
List<Event> upcomingEvents(Iterable<Event> events, DateTime now) {
  final today = _startOfDay(now);
  return events.where((e) => !_startOf(e).isBefore(today)).toList()
    ..sort((a, b) => _startOf(a).compareTo(_startOf(b)));
}

/// Events from before today, most recent first.
List<Event> pastEvents(Iterable<Event> events, DateTime now) {
  final today = _startOfDay(now);
  return events.where((e) => _startOf(e).isBefore(today)).toList()
    ..sort((a, b) => _startOf(b).compareTo(_startOf(a)));
}

/// The years that have a past event, each once, newest first.
List<int> pastEventYears(Iterable<Event> past) {
  final years = past.map((e) => _startOf(e).year).toSet().toList();
  return years..sort((a, b) => b.compareTo(a));
}

/// The year the Past tab opens on: this year when it has past events (as it
/// does from the first festival of the year on), otherwise the latest year
/// that does, so the tab is not empty in early January. Null when there are
/// no past events at all. [years] is newest first.
int? defaultPastYear(List<int> years, DateTime now) {
  if (years.isEmpty) return null;
  return years.contains(now.year) ? now.year : years.first;
}

/// The events of [year], in the order given.
List<Event> eventsInYear(Iterable<Event> events, int year) =>
    events.where((e) => _startOf(e).year == year).toList();

/// The events whose Marathi or English title contains [query], ignoring case
/// and spaces around the query. An empty query keeps everything.
List<Event> searchEvents(Iterable<Event> events, String query) {
  final needle = query.trim().toLowerCase();
  return events
      .where(
        (e) =>
            e.titleMr.toLowerCase().contains(needle) ||
            e.titleEn.toLowerCase().contains(needle),
      )
      .toList();
}

/// The events of [type], in the order given; every event when [type] is null.
List<Event> eventsOfType(Iterable<Event> events, EventType? type) =>
    type == null
    ? events.toList()
    : events.where((e) => e.eventType == type).toList();
