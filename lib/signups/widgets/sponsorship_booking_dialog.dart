import 'package:flutter/material.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/signup.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_entry.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_slot.dart';
import 'package:gajanan_maharaj_sevekari/providers/signup_service.dart';
import 'package:gajanan_maharaj_sevekari/utils/anonymous_auth_service.dart';
import 'package:gajanan_maharaj_sevekari/utils/entry_validators.dart';
import 'package:gajanan_maharaj_sevekari/utils/form_utils.dart';
import 'package:gajanan_maharaj_sevekari/utils/group_utils.dart';
import 'package:gajanan_maharaj_sevekari/utils/phone_utils.dart';
import 'package:gajanan_maharaj_sevekari/widgets/english_only.dart';
import 'package:gajanan_maharaj_sevekari/widgets/phone_number_field.dart';

/// Result returned when [SponsorshipBookingDialog] succeeds.
class SponsorshipBookingResult {
  final String name;
  final String gotra;
  final String email;
  final SignupPaymentMethod? paymentMethod;

  const SponsorshipBookingResult({
    required this.name,
    required this.gotra,
    required this.email,
    this.paymentMethod,
  });
}

/// Server-enforced sponsorship booking dialog calling `SignupService.bookSlots`.
class SponsorshipBookingDialog extends StatefulWidget {
  final String signupId;
  final Signup signup;
  final List<SignupSlot> slots;
  final String? deviceId;
  final SignupService signupService;
  final String? defaultCountryCode;

  const SponsorshipBookingDialog({
    super.key,
    required this.signupId,
    required this.signup,
    required this.slots,
    required this.deviceId,
    required this.signupService,
    this.defaultCountryCode,
  });

  @override
  State<SponsorshipBookingDialog> createState() =>
      _SponsorshipBookingDialogState();
}

