import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/signup.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_entry.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_slot.dart';
import 'package:gajanan_maharaj_sevekari/widgets/english_only.dart';
import 'package:gajanan_maharaj_sevekari/widgets/fitted_app_bar_title.dart';
import 'package:url_launcher/url_launcher.dart';

/// Displays sponsorship booking summary and (only when Zelle was chosen)
/// Zelle payment details read from [signup.zelle] and [signup.paymentQrImageUrl].
class SponsorshipPaymentScreen extends StatelessWidget {
  final Signup signup;
  final List<SignupSlot> slots;
  final String sponsorName;
  final String? gotra;
  final String? email;
  final SignupPaymentMethod? paymentMethod;

  /// True right after booking; false when reopened later from My Sign-Ups.
  final bool isPostBooking;

  const SponsorshipPaymentScreen({
    super.key,
    required this.signup,
    required this.slots,
    required this.sponsorName,
    this.gotra,
    this.email,
    this.paymentMethod,
    this.isPostBooking = true,
  });

  String _formatAmount(double amount) =>
      amount == amount.roundToDouble()
          ? amount.toInt().toString()
          : amount.toStringAsFixed(2);

  String _paymentLabel(AppLocalizations l10n) {
    return switch (paymentMethod) {
      SignupPaymentMethod.zelle => l10n.sponsorshipPaymentZelle,
      SignupPaymentMethod.cash => l10n.sponsorshipPaymentCash,
      SignupPaymentMethod.alreadyPaid => l10n.sponsorshipPaymentAlreadyPaid,
      null => '',
    };
  }

  Future<void> _copy(BuildContext context, String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openZelle(
    BuildContext context,
    AppLocalizations l10n,
    String url,
  ) async {
    final uri = Uri.tryParse(url.trim());
    final isSafeHttps =
        uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
    if (isSafeHttps && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.couldNotOpenZelle)));
    }
  }

  @override
  Widget build(BuildContext context) => EnglishOnly(builder: _buildScreen);

  Widget _buildScreen(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final total = slots.fold<double>(
      0,
      (sum, s) => sum + (s.suggestedAmount ?? 0),
    );
    final zelle = signup.zelle;
    final showZelle =
        paymentMethod == SignupPaymentMethod.zelle &&
        zelle != null &&
        zelle.isConfigured;
    final slotNames = slots.map((s) => s.labelEn).join(' & ');
    final memo = '$slotNames - $sponsorName';

    return Scaffold(
      appBar: AppBar(
        title: FittedAppBarTitle(
          isPostBooking
              ? l10n.sponsorshipConfirmationTitle
              : l10n.sponsorshipPaymentDetailsTitle,
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isPostBooking) ...[
                        Row(
                          children: [
                            Icon(
                              Icons.check_circle,
                              color: theme.appColors.success,
                              size: 26,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.sponsorshipConfirmationTitle,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                  color: theme.appColors.success,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (email != null && email!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            l10n.sponsorshipEmailWillBeSent(email!),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.appColors.secondaryText,
                            ),
                          ),
                        ],
                        const Divider(height: 24),
                      ],
                      _row(theme, l10n.sponsorshipFullNameLabel, sponsorName),
                      if (gotra != null && gotra!.isNotEmpty)
                        _row(theme, l10n.sponsorshipGotraLabel, gotra!),
                      _row(theme, l10n.sponsorshipSelectedSevaLabel, slotNames),
                      if (paymentMethod != null)
                        _row(
                          theme,
                          l10n.sponsorshipPaymentMethodHeading,
                          _paymentLabel(l10n),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        l10n.sponsorshipTotalAmountLabel(_formatAmount(total)),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (showZelle) ...[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.sponsorshipZelleInstructionsHeading,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (zelle.payeeName.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            l10n.sponsorshipZellePayeeLabel(zelle.payeeName),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        if (signup.paymentQrImageUrl != null &&
                            signup.paymentQrImageUrl!.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: 260,
                                maxHeight: 260,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  signup.paymentQrImageUrl!,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) =>
                                      const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (zelle.id.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              SelectableText(
                                l10n.sponsorshipZelleIdLabel(zelle.id),
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => _copy(
                                  context,
                                  zelle.id,
                                  l10n.sponsorshipZelleIdCopied,
                                ),
                                icon: const Icon(Icons.copy, size: 18),
                                label: Text(l10n.sponsorshipCopyZelleId),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          children: [
                            Text(
                              '${l10n.sponsorshipSuggestedMemoLabel}: $memo',
                              style: theme.textTheme.bodySmall,
                            ),
                            TextButton.icon(
                              onPressed: () => _copy(
                                context,
                                memo,
                                l10n.sponsorshipMemoCopied,
                              ),
                              icon: const Icon(Icons.copy, size: 16),
                              label: Text(l10n.sponsorshipCopyMemo),
                            ),
                          ],
                        ),
                        if (zelle.url.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () => _openZelle(context, l10n, zelle.url),
                            icon: const Icon(Icons.open_in_new),
                            label: Text(l10n.sponsorshipOpenZelle),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(l10n.sponsorshipDoneButton),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(ThemeData theme, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.appColors.secondaryText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
