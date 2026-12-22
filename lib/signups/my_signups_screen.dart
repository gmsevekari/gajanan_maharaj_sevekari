import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/widgets/fitted_app_bar_title.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/signup.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_entry.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_entry_details.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_slot.dart';
import 'package:gajanan_maharaj_sevekari/notifications/signup_reminder_permission_hint.dart';
import 'package:gajanan_maharaj_sevekari/notifications/signup_reminder_subscriptions.dart';
import 'package:gajanan_maharaj_sevekari/providers/signup_service.dart';
import 'package:gajanan_maharaj_sevekari/signups/widgets/claim_my_signup_dialog.dart';
import 'package:gajanan_maharaj_sevekari/signups/widgets/my_signups_section.dart';
import 'package:gajanan_maharaj_sevekari/signups/widgets/signup_entry_edit_dialog.dart';
import 'package:gajanan_maharaj_sevekari/signups/widgets/signup_mobile_app_notice.dart';
import 'package:gajanan_maharaj_sevekari/signups/widgets/sponsorship_payment_sheet.dart';
import 'package:gajanan_maharaj_sevekari/utils/event_timezone.dart';
import 'package:gajanan_maharaj_sevekari/utils/routes.dart';
import 'package:gajanan_maharaj_sevekari/utils/sponsorship_slot_generator.dart';
import 'package:gajanan_maharaj_sevekari/widgets/phone_number_field.dart';
import 'package:gajanan_maharaj_sevekari/widgets/themed_icon.dart';
import 'package:gajanan_maharaj_sevekari/widgets/english_only.dart';
import 'package:intl/intl.dart';

/// The devotee's own claimed entries on a sign-up signup, reached from
/// [SignupDetailScreen]'s "My Sign Ups" card. Splits entries into
/// Upcoming/Past by their slot's date, matching [SignupSlotsScreen]'s own
/// split - an entry whose slot has no date is treated as upcoming, since
/// there's no basis to call it past. Upcoming entries can be edited
/// (name, phone, email, pledge, note) or cancelled. "Claim My Sign Up" links
/// entries made with a phone number (by an admin, or on another device) to
/// this device.
class MySignupsScreen extends StatefulWidget {
  final String signupId;
  final String deviceId;

  /// Optional parent [Signup]; when it is a sponsorship sign-up, tapping an
  /// entry opens its Zelle / payment details screen.
  final Signup? signup;

  /// Optional Firebase Auth UID (anonymous or signed-in) used to load
  /// server-booked sponsorship entries alongside legacy [deviceId] entries.
  final String? ownerUid;

  /// The sign-up's group, used for the country code a new phone number
  /// starts with when editing an entry.
  final String? groupId;

  /// Whether claiming entries needs the sign-up's join code.
  final bool requiresJoinCode;

  /// Injected for testing; defaults to [FirebaseFirestore.instance].
  @visibleForTesting
  final FirebaseFirestore? firestore;

  /// Injected for testing.
  @visibleForTesting
  final SignupService? signupService;

  /// Injected for testing; keeps this device's reminder subscriptions in line
  /// with its entries after a claim or a cancellation.
  @visibleForTesting
  final SignupReminderSubscriptions? reminders;

  /// Injected for testing; nudges the devotee to allow notifications, once,
  /// after they claim their sign-up.
  @visibleForTesting
  final SignupReminderPermissionHint reminderHint;

  /// Whether this is the web app, where "Claim My Sign Up" is disabled (it
  /// is done in the mobile app); replaceable in tests.
  @visibleForTesting
  final bool isWeb;

  const MySignupsScreen({
    super.key,
    required this.signupId,
    required this.deviceId,
    this.signup,
    this.ownerUid,
    this.groupId,
    this.requiresJoinCode = false,
    this.firestore,
    this.signupService,
    this.reminders,
    this.reminderHint = const SignupReminderPermissionHint(),
    this.isWeb = kIsWeb,
  });

  @override
  State<MySignupsScreen> createState() => _MySignupsScreenState();
}

