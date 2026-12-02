import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';
import 'package:gajanan_maharaj_sevekari/utils/calendar_export_service.dart';
import 'package:gajanan_maharaj_sevekari/utils/date_time_utils.dart';
import 'package:gajanan_maharaj_sevekari/utils/marathi_utils.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/widgets/themed_icon.dart';

import 'package:gajanan_maharaj_sevekari/models/event.dart';
import 'package:gajanan_maharaj_sevekari/event_calendar/event_listing.dart';

class EventCalendarScreen extends StatefulWidget {
  final DateTime? initialDate;

  /// The database to read events from; the app's own unless a test passes one.
  final FirebaseFirestore? firestore;

  /// What counts as now, for splitting Upcoming from Past and choosing the
  /// year; the real time unless a test passes one.
  final DateTime Function()? clock;

  const EventCalendarScreen({
    super.key,
    this.initialDate,
    this.firestore,
    this.clock,
  });

  @override
  State<EventCalendarScreen> createState() => _EventCalendarScreenState();
}

class _EventCalendarScreenState extends State<EventCalendarScreen>
    with TickerProviderStateMixin {
  TabController? _tabController;
  // Upcoming / Past, inside the All Events tab.
  late final TabController _listTabController;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _eventsSubscription;
  CalendarFormat _calendarFormat = CalendarFormat.month;
  late DateTime _focusedDay;
  DateTime? _selectedDay;
  List<Event> _everything = []; // as last received, in no set order
  DateTime? _splitDay; // the day the lists below were split for
  Map<DateTime, List<Event>> _events = {};
  List<Event> _allEvents = []; // upcoming, earliest first
  List<Event> _pastEvents = []; // before today, most recent first
  List<Event> _specialEvents = [];
  int? _selectedPastYear; // null until the user picks; then the default year
  EventType? _selectedPastType; // null is All types
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _listTabController = TabController(length: 2, vsync: this)
      ..addListener(() => setState(() {}));
    _focusedDay = widget.initialDate ?? _now();
    _selectedDay = widget.initialDate ?? _now();
    _fetchEvents();
    _searchController.addListener(() => setState(() {}));
    _tabController!.addListener(() {
      setState(() {}); // Rebuild to update FAB visibility and AppBar title
    });
  }

  @override
  void dispose() {
    _eventsSubscription?.cancel();
    _tabController?.dispose();
    _listTabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _fetchEvents() {
    final firestore = widget.firestore ?? FirebaseFirestore.instance;
    _eventsSubscription = firestore
        .collection('events')
        .orderBy('start_time', descending: false)
        .snapshots()
        .listen((snapshot) {
          if (!mounted) return;
          setState(() {
            _everything = snapshot.docs.map(Event.fromFirestore).toList();
            _splitDay = null; // split again on the next build
          });
        });
  }

  DateTime _now() => widget.clock?.call() ?? DateTime.now();

  /// Splits the events into Upcoming and Past for today. Done on build, once
  /// per day and per snapshot, so an app left open past midnight does not keep
  /// showing yesterday's events as upcoming.
  void _splitEventsForToday() {
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    if (_splitDay == today) return;
    _splitDay = today;
    final upcoming = upcomingEvents(_everything, now);
    final events = <DateTime, List<Event>>{};
    for (final event in upcoming) {
      final date = event.startTime.toDate();
      final day = DateTime.utc(date.year, date.month, date.day);
      (events[day] ??= []).add(event);
    }
    _events = events;
    _allEvents = upcoming;
    _pastEvents = pastEvents(_everything, now);
    _specialEvents = upcoming
        .where((event) => event.eventType == EventType.specialEvent)
        .toList();
  }

  List<Event> _getEventsForDay(DateTime day) {
    return _events[DateTime.utc(day.year, day.month, day.day)] ?? [];
  }

  Future<void> _launchMaps(String address) async {
    final query = Uri.encodeComponent(address);
    final url = 'https://www.google.com/maps/search/?api=1&query=$query';
    if (await canLaunchUrl(Uri.parse(url))) {
      await launchUrl(Uri.parse(url));
    }
  }

  List<dynamic> _getGroupedEvents(List<Event> events) {
    final List<dynamic> grouped = [];
    String? currentMonth;
    final locale = Localizations.localeOf(context).languageCode;

    for (var event in events) {
      final date = event.startTime.toDate();
      final monthYear = formatMonthYear(date, locale);

      if (monthYear != currentMonth) {
        grouped.add(monthYear);
        currentMonth = monthYear;
      }
      grouped.add(event);
    }
    return grouped;
  }

  Widget _buildGroupedListView(
    List<Event> events, {
    DateTime? selectedDate,
    String? emptyMessage,
  }) {
    if (events.isEmpty) {
      return Center(
        child: Text(emptyMessage ?? AppLocalizations.of(context)!.eventOnDate),
      );
    }

    final groupedItems = _getGroupedEvents(events);
    final theme = Theme.of(context);

    return ListView.builder(
      itemCount: groupedItems.length,
      padding: const EdgeInsets.only(bottom: 16),
      itemBuilder: (context, index) {
        final item = groupedItems[index];

        if (item is String) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              item.toUpperCase(),
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
          );
        } else {
          final event = item as Event;
          final isSelected =
              selectedDate != null &&
              isSameDay(event.startTime.toDate(), selectedDate);
          return _buildEventCard(event, isSelected: isSelected);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _splitEventsForToday();
    final localizations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _tabController?.index == 0
              ? localizations.calendarTitle
              : _tabController?.index == 1
              ? localizations.specialEvents
              : localizations.allEventsList,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.onPrimary,
          ),
        ),
        backgroundColor: theme.appColors.primarySwatch,
        iconTheme: IconThemeData(color: theme.colorScheme.onPrimary),
        actions: [
          IconButton(
            icon: const ThemedIcon(LogicalIcon.home),
            onPressed: () => Navigator.pushNamedAndRemoveUntil(
              context,
              Routes.home,
              (route) => false,
            ),
          ),
          IconButton(
            icon: Image.asset(
              'resources/images/icon/Export_Calendar.png',
              width: 24,
              height: 24,
            ),
            tooltip: localizations.exportToCalendar,
            onPressed: () => CalendarExportService.exportEventsToIcs(
              _specialEvents,
              "special_events",
            ),
          ),
          IconButton(
            icon: const ThemedIcon(LogicalIcon.settings),
            onPressed: () => Navigator.pushNamed(context, Routes.settings),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: theme.colorScheme.onPrimary,
          unselectedLabelColor: theme.colorScheme.onPrimary.withValues(
            alpha: 0.7,
          ),
          indicatorColor: theme.colorScheme.onPrimary,
          tabs: [
            Tab(text: localizations.calendarTitle),
            Tab(text: localizations.specialEvents),
            Tab(text: localizations.allEvents),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _buildCalendarView(),
          _buildSpecialEventsView(),
          _buildListView(),
        ],
      ),
      floatingActionButton: _tabController?.index == 0
          ? FloatingActionButton(
              onPressed: () => _tabController?.animateTo(2),
              child: const Icon(Icons.list),
            )
          : null,
    );
  }

  Widget _buildCalendarView() {
    return Column(
      children: [
        TableCalendar(
          firstDay: DateTime.utc(2020, 1, 1),
          lastDay: DateTime.utc(2030, 12, 31),
          focusedDay: _focusedDay,
          calendarFormat: _calendarFormat,
          availableGestures: AvailableGestures.none,
          selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
          onDaySelected: (selectedDay, focusedDay) {
            setState(() {
              _selectedDay = selectedDay;
              _focusedDay = focusedDay;
            });
          },
          eventLoader: _getEventsForDay,
          calendarStyle: CalendarStyle(
            weekendTextStyle: TextStyle(
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          headerStyle: HeaderStyle(
            formatButtonTextStyle: TextStyle(
              color: Theme.of(context).colorScheme.onPrimary,
            ),
            formatButtonDecoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary,
              borderRadius: BorderRadius.circular(12.0),
            ),
          ),
          onFormatChanged: (format) {
            if (_calendarFormat != format) {
              setState(() {
                _calendarFormat = format;
              });
            }
          },
          onPageChanged: (focusedDay) {
            _focusedDay = focusedDay;
          },
        ),
        const SizedBox(height: 8.0),
        Expanded(child: _buildEventListForCalendar()),
      ],
    );
  }

  Widget _buildListView() {
    final localizations = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final showingPast = _listTabController.index == 1;

    return Column(
      children: [
        TabBar(
          controller: _listTabController,
          labelColor: theme.colorScheme.primary,
          unselectedLabelColor: theme.appColors.secondaryText,
          indicatorColor: theme.colorScheme.primary,
          tabs: [
            Tab(text: localizations.upcomingEventsTab),
            Tab(text: localizations.pastEventsTab),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: localizations.searchEvent,
              prefixIcon: const ThemedIcon(LogicalIcon.search),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.0),
              ),
            ),
          ),
        ),
        Expanded(
          child: showingPast ? _buildPastEvents() : _buildUpcomingEvents(),
        ),
      ],
    );
  }

  Widget _buildUpcomingEvents() =>
      _buildGroupedListView(searchEvents(_allEvents, _searchController.text));

  /// Past events, narrowed by type and then shown one year at a time. The
  /// years offered are those that have an event of the chosen type, so a
  /// picked year that has none falls back to the default year. Searching looks
  /// across every year instead (still within the chosen type), so the year
  /// choice is hidden while there is search text.
  Widget _buildPastEvents() {
    final localizations = AppLocalizations.of(context)!;
    final query = _searchController.text.trim();
    final searching = query.isNotEmpty;
    // A type whose last past event went away (the list is live) is no longer
    // on offer, so fall back to All types.
    final type = _pastEventTypes().contains(_selectedPastType)
        ? _selectedPastType
        : null;
    final ofType = eventsOfType(_pastEvents, type);
    final years = pastEventYears(ofType);
    final year = years.contains(_selectedPastYear)
        ? _selectedPastYear
        : defaultPastYear(years, _now());

    final shown = searching
        ? searchEvents(ofType, query)
        : year == null
        ? const <Event>[]
        : eventsInYear(ofType, year);

    return Column(
      children: [
        if (_pastEvents.isNotEmpty)
          _buildPastFilters(
            years: searching ? const [] : years,
            selectedYear: year,
            selectedType: type,
          ),
        Expanded(
          child: _buildGroupedListView(
            shown,
            emptyMessage: localizations.noPastEvents,
          ),
        ),
      ],
    );
  }

  /// The type and year choices. The type choice stays while the type has no
  /// events (so it can be changed back); the year choice only shows when there
  /// are years to pick from.
  Widget _buildPastFilters({
    required List<int> years,
    required int? selectedYear,
    required EventType? selectedType,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
    child: Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        if (selectedYear != null)
          _buildYearFilter(years: years, selectedYear: selectedYear),
        _buildTypeFilter(selectedType),
      ],
    ),
  );

  Widget _buildYearFilter({
    required List<int> years,
    required int selectedYear,
  }) {
    if (years.isEmpty) return const SizedBox.shrink();
    final isMarathi = Localizations.localeOf(context).languageCode == 'mr';
    String yearText(int year) =>
        isMarathi ? toMarathiNumerals(year.toString()) : year.toString();
    return _labelledDropdown(
      label: AppLocalizations.of(context)!.pastEventsYearLabel,
      dropdown: DropdownButton<int>(
        key: const Key('pastEventsYearDropdown'),
        value: selectedYear,
        items: [
          for (final year in years)
            DropdownMenuItem<int>(value: year, child: Text(yearText(year))),
        ],
        onChanged: (year) => setState(() => _selectedPastYear = year),
      ),
    );
  }

  Widget _buildTypeFilter(EventType? selectedType) {
    final localizations = AppLocalizations.of(context)!;
    return _labelledDropdown(
      label: localizations.eventTypeLabel,
      dropdown: DropdownButton<EventType?>(
        key: const Key('pastEventsTypeDropdown'),
        value: selectedType,
        items: [
          DropdownMenuItem<EventType?>(
            value: null,
            child: Text(localizations.allEventTypes),
          ),
          for (final type in _pastEventTypes())
            DropdownMenuItem<EventType?>(
              value: type,
              child: Text(_eventTypeName(type, localizations)),
            ),
        ],
        onChanged: (type) => setState(() => _selectedPastType = type),
      ),
    );
  }

  /// A dropdown with its label beside it. A screen reader hears the label as
  /// part of the dropdown, rather than as separate text.
  Widget _labelledDropdown({required String label, required Widget dropdown}) {
    final theme = Theme.of(context);
    return Semantics(
      label: label,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Text(
              label,
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.appColors.secondaryText,
              ),
            ),
          ),
          const SizedBox(width: 12),
          dropdown,
        ],
      ),
    );
  }

  /// The types that have a past event, in the order of [EventType].
  List<EventType> _pastEventTypes() => [
    for (final type in EventType.values)
      if (_pastEvents.any((event) => event.eventType == type)) type,
  ];

  String _eventTypeName(EventType type, AppLocalizations localizations) =>
      switch (type) {
        EventType.weeklyPooja => localizations.weeklyPooja,
        EventType.specialEvent => localizations.specialEvents,
        EventType.other => localizations.other,
      };

  Widget _buildSpecialEventsView() {
    return _buildGroupedListView(_specialEvents);
  }

  Widget _buildEventListForCalendar() {
    final endDate = _selectedDay!.add(
      const Duration(days: 90),
    ); // Show 3 months of upcoming events from selected day
    final eventsToShow = _allEvents.where((event) {
      final eventDate = event.startTime.toDate();
      return (eventDate.isAfter(_selectedDay!) ||
              isSameDay(eventDate, _selectedDay)) &&
          eventDate.isBefore(endDate);
    }).toList();

    return _buildGroupedListView(eventsToShow, selectedDate: _selectedDay);
  }

  Widget _buildEventCard(Event event, {required bool isSelected}) {
    final locale = Localizations.localeOf(context).languageCode;
    final theme = Theme.of(context);

    final title = locale == 'mr' ? event.titleMr : event.titleEn;
    final location =
        (locale == 'mr' ? event.locationMr : event.locationEn) ?? '';
    final rawDetails =
        (locale == 'mr' ? event.detailsMr : event.detailsEn) ?? '';

    final details = convertTextTimings(
      rawDetails,
      event.startTime.toDate(),
      locale,
    );

    final startTime = formatTimeDetailed(event.startTime.toDate(), locale);
    final String? endTime = event.endTime != null
        ? formatTimeDetailed(event.endTime!.toDate(), locale)
        : null;

    final eventDateString = formatDateWithDay(event.startTime.toDate(), locale);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: theme.cardTheme.elevation,
      color: isSelected ? theme.colorScheme.primary : theme.cardTheme.color,
      shape: isSelected
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: theme.colorScheme.primary, width: 2),
            )
          : theme.cardTheme.shape,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eventDateString,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: isSelected
                    ? theme.colorScheme.onPrimary.withValues(alpha: 0.8)
                    : theme.appColors.secondaryText,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: isSelected
                    ? theme.colorScheme.onPrimary
                    : theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.access_time,
                  size: 16,
                  color: isSelected
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  endTime != null ? '$startTime - $endTime' : startTime,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: isSelected
                        ? theme.colorScheme.onPrimary
                        : theme.appColors.secondaryText,
                  ),
                ),
              ],
            ),
            if (location.isNotEmpty) ...[
              const SizedBox(height: 8),
              InkWell(
                onTap: event.address != null
                    ? () => _launchMaps(event.address!)
                    : null,
                child: Row(
                  children: [
                    Icon(
                      Icons.location_on,
                      size: 16,
                      color: isSelected
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        location,
                        style: TextStyle(
                          decoration: event.address != null
                              ? TextDecoration.underline
                              : TextDecoration.none,
                          color: isSelected
                              ? theme.colorScheme.onPrimary
                              : (event.address != null
                                    ? theme.colorScheme.primary
                                    : theme.appColors.secondaryText),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (details.isNotEmpty) ...[
              const SizedBox(height: 12),
              Divider(
                color: isSelected
                    ? theme.colorScheme.onPrimary.withValues(alpha: 0.3)
                    : theme.appColors.divider,
              ),
              const SizedBox(height: 4),
              Text(
                details,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isSelected
                      ? theme.colorScheme.onPrimary
                      : theme.appColors.secondaryText,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
