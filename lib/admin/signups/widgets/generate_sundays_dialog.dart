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
/// range, with selectable skip dates (derived from `events`) and a live preview.
class GenerateSundaysDialog extends StatefulWidget {
  final List<SignupSlot> existingSlots;
  final Map<String, String> existingBlockedSundays;
  final String timezone;
  final bool isPrasad;

  const GenerateSundaysDialog({
    super.key,
    required this.existingSlots,
    this.existingBlockedSundays = const {},
    this.timezone = EventTimezone.pacific,
    this.isPrasad = false,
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
    _blockedSundays = Map<String, String>.from(widget.existingBlockedSundays);
    if (widget.isPrasad) {
      _endMonth = 12;
    }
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

  bool get _hasInvalidPrice {
    if (widget.isPrasad) return false;
    if (_includeVastra) {
      final v = double.tryParse(_vastraPriceController.text.trim());
      if (v == null || v < 0) return true;
    }
    if (_includeHaar) {
      final h = double.tryParse(_haarPriceController.text.trim());
      if (h == null || h < 0) return true;
    }
    return false;
  }

  List<SignupSlot> _previewSlots() {
    if (widget.isPrasad) {
      return SponsorshipSlotGenerator.generatePrasadSundays(
        startYear: _startYear,
        startMonth: _startMonth,
        endYear: _endYear,
        endMonth: _endMonth,
        timezone: widget.timezone,
        skipDates: _blockedSundays.keys.toSet(),
        existingSlots: widget.existingSlots,
      );
    }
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
    if (parts.length != 3) return dateKey;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return dateKey;
    return DateFormat('EEE, MMM d, yyyy').format(DateTime(year, month, day));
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
              if (!widget.isPrasad) ...[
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
              ],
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
                              widget.existingBlockedSundays[dateKey] ??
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
          onPressed: preview.isEmpty || _hasInvalidPrice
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
