import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_entry.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_slot.dart';
import 'package:gajanan_maharaj_sevekari/signups/widgets/slot_when_view.dart';
import 'package:gajanan_maharaj_sevekari/utils/entry_validators.dart';
import 'package:gajanan_maharaj_sevekari/widgets/english_only.dart';

/// A list of the devotee's own claimed entries. Each card shows the name, the
/// title of the slot it belongs to (an entry's own `slotId` would otherwise be
/// the only hint) and that slot's date, with the time when the slot isn't a
/// full day, then the pledge amount and note when it has them - not the phone
/// or email, which are for the Edit dialog. Cards have Edit and Cancel
/// actions. Used as each tab's body on
/// [MySignupsScreen]; the Past tab passes
/// no [onEditEntry] or [onCancelEntry], since changing or cancelling a signup
/// whose slot has already happened doesn't apply, and the buttons are left
/// out.
class MySignupsSection extends StatelessWidget {
  final List<SignupEntry> entries;
  final List<SignupSlot> slots;
  final void Function(SignupEntry entry)? onCancelEntry;
  final void Function(SignupEntry entry)? onEditEntry;
  final void Function(SignupEntry entry)? onChangeDateEntry;
  final void Function(SignupEntry entry, SignupSlot? slot)? onTapEntry;
  final String emptyMessage;

  const MySignupsSection({
    super.key,
    required this.entries,
    required this.slots,
    required this.emptyMessage,
    this.onCancelEntry,
    this.onEditEntry,
    this.onChangeDateEntry,
    this.onTapEntry,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final isMarathi = contentIsMarathi(context);

    final hasActions =
        onEditEntry != null ||
        onChangeDateEntry != null ||
        onCancelEntry != null;
    final detailStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.appColors.secondaryText,
    );

    SignupSlot? slotFor(String slotId) =>
        slots.where((s) => s.id == slotId).firstOrNull;

    String slotLabelFor(SignupSlot? slot) {
      if (slot == null) return '';
      return isMarathi
          ? (slot.labelMr.isNotEmpty ? slot.labelMr : slot.labelEn)
          : (slot.labelEn.isNotEmpty ? slot.labelEn : slot.labelMr);
    }

    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            emptyMessage,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.appColors.secondaryText,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final entry in entries)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTapEntry == null
                  ? null
                  : () => onTapEntry!(entry, slotFor(entry.slotId)),
              child: Padding(
              // 16 all round. With buttons the right and bottom edges are 4:
              // a text button adds 12 beside its label and its own height
              // around it, which brings the label back to 16 from the edge.
              padding: hasActions
                  ? const EdgeInsets.fromLTRB(16, 16, 4, 4)
                  : const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.name, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    slotLabelFor(slotFor(entry.slotId)),
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (slotFor(entry.slotId)?.hasSchedule ?? false) ...[
                    const SizedBox(height: 4),
                    SlotWhenView(slot: slotFor(entry.slotId)!),
                  ],
                  if (entry.pledgeAmount != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${l10n.signupEntryPledgeLabel}: '
                      '${formatPledgeAmount(entry.pledgeAmount!)}',
                      style: detailStyle,
                    ),
                  ],
                  if (entry.note?.trim().isNotEmpty ?? false) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${l10n.signupEntryNoteLabel}: ${entry.note!.trim()}',
                      style: detailStyle,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  // Under the details, not beside the name, so a long name
                  // keeps the full card width.
                  if (hasActions) ...[
                    const SizedBox(height: 4),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        children: [
                          if (onChangeDateEntry != null)
                            TextButton(
                              onPressed: () => onChangeDateEntry!(entry),
                              child: Text(l10n.signupChangeDateButton),
                            ),
                          if (onEditEntry != null)
                            TextButton(
                              onPressed: () => onEditEntry!(entry),
                              child: Text(l10n.signupEditEntryButton),
                            ),
                          if (onCancelEntry != null)
                            TextButton(
                              onPressed: () => onCancelEntry!(entry),
                              child: Text(l10n.signupCancelSignupButton),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            ),
          ),
      ],
    );
  }
}
