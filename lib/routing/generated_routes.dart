import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/about_maharaj/about_maharaj_screen.dart';
import 'package:gajanan_maharaj_sevekari/aarti/aarti_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_parayan_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_parayan_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/group_namjap/admin_group_namjap_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/group_namjap/admin_group_namjap_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/signups/admin_signup_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/vaari/admin_vaari_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/vaari/admin_vaari_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/donations/donations_screen.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/admin_user.dart';
import 'package:gajanan_maharaj_sevekari/models/app_config.dart';
import 'package:gajanan_maharaj_sevekari/models/parayan_event.dart';
import 'package:gajanan_maharaj_sevekari/namavali/namavali_screen.dart';
import 'package:gajanan_maharaj_sevekari/parayan/parayan_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/parayan/preallocated_parayan_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/routing/route_guards.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_detail_screen.dart';
import 'package:gajanan_maharaj_sevekari/shared/content_list_screen.dart';
import 'package:gajanan_maharaj_sevekari/shared/linked_content_screen.dart';
import 'package:gajanan_maharaj_sevekari/signups/signups_screen.dart';
import 'package:gajanan_maharaj_sevekari/social_media/social_media_screen.dart';
import 'package:gajanan_maharaj_sevekari/story/story_type_picker_screen.dart';
import 'package:gajanan_maharaj_sevekari/utils/group_utils.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';

/// The routes built from their arguments; null for a name it does not know.
Route<dynamic>? onGenerateAppRoute(RouteSettings settings) {
  final builder =
      _linkedContentRoute(settings) ??
      _deityRoute(settings) ??
      _parayanRoute(settings) ??
      _adminRoute(settings);
  return builder == null ? null : MaterialPageRoute(builder: builder);
}

WidgetBuilder? _linkedContentRoute(RouteSettings settings) {
  if (settings.name != Routes.linkedContent) return null;
  final args = settings.arguments;
  final assetPath = args is Map ? '${args['assetPath']}' : '';
  return (_) => LinkedContentScreen(assetPath: assetPath);
}

/// The screens about one deity, which is their argument.
final Map<String, Widget Function(BuildContext, DeityConfig)> _deityScreens = {
  Routes.aarti: (_, deity) => AartiScreen(deity: deity),
  Routes.aboutMaharaj: (_, deity) => AboutMaharajScreen(deity: deity),
  Routes.donations: (_, deity) => DonationsScreen(deity: deity),
  Routes.signups: (_, deity) => SignupsScreen(deity: deity),
  Routes.socialMedia: (_, deity) => SocialMediaScreen(deity: deity),
  Routes.namavali: (_, deity) => NamavaliScreen(deity: deity),
  Routes.stories: (_, deity) => StoryTypePickerScreen(deity: deity),
  Routes.songs: (context, deity) => ContentListScreen(
    deity: deity,
    title: AppLocalizations.of(context)!.songTitle,
    contentType: ContentType.song,
    content: deity.songs!,
  ),
};

WidgetBuilder? _deityRoute(RouteSettings settings) {
  final screen = _deityScreens[settings.name];
  if (screen == null) return null;
  final deity = settings.arguments;
  if (deity is! DeityConfig) {
    return (_) => routeMessage('Error: Missing DeityConfig arguments');
  }
  return (context) => screen(context, deity);
}

WidgetBuilder? _parayanRoute(RouteSettings settings) {
  final args = settings.arguments;
  switch (settings.name) {
    case Routes.parayanDetail:
      return _parayanDetail(args);
    case Routes.adminParayanDetail:
      final event = args as ParayanEvent;
      return (_) => AdminParayanDetailScreen(event: event);
    case Routes.adminParayanList:
      final list = args as Map<String, dynamic>;
      return (_) => AdminParayanListScreen(
        title: list['title'] as String,
        statusFilter: list['statusFilter'] as String,
        groupId: list['groupId'] as String?,
      );
    default:
      return null;
  }
}

/// A parayan given as an event, or as a map with an id from a link.
WidgetBuilder? _parayanDetail(Object? args) {
  final event = args is ParayanEvent ? args : null;
  final String? eventId = event?.id ?? (args is Map ? args['id'] : null);
  final String? joinCode = args is Map ? args['joinCode'] : null;

  if (eventId == null) return null;
  if (eventId.startsWith(GroupConstants.gunjan)) {
    return (_) =>
        PreallocatedParayanDetailScreen(event: event, eventId: eventId);
  }
  if (event != null) return (_) => ParayanDetailScreen(event: event);
  return (_) =>
      ParayanDetailScreen(eventId: eventId, prefilledJoinCode: joinCode);
}

typedef _AdminScreen = Widget Function(AdminUser, Map<String, dynamic>);

/// Admin screens that take a map with the admin and what to show, keyed by
/// route: the screen's name, who may open it, and how to build it.
final Map<String, (String, List<String>, _AdminScreen)> _adminScreens = {
  Routes.adminGroupNamjapDetail: (
    'AdminGroupNamjapDetailScreen',
    ['namjap_coordinator', 'group_admin'],
    (admin, args) => AdminGroupNamjapDetailScreen(
      eventId: args['eventId'] as String,
      adminUser: admin,
    ),
  ),
  Routes.adminGroupNamjapList: (
    'AdminGroupNamjapListScreen',
    ['namjap_coordinator', 'group_admin'],
    (admin, args) => AdminGroupNamjapListScreen(
      status: args['status'] as String,
      adminUser: admin,
    ),
  ),
  Routes.adminVaariDetail: (
    'AdminVaariDetailScreen',
    ['vaari_coordinator', 'group_admin'],
    (admin, args) => AdminVaariDetailScreen(
      eventId: args['eventId'] as String,
      adminUser: admin,
    ),
  ),
  Routes.adminVaariList: (
    'AdminVaariListScreen',
    ['vaari_coordinator', 'group_admin'],
    (admin, args) => AdminVaariListScreen(
      status: args['status'] as String,
      adminUser: admin,
    ),
  ),
  Routes.adminSignupDetail: (
    'AdminSignupDetailScreen',
    ['signup_coordinator', 'group_admin'],
    (admin, args) => AdminSignupDetailScreen(
      signupId: args['signupId'] as String?,
      adminUser: admin,
    ),
  ),
};

WidgetBuilder? _adminRoute(RouteSettings settings) {
  final entry = _adminScreens[settings.name];
  if (entry == null) return null;
  final (name, roles, screen) = entry;
  final args = settings.arguments;
  if (args is! Map<String, dynamic>) {
    return (_) => routeMessage('Error: Missing $name arguments');
  }
  final admin = args['adminUser'] as AdminUser?;
  if (admin == null || !admin.hasAnyRole(roles)) return (_) => accessDenied();
  return (_) => screen(admin, args);
}
