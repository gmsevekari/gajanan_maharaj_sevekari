import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/admin/signups/widgets/unsaved_changes_guard.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/signup.dart';
import 'package:gajanan_maharaj_sevekari/providers/signup_service.dart';
import 'package:gajanan_maharaj_sevekari/utils/form_utils.dart';
import 'package:gajanan_maharaj_sevekari/utils/join_code_generator.dart';
import 'package:gajanan_maharaj_sevekari/utils/sponsorship_slot_generator.dart';
import 'package:gajanan_maharaj_sevekari/widgets/english_only.dart';
import 'package:gajanan_maharaj_sevekari/widgets/fitted_app_bar_title.dart';
import 'package:intl/intl.dart';

/// An admin changing a sign-up's title, description and whether it needs a
/// join code. Reached from the Edit button on [AdminSignupDetailScreen]; closes
/// with `true` once saved. Its status, group and header image are changed
/// elsewhere on the detail page, and its slots on the Slots page.
///
/// Turning the join code on makes a new code and turning it off removes it, so
/// the admin is asked to confirm either - links shared earlier stop matching.
class AdminEditSignupScreen extends StatefulWidget {
  final Signup signup;

  /// Injected for testing; defaults to [FirebaseFirestore.instance].
  @visibleForTesting
  final FirebaseFirestore? firestore;

  /// Injected for testing.
  @visibleForTesting
  final SignupService? signupService;

  const AdminEditSignupScreen({
    super.key,
    required this.signup,
    this.firestore,
    this.signupService,
  });

  @override
  State<AdminEditSignupScreen> createState() => _AdminEditSignupScreenState();
}

