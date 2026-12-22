import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/signup.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_slot.dart';
import 'package:gajanan_maharaj_sevekari/utils/event_timezone.dart';
import 'package:gajanan_maharaj_sevekari/utils/sponsorship_slot_generator.dart';
import 'package:intl/intl.dart';

/// Groups sponsorship [SignupSlot]s by Sunday so a devotee can pick Vastra,
/// Haar, or both for a single upcoming Sunday.
class SponsorshipSundayList extends StatefulWidget {
  final Signup signup;
  final List<SignupSlot> upcomingSlots;
  final List<SignupSlot> allSlots;
  final Map<String, String> blockedSundays;
  final bool canClaim;
  final void Function(List<SignupSlot> selectedSlots) onBookSlots;

  const SponsorshipSundayList({
    super.key,
    required this.signup,
    required this.upcomingSlots,
    required this.allSlots,
    this.blockedSundays = const {},
    required this.canClaim,
    required this.onBookSlots,
  });

  @override
  State<SponsorshipSundayList> createState() => _SponsorshipSundayListState();
}

class _SponsorshipSundayListState extends State<SponsorshipSundayList> {
  String? _selectedDateKey;
  final Set<String> _selectedSlotIds = {};

  String _formatAmount(double amount) =>
      amount == amount.roundToDouble()
          ? amount.toInt().toString()
          : amount.toStringAsFixed(2);

  /// Counts total claimed slots for [seva] in [monthKey] across all slots.
  int _monthClaimedCount(String monthKey, String seva) {
    var total = 0;
    for (final s in widget.allSlots) {
      if (s.seva == seva &&
          SponsorshipSlotGenerator.slotMonthKey(s) == monthKey) {
        total += s.claimedCount;
      }
    }
    return total;
  }

  bool _isSlotClaimable(SignupSlot slot, Map<String, int> maxPerMonth) {
    if (slot.id == null || slot.claimedCount >= slot.capacity) return false;
    final dateKey = SponsorshipSlotGenerator.slotDateKey(slot);
    if (dateKey != null && widget.blockedSundays.containsKey(dateKey)) {
      return false;
    }
    final monthKey = SponsorshipSlotGenerator.slotMonthKey(slot);
    final seva = slot.seva;
    if (seva != null &&
        monthKey != null &&
        maxPerMonth.containsKey(seva) &&
        _monthClaimedCount(monthKey, seva) >= maxPerMonth[seva]!) {
      return false;
    }
    return true;
  }

