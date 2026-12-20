import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/models/admin_user.dart';

/// A page that only says why the screen could not be opened.
Widget routeMessage(String message) =>
    Scaffold(body: Center(child: Text(message)));

Widget accessDenied() => routeMessage('Access Denied');

Object? routeArguments(BuildContext context) =>
    ModalRoute.of(context)?.settings.arguments;

/// A screen whose route argument is the signed-in admin, who needs one of
/// [roles].
WidgetBuilder adminRoute(
  List<String> roles,
  Widget Function(AdminUser admin) screen,
) => (context) {
  final args = routeArguments(context);
  if (args is! AdminUser || !args.hasAnyRole(roles)) return accessDenied();
  return screen(args);
};

/// As [adminRoute], but the admin may also come in a map under `adminUser`,
/// alongside other arguments.
WidgetBuilder adminRouteWithArguments(
  List<String> roles,
  Widget Function(AdminUser admin, Map<String, dynamic> extra) screen,
) => (context) {
  final args = routeArguments(context);
  final extra = args is Map<String, dynamic> ? args : <String, dynamic>{};
  final admin = args is AdminUser ? args : extra['adminUser'] as AdminUser?;
  if (admin == null) return routeMessage('Error: Missing AdminUser arguments');
  if (!admin.hasAnyRole(roles)) return accessDenied();
  return screen(admin, extra);
};
