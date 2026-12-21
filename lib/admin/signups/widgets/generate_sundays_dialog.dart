import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_slot.dart';
import 'package:gajanan_maharaj_sevekari/utils/event_timezone.dart';
import 'package:gajanan_maharaj_sevekari/utils/sponsorship_slot_generator.dart';
import 'package:intl/intl.dart';

/// Result returned by [GenerateSundaysDialog]: the generated [slots] plus any
/// festival-skipped Sundays (`YYYY-MM-DD` -> reason) to store on the sign-up.
class GenerateSundaysResult {
  final List<SignupSlot> slots;
  final Map<String, String> blockedSundays;

  const GenerateSundaysResult({
    required this.slots,
    required this.blockedSundays,
  });
}

/// Admin dialog to generate weekly Sunday Vastra & Haar slots across a month
/// range, with selectable skip dates (festivals) and a live preview.
class GenerateSundaysDialog extends StatefulWidget {
  static const Map<String, String> festivalSundays2027 = {
    '2027-02-28': 'Gajanan Maharaj Prakat Din (Feb 27)',
    '2027-04-11': 'Dashakpurti Mohotsav (Apr 10–11)',
    '2027-05-09': 'Akshayy Trutiya Utsav',
    '2027-07-11': 'Ashadhi Ekadashi (Jul 10)',
    '2027-09-12': 'Rishi Panchami',
    '2027-10-03': 'Rukmini Mata Seva (Sep 30 – Oct 8)',
    '2027-10-24': 'Diwali Prabhat',
    '2027-11-14': 'Tulsi Wiwah (Nov 13)',
    '2027-12-12': 'Datta Jayanti',
  };

  final List<SignupSlot> existingSlots;
  final Map<String, String> existingBlockedSundays;
  final String timezone;

  const GenerateSundaysDialog({
    super.key,
    required this.existingSlots,
    this.existingBlockedSundays = const {},
    this.timezone = EventTimezone.pacific,
  });

  @override
  State<GenerateSundaysDialog> createState() => _GenerateSundaysDialogState();
}

class _GenerateSundaysDialogState extends State<GenerateSundaysDialog> {
  final _vastraPriceController = TextEditingController(text: '151');
  final _haarPriceController = TextEditingController(text: '101');

  int _startYear = 2027;
  int _startMonth = 1;
  int _endYear = 2027;
  int _endMonth = 2;
  bool _includeVastra = true;
  bool _includeHaar = true;
  late final Map<String, String> _blockedSundays;

  @override
  void initState() {
    super.initState();
    _blockedSundays = {
      ...GenerateSundaysDialog.festivalSundays2027,
      ...widget.existingBlockedSundays,
    };
  }

  @override
  void dispose() {
    _vastraPriceController.dispose();
    _haarPriceController.dispose();
    super.dispose();
  }

  List<String> _allSundaysInRange() {
    final dates = <String>[];
    var y = _startYear;
    var m = _startMonth;
    while (y < _endYear || (y == _endYear && m <= _endMonth)) {
      var d = 1;
      while (true) {
        final probe = DateTime.utc(y, m, d);
        if (probe.month != m) break;
        if (probe.weekday == DateTime.sunday) {
          dates.add(SponsorshipSlotGenerator.formatDateKey(y, m, d));
        }
        d++;
      }
      m++;
      if (m > 12) {
        m = 1;
        y++;
      }
    }
    return dates;
  }

  List<SignupSlot> _previewSlots() {
    final vastraAmt = double.tryParse(_vastraPriceController.text.trim()) ?? 0;
    final haarAmt = double.tryParse(_haarPriceController.text.trim()) ?? 0;
    return SponsorshipSlotGenerator.generateSundays(
      startYear: _startYear,
      startMonth: _startMonth,
      endYear: _endYear,
      endMonth: _endMonth,
      includeVastra: _includeVastra,
      includeHaar: _includeHaar,
      vastraAmount: vastraAmt,
      haarAmount: haarAmt,
      timezone: widget.timezone,
      skipDates: _blockedSundays.keys.toSet(),
      existingSlots: widget.existingSlots,
    );
  }

  String _formatDateLabel(String dateKey) {
    final parts = dateKey.split('-');
    final dt = DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
    return DateFormat('EEE, MMM d, yyyy').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final sundays = _allSundaysInRange();
    final preview = _previewSlots();

    return AlertDialog(
      title: Text(l10n.sponsorshipGenerateSundaysTitle),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _startMonth,
                      decoration: InputDecoration(
                        labelText: l10n.sponsorshipFromMonthLabel,
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        for (var m = 1; m <= 12; m++)
                          DropdownMenuItem(
                            value: m,
                            child: Text(
                              DateFormat('MMM').format(DateTime(2027, m)),
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _startMonth = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _endMonth,
                      decoration: InputDecoration(
                        labelText: l10n.sponsorshipToMonthLabel,
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        for (var m = 1; m <= 12; m++)
                          DropdownMenuItem(
                            value: m,
                            child: Text(
                              DateFormat('MMM').format(DateTime(2027, m)),
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _endMonth = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 88,
                    child: DropdownButtonFormField<int>(
                      initialValue: _startYear,
                      decoration: InputDecoration(
                        labelText: l10n.sponsorshipYearLabel,
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      items: [
                        for (var y = 2026; y <= 2030; y++)
                          DropdownMenuItem(value: y, child: Text('$y')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _startYear = v;
                            _endYear = v;
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.sponsorshipVastraShort),
                      value: _includeVastra,
                      onChanged: (v) =>
                          setState(() => _includeVastra = v ?? false),
                    ),
                  ),
                  SizedBox(
                    width: 96,
                    child: TextField(
                      controller: _vastraPriceController,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        prefixText: '\$',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.sponsorshipHaarShort),
                      value: _includeHaar,
                      onChanged: (v) =>
                          setState(() => _includeHaar = v ?? false),
                    ),
                  ),
                  SizedBox(
                    width: 96,
                    child: TextField(
                      controller: _haarPriceController,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        prefixText: '\$',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l10n.sponsorshipSkipDatesHint,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.appColors.secondaryText,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final dateKey in sundays)
                    FilterChip(
                      selected: _blockedSundays.containsKey(dateKey),
                      label: Text(
                        _blockedSundays.containsKey(dateKey)
                            ? '${_formatDateLabel(dateKey)} (${_blockedSundays[dateKey]})'
                            : _formatDateLabel(dateKey),
                      ),
                      onSelected: (skip) => setState(() {
                        if (skip) {
                          _blockedSundays[dateKey] =
                              GenerateSundaysDialog.festivalSundays2027[dateKey] ??
                              'Special Event';
                        } else {
                          _blockedSundays.remove(dateKey);
                        }
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                l10n.sponsorshipGeneratePreviewCount('${preview.length}'),
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        ElevatedButton(
          onPressed: preview.isEmpty
              ? null
              : () => Navigator.pop(
                  context,
                  GenerateSundaysResult(
                    slots: preview,
                    blockedSundays: Map<String, String>.from(_blockedSundays),
                  ),
                ),
          child: Text(l10n.sponsorshipGenerateButton),
        ),
      ],
    );
  }
}