class _MySignupsScreenState extends State<MySignupsScreen>
    with SingleTickerProviderStateMixin {
  late final SignupService _service;
  late final TabController _tabController;
  late final Stream<List<SignupEntry>> _entriesStream;
  late final Stream<List<SignupSlot>> _slotsStream;
  late final SignupReminderSubscriptions _reminders;

  @override
  void initState() {
    super.initState();
    _service =
        widget.signupService ?? SignupService(firestore: widget.firestore);
    _tabController = TabController(length: 2, vsync: this);
    _entriesStream = _service.getMyEntries(
      widget.signupId,
      deviceId: widget.deviceId,
      ownerUid: widget.ownerUid,
    );
    _slotsStream = _service.getSlots(widget.signupId);
    _reminders =
        widget.reminders ??
        SignupReminderSubscriptions(
          signupService: _service,
          deviceId: () async => widget.deviceId,
        );
    // Opening the sign-ups is a chance to catch up on what changed elsewhere:
    // an admin removing an entry or giving a slot its date.
    unawaited(_syncReminders());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _confirmCancelEntry(SignupEntry entry, AppLocalizations l10n) {
    showEnglishDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.signupCancelSignupConfirmTitle),
        content: Text(l10n.signupCancelSignupConfirmMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(l10n.no),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              _cancelEntry(entry, l10n);
            },
            child: Text(
              l10n.yes,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _claimMine(AppLocalizations l10n) async {
    final claimed = await showEnglishDialog<bool>(
      context: context,
      builder: (_) => ClaimMySignupDialog(
        signupId: widget.signupId,
        deviceId: widget.deviceId,
        requiresJoinCode: widget.requiresJoinCode,
        signupService: _service,
        defaultCountryCode: defaultCountryCodeFor(context, widget.groupId),
      ),
    );
    if (claimed != true) return;
    unawaited(_syncReminders());
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(l10n.signupClaimMySignupSuccess)));
    unawaited(widget.reminderHint.showIfNeeded(context, l10n));
  }

  bool _usesPrivateDetails(SignupEntry entry) =>
      entry.ownerUid != null || (widget.signup?.isSundaySchedule ?? false);

  Future<void> _editEntry(SignupEntry entry, AppLocalizations l10n) async {
    var enriched = entry;
    if (_usesPrivateDetails(entry) && entry.id != null) {
      try {
        final priv = await _service.fetchPrivateDetails(
          widget.signupId,
          entry.id!,
        );
        if (priv != null) enriched = entry.withPrivateDetails(priv);
      } on Exception catch (error) {
        debugPrint('MySignupsScreen._editEntry private fetch failed: $error');
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(l10n.signupEntryEditError)));
        return;
      }
    }
    if (!mounted) return;
    showEnglishDialog(
      context: context,
      builder: (_) => SignupEntryEditDialog(
        entry: enriched,
        showContactActions: false,
        requirePhone: true,
        defaultCountryCode: defaultCountryCodeFor(context, widget.groupId),
        onSave: (details) => _saveEntry(enriched, details, l10n),
      ),
    );
  }

  /// Saves the edit. Returns null on success (and says so in a snackbar), or
  /// the message for the dialog to show so the devotee can fix the input.
  Future<String?> _saveEntry(
    SignupEntry entry,
    SignupEntryDetails details,
    AppLocalizations l10n,
  ) async {
    try {
      if (_usesPrivateDetails(entry)) {
        final result = await _service.updateMyEntryViaFunction(
          signupId: widget.signupId,
          entryId: entry.id!,
          name: details.name,
          phone: details.phone,
          email: details.email,
          gotra: entry.gotra,
          paymentMethod: entry.paymentMethod,
          note: details.note,
        );
        if (result['status'] == 'SUCCESS') {
          if (mounted) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(content: Text(l10n.signupEntryEditSuccess)),
              );
          }
          return null;
        }
        return l10n.signupEntryEditError;
      }
      final result = await _service.updateOwnEntry(
        signupId: widget.signupId,
        entryId: entry.id!,
        name: details.name,
        phone: details.phone,
        email: details.email,
        pledgeAmount: details.pledgeAmount,
        note: details.note,
      );
      switch (result['error']) {
        case null:
          if (mounted) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(content: Text(l10n.signupEntryEditSuccess)),
              );
          }
          return null;
        case 'duplicate_entry':
          return l10n.signupDuplicateEntryError;
        default:
          return l10n.signupEntryEditError;
      }
    } on Exception catch (error) {
      debugPrint('MySignupsScreen._saveEntry error: $error');
      return l10n.signupEntryEditError;
    }
  }

  /// Brings this device's reminder subscriptions in line with its entries
  /// (on opening, and after a claim or a cancellation). Best effort: the
  /// change already worked, and the next app start tries again.
  Future<void> _syncReminders() async {
    try {
      await _reminders.syncSignup(widget.signupId);
    } on Exception catch (error) {
      debugPrint('MySignupsScreen: reminder sync failed: $error');
    }
  }

  Future<void> _openPaymentDetails(SignupEntry entry, SignupSlot? slot) async {
    final signup = widget.signup;
    if (signup == null || !signup.isSponsorship) return;
    SignupEntryPrivateDetails? priv;
    if (entry.id != null) {
      try {
        priv = await _service.fetchPrivateDetails(widget.signupId, entry.id!);
      } catch (e) {
        debugPrint('MySignupsScreen._openPaymentDetails fetch failed: $e');
      }
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SponsorshipPaymentScreen(
          signup: signup,
          slots: slot != null ? [slot] : const [],
          sponsorName: entry.name,
          gotra: priv?.gotra ?? entry.gotra,
          email: priv?.email ?? entry.email,
          paymentMethod:
              priv?.paymentMethod ??
              entry.paymentMethod ??
              SignupPaymentMethod.zelle,
          isPostBooking: false,
        ),
      ),
    );
  }

  Future<void> _changeEntryDate(
    SignupEntry entry,
    List<SignupSlot> allSlots,
    AppLocalizations l10n,
  ) async {
    final now = DateTime.now();
    Map<String, String> blocked = const {};
    final groupId = widget.signup?.groupId ?? widget.groupId;
    if (groupId != null && groupId.isNotEmpty) {
      try {
        blocked = await _service.fetchSpecialEventBlockedSundays(groupId);
      } on Exception catch (e) {
        debugPrint('MySignupsScreen._changeEntryDate events fetch failed: $e');
      }
    }
    if (!mounted) return;

    // Pick one open slot per available upcoming Sunday (excluding blocked dates
    // and the slot currently held by this entry).
    final availableByDate = <String, SignupSlot>{};
    for (final s in allSlots) {
      if (s.id == null || s.id == entry.slotId) continue;
      if (s.isPast(now) || s.claimedCount >= s.capacity) continue;
      final dateKey = SponsorshipSlotGenerator.slotDateKey(s);
      if (dateKey != null && blocked.containsKey(dateKey)) continue;
      final groupKey = dateKey ?? s.id!;
      availableByDate.putIfAbsent(groupKey, () => s);
    }

    final sortedKeys = availableByDate.keys.toList()..sort();
    if (sortedKeys.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(l10n.signupNoOtherDatesError)),
        );
      return;
    }

    final chosenSlot = await showEnglishDialog<SignupSlot>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.signupChangeDateButton),
        content: SizedBox(
          width: 360,
          height: 360,
          child: ListView.builder(
            itemCount: sortedKeys.length,
            itemBuilder: (_, i) {
              final slot = availableByDate[sortedKeys[i]]!;
              final dateText = slot.startAt != null
                  ? () {
                      final w = utcToWallClock(slot.startAt!, slot.timezone);
                      return DateFormat(
                        'EEE, MMM d, yyyy',
                      ).format(DateTime(w.year, w.month, w.day));
                    }()
                  : slot.labelEn;
              return ListTile(
                dense: true,
                title: Text(dateText),
                subtitle: Text(slot.labelEn),
                onTap: () => Navigator.pop(ctx, slot),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
        ],
      ),
    );
    if (chosenSlot == null || !mounted) return;

    try {
      final res = await _service.rescheduleEntryViaFunction(
        signupId: widget.signupId,
        entryId: entry.id!,
        newSlotId: chosenSlot.id!,
      );
      if (!mounted) return;
      if (res['status'] == 'SUCCESS') {
        unawaited(_syncReminders());
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text(l10n.signupDateUpdatedSuccess)),
          );
      } else {
        final msg = switch (res['status']) {
          'SLOT_FULL' => l10n.signupSlotFullError,
          'FESTIVAL_BLOCKED' => l10n.signupSundayBlockedError,
          _ => l10n.signupEntryEditError,
        };
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(msg)));
      }
    } on Exception catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.signupEntryEditError)));
    }
  }

  Future<void> _cancelEntry(SignupEntry entry, AppLocalizations l10n) async {
    try {
      if (_usesPrivateDetails(entry)) {
        final res = await _service.cancelEntryViaFunction(
          signupId: widget.signupId,
          entryId: entry.id!,
        );
        if (res['status'] != 'SUCCESS') {
          throw Exception('cancelEntry failed: ${res['status']}');
        }
      } else {
        await _service.cancelEntry(widget.signupId, entry.id!);
      }
      unawaited(_syncReminders());
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.signupCancelSignupSuccess)));
    } on Exception catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.signupCancelSignupError)));
    }
  }

  @override
  Widget build(BuildContext context) => EnglishOnly(builder: _buildScreen);

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: FittedAppBarTitle(l10n.signupMySignupsHeading),
        bottom: TabBar(
          controller: _tabController,
          // The default label colour is the theme's primary, which is the
          // app bar's own colour, so the selected tab's name was invisible.
          labelColor: theme.colorScheme.onPrimary,
          unselectedLabelColor: theme.colorScheme.onPrimary.withValues(
            alpha: 0.7,
          ),
          indicatorColor: theme.colorScheme.onPrimary,
          tabs: [
            Tab(text: l10n.signupUpcomingTab),
            Tab(text: l10n.signupPastTab),
          ],
        ),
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
            icon: const ThemedIcon(LogicalIcon.settings),
            onPressed: () => Navigator.pushNamed(context, Routes.settings),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              children: [
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const Key('claimMySignupButton'),
                    icon: const Icon(Icons.link),
                    label: Text(l10n.signupClaimMySignupButton),
                    onPressed: widget.isWeb ? null : () => _claimMine(l10n),
                  ),
                ),
                if (widget.isWeb)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: SignupMobileAppNotice(),
                  ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<SignupSlot>>(
              stream: _slotsStream,
              builder: (context, slotsSnapshot) {
                final slots = slotsSnapshot.data ?? const [];

                return StreamBuilder<List<SignupEntry>>(
                  stream: _entriesStream,
                  builder: (context, entriesSnapshot) {
                    if (entriesSnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final entries = entriesSnapshot.data ?? const [];
                    final now = DateTime.now();
                    final upcoming = <SignupEntry>[];
                    final past = <SignupEntry>[];
                    for (final entry in entries) {
                      final slot = slots
                          .where((s) => s.id == entry.slotId)
                          .firstOrNull;
                      if (slot?.isPast(now) ?? false) {
                        past.add(entry);
                      } else {
                        upcoming.add(entry);
                      }
                    }

                    final onTapEntry = (widget.signup?.isSponsorship ?? false)
                        ? _openPaymentDetails
                        : null;

                    return TabBarView(
                      physics: const NeverScrollableScrollPhysics(),
                      controller: _tabController,
                      children: [
                        MySignupsSection(
                          entries: upcoming,
                          slots: slots,
                          onCancelEntry: (entry) =>
                              _confirmCancelEntry(entry, l10n),
                          onEditEntry: (entry) => _editEntry(entry, l10n),
                          onChangeDateEntry:
                              (widget.signup?.isPrasad ?? false)
                                  ? (entry) =>
                                      _changeEntryDate(entry, slots, l10n)
                                  : null,
                          onTapEntry: onTapEntry,
                          emptyMessage: l10n.signupNoMySignups,
                        ),
                        MySignupsSection(
                          entries: past,
                          slots: slots,
                          onTapEntry: onTapEntry,
                          emptyMessage: l10n.signupNoMySignups,
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
