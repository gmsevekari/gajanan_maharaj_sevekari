import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/app_theme.dart';
import 'package:gajanan_maharaj_sevekari/l10n/app_localizations.dart';
import 'package:gajanan_maharaj_sevekari/models/signup.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_entry.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_slot.dart';
import 'package:gajanan_maharaj_sevekari/signups/widgets/sponsorship_payment_sheet.dart';
import 'package:gajanan_maharaj_sevekari/signups/widgets/sponsorship_sunday_list.dart';

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );
  }

  final now = DateTime.utc(2027, 1, 1);
  final sponsorship = Signup(
    id: 's1',
    titleEn: 'Weekly Vastra & Haar',
    titleMr: 'साप्ताहिक वस्त्र व हार',
    groupId: 'g1',
    status: SignupStatus.published,
    type: SignupType.sponsorship,
    zelle: const SignupZelleInfo(
      payeeName: 'Temple Payee',
      id: 'temple@example.com',
      url: 'https://enroll.zellepay.com/test',
    ),
    askGotra: true,
    limits: const SignupLimits(maxPerMonth: {'vastra': 2}),
    createdAt: now,
    updatedAt: now,
    createdBy: 'admin@test.com',
  );

  group('SponsorshipSundayList', () {
    testWidgets('selects slot, invokes onBookSlots, and prunes when slot fills',
        (tester) async {
      final openSlot = SignupSlot(
        id: 'slot_vastra',
        labelEn: 'Vastra Set',
        labelMr: 'वस्त्र सेट',
        startAt: DateTime.utc(2027, 1, 3, 16),
        endAt: DateTime.utc(2027, 1, 3, 19),
        capacity: 1,
        claimedCount: 0,
        suggestedAmount: 151,
        seva: 'vastra',
        sortOrder: 0,
        createdAt: now,
      );
      List<SignupSlot>? booked;

      await tester.pumpWidget(
        wrap(
          SponsorshipSundayList(
            signup: sponsorship,
            upcomingSlots: [openSlot],
            allSlots: [openSlot],
            canClaim: true,
            onBookSlots: (slots) => booked = slots,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap the slot chip to select it.
      await tester.tap(find.text('Vastra Set (\$151)'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sponsorshipContinueButton')), findsOneWidget);

      await tester.tap(find.byKey(const Key('sponsorshipContinueButton')));
      await tester.pumpAndSettle();
      expect(booked?.map((s) => s.id), ['slot_vastra']);

      // When the slot becomes full, the sticky Continue button must disappear.
      final fullSlot = openSlot.copyWith(claimedCount: 1);
      await tester.pumpWidget(
        wrap(
          SponsorshipSundayList(
            signup: sponsorship,
            upcomingSlots: [fullSlot],
            allSlots: [fullSlot],
            canClaim: true,
            onBookSlots: (slots) => booked = slots,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sponsorshipContinueButton')), findsNothing);
    });
  });

  group('SponsorshipPaymentScreen', () {
    final slot = SignupSlot(
      id: 'slot_1',
      labelEn: 'Vastra Set',
      labelMr: 'वस्त्र सेट',
      capacity: 1,
      suggestedAmount: 151,
      seva: 'vastra',
      sortOrder: 0,
      createdAt: now,
    );

    testWidgets('shows Zelle details only when paymentMethod is zelle',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SponsorshipPaymentScreen(
            signup: sponsorship,
            slots: [slot],
            sponsorName: 'Aarav',
            gotra: 'Kashyap',
            email: 'aarav@example.com',
            paymentMethod: SignupPaymentMethod.zelle,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('temple@example.com'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SponsorshipPaymentScreen(
            signup: sponsorship,
            slots: [slot],
            sponsorName: 'Aarav',
            gotra: 'Kashyap',
            email: 'aarav@example.com',
            paymentMethod: SignupPaymentMethod.cash,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('temple@example.com'), findsNothing);
    });
  });
}
