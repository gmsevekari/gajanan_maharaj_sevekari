import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/models/signup.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_entry.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_slot.dart';

void main() {
  group('Unified Sponsorship Signup models', () {
    test('Signup defaults to standard when sponsorship fields are absent', () {
      final now = DateTime(2026, 12, 20);
      final signup = Signup.fromMap('s1', {
        'titleEn': 'Regular Signup',
        'titleMr': 'साइन अप',
        'groupId': 'g1',
      });
      expect(signup.type, SignupType.standard);
      expect(signup.isSponsorship, isFalse);
      expect(signup.askGotra, isFalse);
      expect(signup.zelle, isNull);
      expect(signup.limits, isNull);

      final sponsorship = Signup(
        id: 's2',
        titleEn: 'Weekly Vastra & Haar',
        titleMr: 'साप्ताहिक वस्त्र व हार',
        groupId: 'gajanan_maharaj_seattle',
        createdAt: now,
        updatedAt: now,
        createdBy: 'admin@example.com',
        type: SignupType.sponsorship,
        zelle: const SignupZelleInfo(
          payeeName: 'SAIBABA SEATTLE',
          id: 'gajananmaharajseattle@gmail.com',
          url: 'https://tinyurl.com/Sea-GM-Zelle-Pay',
        ),
        askGotra: true,
        limits: const SignupLimits(maxPerMonth: {'vastra': 2}),
      );

      final roundTripped = Signup.fromMap('s2', sponsorship.toMap());
      expect(roundTripped.isSponsorship, isTrue);
      expect(roundTripped.askGotra, isTrue);
      expect(roundTripped.zelle?.payeeName, 'SAIBABA SEATTLE');
      expect(roundTripped.limits?.maxPerMonth['vastra'], 2);
    });

    test('SignupSlot preserves seva field and SignupEntry merges private details', () {
      final now = DateTime(2026, 12, 20);
      final slot = SignupSlot(
        id: 'slot1',
        labelEn: 'Vastra Set',
        labelMr: 'वस्त्र सेट',
        capacity: 1,
        suggestedAmount: 151,
        sortOrder: 0,
        createdAt: now,
        seva: 'vastra',
      );
      expect(SignupSlot.fromMap('slot1', slot.toMap()).seva, 'vastra');

      final publicEntry = SignupEntry(
        id: 'e1',
        slotId: 'slot1',
        name: 'Aarav',
        ownerUid: 'anon-uid-1',
        joinedAt: now,
      );
      const priv = SignupEntryPrivateDetails(
        phone: '+14255551234',
        email: 'aarav@example.com',
        gotra: 'Kashyap',
        paymentMethod: SignupPaymentMethod.zelle,
      );
      final merged = publicEntry.withPrivateDetails(priv);
      expect(merged.phone, '+14255551234');
      expect(merged.gotra, 'Kashyap');
      expect(merged.paymentMethod, SignupPaymentMethod.zelle);
      expect(merged.ownerUid, 'anon-uid-1');
    });
  });
}