class _SponsorshipBookingDialogState extends State<SponsorshipBookingDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _gotraController = TextEditingController();
  late final TextEditingController _countryCodeController;
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _noteController = TextEditingController();
  final _joinCodeController = TextEditingController();

  SignupPaymentMethod? _paymentMethod;
  bool _isLoading = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _countryCodeController = TextEditingController(
      text: widget.defaultCountryCode ?? GroupConstants.defaultCountryCode,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _gotraController.dispose();
    _countryCodeController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _noteController.dispose();
    _joinCodeController.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    isDense: true,
    counterText: '',
    border: const OutlineInputBorder(),
  );

  Future<void> _submit() async {
    if (_isLoading) return;
    final l10n = AppLocalizations.of(context)!;
    if (widget.signup.isSponsorship && _paymentMethod == null) {
      setState(() => _errorText = l10n.sponsorshipPaymentMethodRequired);
      return;
    }
    if (!_formKey.currentState!.validate()) {
      revealFirstInvalidField(_formKey.currentContext);
      return;
    }

    final confirmed = await showEnglishDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.signupClaimConfirmTitle),
        content: Text(l10n.signupClaimConfirmQuestion),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.no),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.yes),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _isLoading = true;
      _errorText = null;
    });

    try {
      await AnonymousAuthService.ensureSignedIn();
      final result = await widget.signupService.bookSlots(
        signupId: widget.signupId,
        slotIds: widget.slots.map((s) => s.id!).toList(),
        name: _nameController.text.trim(),
        phone:
            joinPhone(_countryCodeController.text, _phoneController.text) ?? '',
        email: _emailController.text.trim(),
        gotra: _gotraController.text.trim(),
        paymentMethod: _paymentMethod,
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
        joinCode: widget.signup.requiresJoinCode
            ? _joinCodeController.text.trim().toUpperCase()
            : null,
        deviceId: widget.deviceId,
      );
      if (!mounted) return;
      if (result['status'] == 'SUCCESS') {
        Navigator.pop(
          context,
          SponsorshipBookingResult(
            name: _nameController.text.trim(),
            gotra: _gotraController.text.trim(),
            email: _emailController.text.trim(),
            paymentMethod: _paymentMethod,
          ),
        );
        return;
      }
      setState(() {
        _isLoading = false;
        _errorText = switch (result['status']) {
          'SLOT_FULL' => l10n.signupSlotFullError,
          'SLOT_PAST' => l10n.sponsorshipSlotPastError,
          'FESTIVAL_BLOCKED' => 'This Sunday is blocked for a Special Event.',
          'MONTH_LIMIT_REACHED' => l10n.sponsorshipMonthLimitError,
          'INVALID_JOIN_CODE' => l10n.invalidJoinCode,
          'SIGNUP_CLOSED' => l10n.sponsorshipClosedError,
          _ => l10n.signupClaimError,
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorText = l10n.signupClaimError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return AlertDialog(
      title: Text(l10n.signupClaimSlotTitle),
      content: SingleChildScrollView(
        padding: const EdgeInsets.only(top: 6),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('sponsorshipNameField'),
                controller: _nameController,
                maxLength: SignupEntry.maxNameLength,
                decoration: _decoration(l10n.sponsorshipFullNameLabel),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? l10n.signupEntryNameRequired
                    : null,
              ),
              if (widget.signup.askGotra) ...[
                const SizedBox(height: 8),
                TextFormField(
                  key: const Key('sponsorshipGotraField'),
                  controller: _gotraController,
                  maxLength: SignupEntry.maxGotraLength,
                  decoration: _decoration(l10n.sponsorshipGotraLabel),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? l10n.sponsorshipGotraRequired
                      : null,
                ),
              ],
              const SizedBox(height: 8),
              PhoneNumberField(
                codeKey: const Key('sponsorshipCountryCodeField'),
                numberKey: const Key('sponsorshipPhoneField'),
                codeController: _countryCodeController,
                numberController: _phoneController,
                label: l10n.signupEntryPhoneLabel,
                requiredMessage: l10n.phoneRequired,
                invalidMessage: l10n.invalidPhoneError,
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: const Key('sponsorshipEmailField'),
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                maxLength: SignupEntry.maxEmailLength,
                decoration: _decoration(l10n.signupEntryEmailLabel),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return l10n.emailRequired;
                  return isValidEmail(v) ? null : l10n.invalidEmail;
                },
              ),
              if (widget.signup.isSponsorship) ...[
                const SizedBox(height: 12),
                Text(
                  '${l10n.sponsorshipPaymentMethodHeading} *',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                RadioGroup<SignupPaymentMethod>(
                  groupValue: _paymentMethod,
                  onChanged: (v) => setState(() {
                    _paymentMethod = v;
                    _errorText = null;
                  }),
                  child: Column(
                    children: [
                      RadioListTile<SignupPaymentMethod>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: SignupPaymentMethod.zelle,
                        title: Text(l10n.sponsorshipPaymentZelle),
                      ),
                      RadioListTile<SignupPaymentMethod>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: SignupPaymentMethod.cash,
                        title: Text(l10n.sponsorshipPaymentCash),
                      ),
                      RadioListTile<SignupPaymentMethod>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        value: SignupPaymentMethod.alreadyPaid,
                        title: Text(l10n.sponsorshipPaymentAlreadyPaid),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              TextFormField(
                controller: _noteController,
                maxLines: 2,
                maxLength: SignupEntry.maxNoteLength,
                decoration: _decoration(l10n.signupEntryNoteLabel),
              ),
              if (widget.signup.requiresJoinCode) ...[
                const SizedBox(height: 8),
                TextFormField(
                  controller: _joinCodeController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: _decoration(
                    l10n.joinCodeLabel,
                    hint: l10n.joinCodeHint,
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? l10n.joinCodeHint : null,
                ),
              ],
              if (_errorText != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorText!,
                  style: TextStyle(color: theme.appColors.error),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _submit,
          child: _isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(l10n.signupSaveButton),
        ),
      ],
    );
  }
}