class _AdminEditSignupScreenState extends State<AdminEditSignupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final SignupService _service;
  late final TextEditingController _titleEn;
  late final TextEditingController _titleMr;
  late final TextEditingController _descEn;
  late final TextEditingController _descMr;
  late final TextEditingController _zellePayee;
  late final TextEditingController _zelleId;
  late final TextEditingController _zelleUrl;
  late final TextEditingController _maxVastra;
  late bool _requiresJoinCode;
  late Map<String, String> _blockedSundays;

  bool _saving = false;
  bool _dirty = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final signup = widget.signup;
    _service =
        widget.signupService ?? SignupService(firestore: widget.firestore);
    _titleEn = TextEditingController(text: signup.titleEn);
    _titleMr = TextEditingController(text: signup.titleMr);
    _descEn = TextEditingController(text: signup.descriptionEn);
    _descMr = TextEditingController(text: signup.descriptionMr);
    _zellePayee = TextEditingController(text: signup.zelle?.payeeName ?? '');
    _zelleId = TextEditingController(text: signup.zelle?.id ?? '');
    _zelleUrl = TextEditingController(text: signup.zelle?.url ?? '');
    final existingMax = signup.limits?.maxPerMonth['vastra'];
    _maxVastra = TextEditingController(
      text: existingMax != null ? '$existingMax' : '',
    );
    _requiresJoinCode = signup.requiresJoinCode;
    _blockedSundays = Map<String, String>.from(signup.blockedSundays);
    for (final controller in [
      _titleEn,
      _titleMr,
      _descEn,
      _descMr,
      _zellePayee,
      _zelleId,
      _zelleUrl,
      _maxVastra,
    ]) {
      controller.addListener(_refreshDirty);
    }
  }

  @override
  void dispose() {
    _titleEn.dispose();
    _titleMr.dispose();
    _descEn.dispose();
    _descMr.dispose();
    _zellePayee.dispose();
    _zelleId.dispose();
    _zelleUrl.dispose();
    _maxVastra.dispose();
    super.dispose();
  }

  bool get _blockedSundaysChanged {
    final orig = widget.signup.blockedSundays;
    if (_blockedSundays.length != orig.length) return true;
    for (final e in _blockedSundays.entries) {
      if (orig[e.key] != e.value) return true;
    }
    return false;
  }

  bool get _sponsorshipFieldsChanged {
    if (!widget.signup.isSponsorship) return false;
    final origZelle = widget.signup.zelle ?? const SignupZelleInfo();
    final origMax = widget.signup.limits?.maxPerMonth['vastra'];
    final origMaxStr = origMax != null ? '$origMax' : '';
    return _changed(_zellePayee, origZelle.payeeName) != null ||
        _changed(_zelleId, origZelle.id) != null ||
        _changed(_zelleUrl, origZelle.url) != null ||
        _changed(_maxVastra, origMaxStr) != null ||
        _blockedSundaysChanged;
  }

  /// Whether anything differs from the sign-up as it was opened. Changing a
  /// field back to what it was clears this again.
  ///
  /// Text is compared trimmed, as it is saved, so adding or removing only
  /// spaces is no change.
  bool get _hasChanges =>
      _changed(_titleEn, widget.signup.titleEn) != null ||
      _changed(_titleMr, widget.signup.titleMr) != null ||
      _changed(_descEn, widget.signup.descriptionEn) != null ||
      _changed(_descMr, widget.signup.descriptionMr) != null ||
      _requiresJoinCode != widget.signup.requiresJoinCode ||
      _sponsorshipFieldsChanged;

  /// The trimmed text of [controller] if it differs from [original] (also
  /// trimmed), else null - so only edited fields are sent.
  String? _changed(TextEditingController controller, String original) {
    final text = controller.text.trim();
    return text == original.trim() ? null : text;
  }

  /// Called when anything is edited: refreshes whether there are unsaved
  /// changes, and drops the message from a failed save, which no longer
  /// describes what is on screen.
  void _refreshDirty() {
    final dirty = _hasChanges;
    if (dirty != _dirty || _errorText != null) {
      setState(() {
        _dirty = dirty;
        _errorText = null;
      });
    }
  }

  void _setRequiresJoinCode(bool value) {
    setState(() {
      _requiresJoinCode = value;
      _dirty = _hasChanges;
      _errorText = null;
    });
  }

  /// Asks the admin to confirm switching the join code on or off. True if
  /// they did, or if the switch is as it was.
  Future<bool> _confirmJoinCodeChange(AppLocalizations l10n) async {
    if (_requiresJoinCode == widget.signup.requiresJoinCode) return true;
    final turningOn = _requiresJoinCode;
    final confirmed = await showEnglishDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          turningOn ? l10n.signupJoinCodeOnTitle : l10n.signupJoinCodeOffTitle,
        ),
        content: Text(
          turningOn
              ? l10n.signupJoinCodeOnMessage
              : l10n.signupJoinCodeOffMessage,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.signupSaveButton),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  /// Writes what changed - only that, so a form opened before another admin
  /// edited the sign-up can't overwrite their changes. Returns the message to
  /// show if it couldn't be saved, or null once it is.
  Future<String?> _persist(AppLocalizations l10n) async {
    final signup = widget.signup;
    final switched = _requiresJoinCode != signup.requiresJoinCode;
    try {
      final maxVastraVal = int.tryParse(_maxVastra.text.trim());
      await _service.updateSignupDetails(
        signup.id!,
        titleEn: _changed(_titleEn, signup.titleEn),
        titleMr: _changed(_titleMr, signup.titleMr),
        descriptionEn: _changed(_descEn, signup.descriptionEn),
        descriptionMr: _changed(_descMr, signup.descriptionMr),
        requiresJoinCode: switched ? _requiresJoinCode : null,
        newJoinCode: switched && _requiresJoinCode ? generateJoinCode() : null,
        blockedSundays: _blockedSundaysChanged
            ? Map<String, String>.from(_blockedSundays)
            : null,
        zelle: signup.isSponsorship && _sponsorshipFieldsChanged
            ? SignupZelleInfo(
                payeeName: _zellePayee.text.trim(),
                id: _zelleId.text.trim(),
                url: _zelleUrl.text.trim(),
              )
            : null,
        limits: signup.isSponsorship && _sponsorshipFieldsChanged
            ? SignupLimits(
                maxPerMonth: maxVastraVal != null && maxVastraVal > 0
                    ? {'vastra': maxVastraVal}
                    : const {},
              )
            : null,
      );
      return null;
    } on Exception catch (e) {
      debugPrint('AdminEditSignupScreen save failed: $e');
      return l10n.signupUpdateError;
    }
  }

  Future<void> _save(AppLocalizations l10n) async {
    if (_saving) return;
    if (!_hasChanges) {
      // Nothing to write; closing without `true` means no confirmation.
      Navigator.pop(context, false);
      return;
    }
    if (!_formKey.currentState!.validate()) {
      revealFirstInvalidField(_formKey.currentContext);
      return;
    }
    if (!await _confirmJoinCodeChange(l10n) || !mounted) return;

    setState(() {
      _saving = true;
      _errorText = null;
    });
    String? error;
    var finished = false;
    try {
      error = await _persist(l10n);
      finished = true;
    } finally {
      // Also runs when an Error escapes, so the screen is never left
      // spinning behind a button that can't be pressed.
      if (mounted && (!finished || error != null)) {
        setState(() {
          _saving = false;
          _errorText = error;
        });
      }
    }
    if (error == null && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => EnglishOnly(builder: _buildScreen);

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return UnsavedChangesGuard(
      hasUnsavedChanges: _dirty,
      busy: _saving,
      child: Scaffold(
        appBar: AppBar(title: FittedAppBarTitle(l10n.signupEditSignupTitle)),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ..._buildFields(l10n),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _requiresJoinCode,
                  title: Text(l10n.signupRequiresJoinCodeLabel),
                  onChanged: _saving ? null : _setRequiresJoinCode,
                ),
                if (widget.signup.isSponsorship) ..._buildSponsorshipSection(l10n),
                const SizedBox(height: 16),
                if (_errorText != null) _buildError(context),
                _buildSaveButton(context, l10n),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDateKey(String dateKey) {
    final parts = dateKey.split('-');
    if (parts.length != 3) return dateKey;
    final dt = DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
    return DateFormat('EEE, MMM d, yyyy').format(dt);
  }

  Future<void> _addOrEditBlockedSunday({String? existingDateKey}) async {
    final l10n = AppLocalizations.of(context)!;
    DateTime initial = DateTime(2027, 1, 3);
    if (existingDateKey != null) {
      final parts = existingDateKey.split('-');
      if (parts.length == 3) {
        initial = DateTime(
          int.parse(parts[0]),
          int.parse(parts[1]),
          int.parse(parts[2]),
        );
      }
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2026, 1, 1),
      lastDate: DateTime(2035, 12, 31),
      selectableDayPredicate: (d) => d.weekday == DateTime.sunday,
    );
    if (picked == null || !mounted) return;

    final newKey = SponsorshipSlotGenerator.formatDateKey(
      picked.year,
      picked.month,
      picked.day,
    );
    final reasonController = TextEditingController(
      text: existingDateKey != null ? (_blockedSundays[existingDateKey] ?? '') : '',
    );
    final reason = await showEnglishDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_formatDateKey(newKey)),
        content: TextField(
          controller: reasonController,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Festival / Event Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, reasonController.text.trim()),
            child: Text(l10n.signupSaveButton),
          ),
        ],
      ),
    );
    reasonController.dispose();
    if (reason == null || reason.isEmpty || !mounted) return;

    setState(() {
      if (existingDateKey != null && existingDateKey != newKey) {
        _blockedSundays.remove(existingDateKey);
      }
      _blockedSundays[newKey] = reason;
      _dirty = _hasChanges;
      _errorText = null;
    });
  }

  List<Widget> _buildSponsorshipSection(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final sortedKeys = _blockedSundays.keys.toList()..sort();
    return [
      const Divider(height: 28),
      _field('zellePayeeField', _zellePayee, l10n.sponsorshipZellePayeeField),
      _field('zelleIdField', _zelleId, l10n.sponsorshipZelleIdField),
      _field('zelleUrlField', _zelleUrl, l10n.sponsorshipZelleUrlField),
      _field(
        'maxVastraField',
        _maxVastra,
        l10n.sponsorshipMaxVastraPerMonthField,
        validator: (v) {
          if (v == null || v.trim().isEmpty) return null;
          final n = int.tryParse(v.trim());
          return (n == null || n <= 0)
              ? l10n.sponsorshipPositiveNumberError
              : null;
        },
      ),
      const SizedBox(height: 8),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              'Blocked Festival Sundays',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          TextButton.icon(
            key: const Key('addBlockedSundayButton'),
            onPressed: _saving ? null : () => _addOrEditBlockedSunday(),
            icon: const Icon(Icons.add),
            label: const Text('Add Date'),
          ),
        ],
      ),
      if (sortedKeys.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'No blocked festival Sundays.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.appColors.secondaryText,
            ),
          ),
        )
      else
        for (final dateKey in sortedKeys)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(_formatDateKey(dateKey)),
            subtitle: Text(_blockedSundays[dateKey] ?? ''),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Edit',
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: _saving
                      ? null
                      : () => _addOrEditBlockedSunday(existingDateKey: dateKey),
                ),
                IconButton(
                  tooltip: 'Remove',
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                          _blockedSundays.remove(dateKey);
                          _dirty = _hasChanges;
                          _errorText = null;
                        }),
                ),
              ],
            ),
          ),
    ];
  }

  List<Widget> _buildFields(AppLocalizations l10n) => [
    _field(
      'titleEnField',
      _titleEn,
      l10n.signupTitleEnLabel,
      validator: (value) => value == null || value.trim().isEmpty
          ? l10n.signupTitleEnRequired
          : null,
    ),
    _field('titleMrField', _titleMr, l10n.signupTitleMrLabel),
    _field('descEnField', _descEn, l10n.signupDescEnLabel, maxLines: 3),
    _field('descMrField', _descMr, l10n.signupDescMrLabel, maxLines: 3),
  ];

  Widget _field(
    String key,
    TextEditingController controller,
    String label, {
    int maxLines = 1,
    FormFieldValidator<String>? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: Key(key),
      controller: controller,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      validator: validator,
    ),
  );

  Widget _buildError(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Semantics(
      liveRegion: true,
      child: Text(
        _errorText!,
        style: TextStyle(color: Theme.of(context).appColors.error),
      ),
    ),
  );

  Widget _buildSaveButton(BuildContext context, AppLocalizations l10n) {
    final theme = Theme.of(context);
    return ElevatedButton(
      onPressed: _saving ? null : () => _save(l10n),
      style: ElevatedButton.styleFrom(
        backgroundColor: theme.colorScheme.primary,
        foregroundColor: theme.colorScheme.onPrimary,
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
      child: _saving
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(l10n.signupSaveButton),
    );
  }
}