  @override
  void didUpdateWidget(covariant SponsorshipSundayList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedSlotIds.isEmpty) return;
    final maxPerMonth = widget.signup.limits?.maxPerMonth ?? const {};
    final claimableIds = {
      for (final s in widget.upcomingSlots)
        if (_isSlotClaimable(s, maxPerMonth)) s.id!,
    };
    _selectedSlotIds.removeWhere((id) => !claimableIds.contains(id));
    if (_selectedSlotIds.isEmpty) {
      _selectedDateKey = null;
    }
  }

  void _toggleSlot(String dateKey, SignupSlot slot) {
    setState(() {
      if (_selectedDateKey != dateKey) {
        _selectedDateKey = dateKey;
        _selectedSlotIds
          ..clear()
          ..add(slot.id!);
      } else if (_selectedSlotIds.contains(slot.id)) {
        _selectedSlotIds.remove(slot.id);
        if (_selectedSlotIds.isEmpty) _selectedDateKey = null;
      } else {
        _selectedSlotIds.add(slot.id!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final maxPerMonth = widget.signup.limits?.maxPerMonth ?? const {};

    // Group upcoming slots by month -> Sunday dateKey.
    final byMonth = <String, Map<String, List<SignupSlot>>>{};
    for (final slot in widget.upcomingSlots) {
      final dateKey = SponsorshipSlotGenerator.slotDateKey(slot);
      final monthKey = SponsorshipSlotGenerator.slotMonthKey(slot);
      if (dateKey == null || monthKey == null) continue;
      byMonth
          .putIfAbsent(monthKey, () => {})
          .putIfAbsent(dateKey, () => [])
          .add(slot);
    }

    final sortedMonths = byMonth.keys.toList()..sort();
    final selectedSlots = widget.upcomingSlots
        .where(
          (s) =>
              _selectedSlotIds.contains(s.id) &&
              _isSlotClaimable(s, maxPerMonth),
        )
        .toList();
    final selectedTotal = selectedSlots.fold<double>(
      0,
      (sum, s) => sum + (s.suggestedAmount ?? 0),
    );

    // Derive dynamic prices from the actual Firestore slots (never hardcoded).
    double? vastraPrice;
    double? haarPrice;
    for (final s in widget.allSlots) {
      if (s.seva == SponsorshipSlotGenerator.sevaVastra &&
          s.suggestedAmount != null) {
        vastraPrice ??= s.suggestedAmount;
      }
      if (s.seva == SponsorshipSlotGenerator.sevaHaar &&
          s.suggestedAmount != null) {
        haarPrice ??= s.suggestedAmount;
      }
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (!widget.signup.isPrasad &&
                  (vastraPrice != null || haarPrice != null))
                _buildPriceSummaryCard(theme, l10n, vastraPrice, haarPrice),
              for (final monthKey in sortedMonths) ...[
                _buildMonthCard(
                  context,
                  monthKey,
                  byMonth[monthKey]!,
                  maxPerMonth,
                  l10n,
                  theme,
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
        if (widget.canClaim && selectedSlots.isNotEmpty)
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: theme.appColors.surface,
                border: Border(top: BorderSide(color: theme.appColors.divider)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.signup.isPrasad
                          ? l10n.sponsorshipSlotsSelectedCount(
                              '${selectedSlots.length}',
                            )
                          : l10n.sponsorshipTotalAmountLabel(
                              _formatAmount(selectedTotal),
                            ),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    key: const Key('sponsorshipContinueButton'),
                    onPressed: () => widget.onBookSlots(selectedSlots),
                    child: Text(l10n.sponsorshipContinueButton),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPriceSummaryCard(
    ThemeData theme,
    AppLocalizations l10n,
    double? vastraPrice,
    double? haarPrice,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      color: theme.appColors.surfaceSubtle,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.sponsorshipSuggestedDonationsHeading,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 6),
            if (vastraPrice != null)
              Text(
                '• ${l10n.sponsorshipVastraLabel}: \$${_formatAmount(vastraPrice)}',
                style: theme.textTheme.bodyMedium,
              ),
            if (haarPrice != null)
              Text(
                '• ${l10n.sponsorshipHaarLabel}: \$${_formatAmount(haarPrice)}',
                style: theme.textTheme.bodyMedium,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthCard(
    BuildContext context,
    String monthKey,
    Map<String, List<SignupSlot>> sundays,
    Map<String, int> maxPerMonth,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    final parts = monthKey.split('-');
    final monthTitle = DateFormat('MMMM yyyy').format(
      DateTime(int.parse(parts[0]), int.parse(parts[1])),
    );
    final vastraMax = maxPerMonth[SponsorshipSlotGenerator.sevaVastra];
    final vastraUsed = vastraMax != null
        ? _monthClaimedCount(monthKey, SponsorshipSlotGenerator.sevaVastra)
        : 0;
    final vastraQuotaFull = vastraMax != null && vastraUsed >= vastraMax;

    final sortedDates = sundays.keys.toList()..sort();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              monthTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
            if (vastraQuotaFull) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: theme.appColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: theme.appColors.warning.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  l10n.sponsorshipMonthQuotaFullBanner(
                    monthTitle,
                    '$vastraUsed',
                    '$vastraMax',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            for (final dateKey in sortedDates)
              _buildSundayRow(
                dateKey,
                sundays[dateKey]!,
                vastraQuotaFull,
                l10n,
                theme,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSundayRow(
    String dateKey,
    List<SignupSlot> daySlots,
    bool vastraQuotaFull,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    final sample = daySlots.first;
    final wall = utcToWallClock(sample.startAt!, sample.timezone);
    final dateLabel = DateFormat('EEE, MMM d, yyyy').format(
      DateTime(wall.year, wall.month, wall.day),
    );
    final festivalReason = widget.blockedSundays[dateKey];

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            dateLabel,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          if (festivalReason != null) ...[
            const SizedBox(height: 4),
            Text(
              'Festival: $festivalReason',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.appColors.warning,
                fontWeight: FontWeight.w600,
              ),
            ),
          ] else ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final slot in daySlots)
                  _buildSevaChip(
                    dateKey,
                    slot,
                    vastraQuotaFull &&
                        slot.seva == SponsorshipSlotGenerator.sevaVastra,
                    l10n,
                    theme,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSevaChip(
    String dateKey,
    SignupSlot slot,
    bool blockedByQuota,
    AppLocalizations l10n,
    ThemeData theme,
  ) {
    final isFull = slot.claimedCount >= slot.capacity;
    final disabled = !widget.canClaim || isFull || blockedByQuota;
    final selected = _selectedSlotIds.contains(slot.id);
    final sevaTitle = slot.seva == SponsorshipSlotGenerator.sevaVastra
        ? l10n.sponsorshipVastraShort
        : slot.seva == SponsorshipSlotGenerator.sevaHaar
        ? l10n.sponsorshipHaarShort
        : (slot.seva != null && slot.seva!.startsWith('prasad_'))
        ? 'Slot ${slot.seva!.substring('prasad_'.length)}'
        : slot.labelEn;
    final pricePart = slot.suggestedAmount != null
        ? ' (\$${_formatAmount(slot.suggestedAmount!)})'
        : '';
    final statusSuffix = isFull
        ? ' • ${l10n.sponsorshipSlotTaken}'
        : blockedByQuota
        ? ' • ${l10n.sponsorshipQuotaFullShort}'
        : '';

    return FilterChip(
      key: Key('sponsorshipSlotChip_${slot.id}'),
      selected: selected,
      onSelected: disabled ? null : (_) => _toggleSlot(dateKey, slot),
      label: Text('$sevaTitle$pricePart$statusSuffix'),
    );
  }
}
