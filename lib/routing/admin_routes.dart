import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_add_group_admin_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_dashboard_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_gajanan_maharaj_group_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_login_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_manage_group_admins_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_parayan_coordination_dashboard_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_parayan_create_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_parayan_create_with_allocation_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_temple_notifications_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/admin_typo_reports_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/group_namjap/admin_group_namjap_create_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/group_namjap/admin_group_namjap_dashboard.dart';
import 'package:gajanan_maharaj_sevekari/admin/signups/admin_create_signup_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/signups/admin_signups_dashboard.dart';
import 'package:gajanan_maharaj_sevekari/admin/vaari/admin_vaari_create_screen.dart';
import 'package:gajanan_maharaj_sevekari/admin/vaari/admin_vaari_dashboard.dart';
import 'package:gajanan_maharaj_sevekari/models/admin_user.dart';
import 'package:gajanan_maharaj_sevekari/routing/route_guards.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';

const _groupAdmin = 'group_admin';
const _parayanRoles = ['parayan_coordinator', _groupAdmin];
const _namjapRoles = ['namjap_coordinator', _groupAdmin];
const _vaariRoles = ['vaari_coordinator', _groupAdmin];
const _signupRoles = ['signup_coordinator', _groupAdmin];
const _anyCoordinatorRoles = [
  'parayan_coordinator',
  'namjap_coordinator',
  'vaari_coordinator',
  'signup_coordinator',
  _groupAdmin,
];

/// The admin screens opened by name. Each checks the signed-in admin's roles.
final Map<String, WidgetBuilder> adminRoutes = {
  Routes.adminLogin: (context) => const AdminLoginScreen(),
  Routes.adminDashboard: (context) => const AdminDashboardScreen(),
  Routes.adminTempleNotifications: adminRoute([
    'temple_admin',
  ], (_) => const AdminTempleNotificationsScreen()),
  Routes.adminParayanCoordination: adminRoute(
    _parayanRoles,
    (admin) => AdminParayanCoordinationDashboardScreen(adminUser: admin),
  ),
  Routes.adminCreateParayan: adminRoute(
    _parayanRoles,
    (admin) => AdminParayanCreateScreen(adminUser: admin),
  ),
  Routes.adminCreateParayanWithAllocation: adminRoute(
    _parayanRoles,
    (admin) => AdminParayanCreateWithAllocationScreen(adminUser: admin),
  ),
  Routes.adminGajananMaharajGroups: adminRouteWithArguments(
    _anyCoordinatorRoles,
    (admin, extra) => AdminGajananMaharajGroupScreen(
      adminUser: admin,
      mode: extra['mode'] as String? ?? '',
    ),
  ),
  Routes.adminTypoReports: adminRoute([
    'app_developer',
  ], (_) => const AdminTypoReportsScreen()),
  Routes.adminGroupNamjapDashboard: adminRouteWithArguments(
    _namjapRoles,
    (admin, _) => AdminGroupNamjapDashboard(adminUser: admin),
  ),
  Routes.adminCreateGroupNamjap: adminRoute(
    _namjapRoles,
    (admin) => AdminGroupNamjapCreateScreen(adminUser: admin),
  ),
  Routes.adminVaariDashboard: adminRouteWithArguments(
    _vaariRoles,
    (admin, _) => AdminVaariDashboard(adminUser: admin),
  ),
  Routes.adminCreateVaari: adminRoute(
    _vaariRoles,
    (admin) => AdminVaariCreateScreen(adminUser: admin),
  ),
  Routes.adminSignupsDashboard: adminRouteWithArguments(
    _signupRoles,
    (admin, _) => AdminSignupsDashboard(adminUser: admin),
  ),
  Routes.adminCreateSignup: adminRoute(
    _signupRoles,
    (admin) => AdminCreateSignupScreen(adminUser: admin),
  ),
  Routes.adminManageGroupAdmins: _manageGroupAdmins,
  Routes.adminAddGroupAdmin: _addGroupAdmin,
};

/// Super admins, and group admins who have a group of their own.
bool _managesAdmins(AdminUser admin) =>
    admin.hasRole('super_admin') ||
    (admin.hasRole(_groupAdmin) && admin.groupId != null);

Widget _manageGroupAdmins(BuildContext context) {
  final admin = routeArguments(context) as AdminUser;
  if (!_managesAdmins(admin)) return accessDenied();
  return AdminManageGroupAdminsScreen(currentAdmin: admin);
}

Widget _addGroupAdmin(BuildContext context) {
  final args = routeArguments(context);
  final extra = args is Map<String, dynamic> ? args : <String, dynamic>{};
  final current = args is AdminUser
      ? args
      : extra['currentAdmin'] as AdminUser?;
  if (current == null) {
    return routeMessage('Error: Missing AdminUser arguments');
  }
  if (!_managesAdmins(current)) return accessDenied();
  return AdminAddGroupAdminScreen(
    currentAdmin: current,
    adminToEdit: extra['adminToEdit'] as AdminUser?,
  );
}
