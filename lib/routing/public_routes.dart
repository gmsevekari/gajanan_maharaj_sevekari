import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/event_calendar/event_calendar_screen.dart';
import 'package:gajanan_maharaj_sevekari/gallery/gallery_screen.dart';
import 'package:gajanan_maharaj_sevekari/home/home_screen.dart';
import 'package:gajanan_maharaj_sevekari/home/nityopasana_consolidated_screen.dart';
import 'package:gajanan_maharaj_sevekari/jap_mala/group_namjap_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/jap_mala/group_namjap_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/jap_mala/individual_namjap_screen.dart';
import 'package:gajanan_maharaj_sevekari/jap_mala/namjap_screen.dart';
import 'package:gajanan_maharaj_sevekari/notifications/user_notifications_screen.dart';
import 'package:gajanan_maharaj_sevekari/onboarding/group_selection_screen.dart';
import 'package:gajanan_maharaj_sevekari/other/favorite_item_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/other/favorites_screen.dart';
import 'package:gajanan_maharaj_sevekari/parayan/parayan_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/routing/route_guards.dart';
import 'package:gajanan_maharaj_sevekari/sankalp/sankalp_screen.dart';
import 'package:gajanan_maharaj_sevekari/settings/settings_screen.dart';
import 'package:gajanan_maharaj_sevekari/shared/gajanan_maharaj_group_screen.dart';
import 'package:gajanan_maharaj_sevekari/signups/signup_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/signups/signups_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/splash/splash_screen.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';
import 'package:gajanan_maharaj_sevekari/vaari/vaari_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/vaari/vaari_list_screen.dart';

/// The routes anyone can open.
final Map<String, WidgetBuilder> publicRoutes = {
  Routes.splash: (context) => const SplashScreen(),
  Routes.home: (context) => const HomeScreen(),
  Routes.calendar: (context) => const EventCalendarScreen(),
  Routes.gallery: (context) => const GalleryScreen(),
  Routes.settings: (context) => const SettingsScreen(),
  Routes.sankalp: (context) => const SankalpScreen(),
  Routes.naamjap: (context) => const NamjapScreen(),
  Routes.individualNamjap: (context) => const IndividualNamjapScreen(),
  Routes.groupNamjap: _groupList(
    (groupId, groupName) =>
        GroupNamjapListScreen(groupId: groupId, groupName: groupName),
  ),
  Routes.groupNamjapDetail: _eventDetail(
    'GroupNamjapDetail',
    (eventId, joinCode) =>
        GroupNamjapDetailScreen(eventId: eventId, prefilledJoinCode: joinCode),
  ),
  Routes.vaariList: _groupList(
    (groupId, groupName) =>
        VaariListScreen(groupId: groupId, groupName: groupName),
  ),
  Routes.vaariDetail: _eventDetail(
    'VaariDetail',
    (eventId, joinCode) =>
        VaariDetailScreen(eventId: eventId, prefilledJoinCode: joinCode),
  ),
  Routes.userNotifications: (context) => const UserNotificationsScreen(),
  Routes.gajananMaharajGroups: (context) => const GajananMaharajGroupScreen(),
  Routes.parayanList: _groupList(
    (groupId, groupName) =>
        ParayanListScreen(groupId: groupId, groupName: groupName),
  ),
  Routes.nityopasanaConsolidated: (context) =>
      const NityopasanaConsolidatedScreen(),
  Routes.favorites: (context) => const FavoritesScreen(),
  Routes.favoriteItemList: (context) => const FavoriteItemListScreen(),
  Routes.signupsList: _groupList(
    (groupId, groupName) =>
        SignupsListScreen(groupId: groupId, groupName: groupName),
  ),
  Routes.signupDetail: _signupDetail,
  Routes.onboarding: (context) => const GroupSelectionScreen(),
};

/// A list that can be narrowed to one group.
WidgetBuilder _groupList(
  Widget Function(String? groupId, String? groupName) screen,
) => (context) {
  final args = routeArguments(context) as Map?;
  return screen(args?['groupId'], args?['groupName']);
};

/// An event named by its id alone, or by a map with an optional join code.
WidgetBuilder _eventDetail(
  String name,
  Widget Function(String eventId, String? joinCode) screen,
) => (context) {
  final args = routeArguments(context);
  final eventId = switch (args) {
    final String id => id,
    Map() => args['id'] as String?,
    _ => null,
  };
  if (eventId == null) {
    return routeMessage('Error: Missing or invalid $name arguments');
  }
  return screen(eventId, args is Map ? args['joinCode'] as String? : null);
};

Widget _signupDetail(BuildContext context) {
  final args = routeArguments(context);
  final signupId = switch (args) {
    final String id => id,
    Map() => args['signupId'] as String? ?? args['id'] as String?,
    _ => null,
  };
  if (signupId == null) {
    return routeMessage('Error: Missing SignupDetail arguments');
  }
  return SignupDetailScreen(signupId: signupId);
}
