import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gajanan_maharaj_sevekari/models/signup.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_entry.dart';
import 'package:gajanan_maharaj_sevekari/models/signup_slot.dart';
import 'package:gajanan_maharaj_sevekari/providers/signup_service.dart';
import 'package:gajanan_maharaj_sevekari/utils/anonymous_auth_service.dart';
import 'package:mocktail/mocktail.dart';

class _MockUser extends Mock implements User {}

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

    test('Signup equality includes blockedSundays', () {
      final now = DateTime(2026, 12, 20);
      final a = Signup(
        id: 's1',
        titleEn: 'T',
        titleMr: 'T',
        groupId: 'g1',
        createdAt: now,
        updatedAt: now,
        createdBy: 'a@b.com',
        blockedSundays: const {'2027-02-28': 'Prakat Din'},
      );
      final b = a.copyWith(blockedSundays: const {'2027-02-28': 'Prakat Din'});
      final c = a.copyWith(blockedSundays: const {'2027-03-07': 'Other'});
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });

    test('updateSignupStatus publishes sponsorship as published', () async {
      final firestore = FakeFirebaseFirestore();
      final service = SignupService(firestore: firestore);
      final now = DateTime(2026, 12, 20);
      final id = await service.createSignup(
        Signup(
          titleEn: 'Weekly Vastra',
          titleMr: 'वस्त्र',
          groupId: 'g1',
          type: SignupType.sponsorship,
          status: SignupStatus.draft,
          createdAt: now,
          updatedAt: now,
          createdBy: 'admin@test.com',
        ),
      );

      await service.updateSignupStatus(id, SignupStatus.published);
      final snap = await firestore.collection('signups').doc(id).get();
      expect(snap.data()?['status'], SignupStatus.published.name);
    });

    test('duplicateSignup preserves sponsorship configuration fields', () async {
      final firestore = FakeFirebaseFirestore();
      final service = SignupService(firestore: firestore);
      final now = DateTime(2026, 12, 20);
      final id = await service.createSignup(
        Signup(
          titleEn: 'Weekly Vastra',
          titleMr: 'वस्त्र',
          groupId: 'g1',
          type: SignupType.sponsorship,
          askGotra: true,
          zelle: const SignupZelleInfo(
            payeeName: 'Payee',
            id: 'pay@example.com',
            url: 'https://example.com/pay',
          ),
          limits: const SignupLimits(maxPerMonth: {'vastra': 2}),
          blockedSundays: const {'2027-02-28': 'Festival'},
          createdAt: now,
          updatedAt: now,
          createdBy: 'admin@test.com',
        ),
      );

      final copyId = await service.duplicateSignup(id);
      final copySnap = await firestore.collection('signups').doc(copyId).get();
      final copy = Signup.fromMap(copySnap.id, copySnap.data()!);
      expect(copy.type, SignupType.sponsorship);
      expect(copy.askGotra, isTrue);
      expect(copy.zelle?.id, 'pay@example.com');
      expect(copy.limits?.maxPerMonth['vastra'], 2);
      expect(copy.blockedSundays, const {'2027-02-28': 'Festival'});
    });

    test('adminAddEntry with usePrivateDetails keeps PII out of public doc',
        () async {
      final firestore = FakeFirebaseFirestore();
      final service = SignupService(firestore: firestore);
      final now = DateTime(2026, 12, 20);
      final signupId = await service.createSignup(
        Signup(
          titleEn: 'Weekly Prasad',
          titleMr: 'प्रसाद',
          groupId: 'g1',
          type: SignupType.prasad,
          createdAt: now,
          updatedAt: now,
          createdBy: 'admin@test.com',
        ),
      );
      final slotId = await service.addSlot(
        signupId,
        SignupSlot(
          labelEn: 'Slot 1',
          labelMr: 'स्लॉट १',
          capacity: 3,
          sortOrder: 0,
          createdAt: now,
        ),
      );

      final res = await service.adminAddEntry(
        signupId: signupId,
        slotId: slotId,
        name: 'Aarav',
        phone: '+14255551234',
        email: 'aarav@example.com',
        note: 'Private note',
        usePrivateDetails: true,
      );
      expect(res['success'], isTrue);
      final entryId = res['entryId'] as String;

      final publicDoc = await firestore
          .collection('signups')
          .doc(signupId)
          .collection('entries')
          .doc(entryId)
          .get();
      expect(publicDoc.data()?['name'], 'Aarav');
      expect(publicDoc.data()?['phone'], isNull);
      expect(publicDoc.data()?['email'], isNull);
      expect(publicDoc.data()?['note'], isNull);

      final privDoc = await firestore
          .collection('signups')
          .doc(signupId)
          .collection('entries')
          .doc(entryId)
          .collection('private')
          .doc('details')
          .get();
      expect(privDoc.exists, isTrue);
      expect(privDoc.data()?['phone'], '+14255551234');
      expect(privDoc.data()?['email'], 'aarav@example.com');
      expect(privDoc.data()?['note'], 'Private note');
    });

    test('AnonymousAuthService.isSignedInAdmin rejects null and anonymous users',
        () {
      expect(AnonymousAuthService.isSignedInAdmin(null), isFalse);
      final anon = _MockUser();
      when(() => anon.isAnonymous).thenReturn(true);
      expect(AnonymousAuthService.isSignedInAdmin(anon), isFalse);

      final admin = _MockUser();
      when(() => admin.isAnonymous).thenReturn(false);
      expect(AnonymousAuthService.isSignedInAdmin(admin), isTrue);
    });

    test('getMyEntries merges and deduplicates ownerUid and deviceId entries',
        () async {
      final firestore = FakeFirebaseFirestore();
      final service = SignupService(firestore: firestore);
      final now = DateTime(2026, 12, 20);
      final signupId = await service.createSignup(
        Signup(
          titleEn: 'Weekly Vastra',
          titleMr: 'वस्त्र',
          groupId: 'g1',
          type: SignupType.sponsorship,
          createdAt: now,
          updatedAt: now,
          createdBy: 'admin@test.com',
        ),
      );
      final entriesRef =
          firestore.collection('signups').doc(signupId).collection('entries');
      await entriesRef.doc('e1').set(
        SignupEntry(
          slotId: 's1',
          name: 'Both',
          deviceId: 'dev_1',
          ownerUid: 'uid_1',
          joinedAt: now,
        ).toMap(),
      );
      await entriesRef.doc('e2').set(
        SignupEntry(
          slotId: 's2',
          name: 'OwnerOnly',
          ownerUid: 'uid_1',
          joinedAt: now,
        ).toMap(),
      );
      await entriesRef.doc('e3').set(
        SignupEntry(
          slotId: 's3',
          name: 'DeviceOnly',
          deviceId: 'dev_1',
          joinedAt: now,
        ).toMap(),
      );

      final list = await service
          .getMyEntries(signupId, deviceId: 'dev_1', ownerUid: 'uid_1')
          .firstWhere((e) => e.length == 3);
      expect(list.map((e) => e.id).toSet(), {'e1', 'e2', 'e3'});
    });

    test('addSlotsBatch persists slots and blockedSundays', () async {
      final firestore = FakeFirebaseFirestore();
      final service = SignupService(firestore: firestore);
      final now = DateTime(2026, 12, 20);
      final signupId = await service.createSignup(
        Signup(
          titleEn: 'Weekly Vastra',
          titleMr: 'वस्त्र',
          groupId: 'g1',
          type: SignupType.sponsorship,
          createdAt: now,
          updatedAt: now,
          createdBy: 'admin@test.com',
        ),
      );
      final added = await service.addSlotsBatch(
        signupId,
        [
          SignupSlot(
            labelEn: 'Vastra',
            labelMr: 'वस्त्र',
            capacity: 1,
            sortOrder: 0,
            createdAt: now,
          ),
        ],
        blockedSundays: const {'2027-02-28': 'Prakat Din'},
      );
      expect(added, 1);
      final snap = await firestore.collection('signups').doc(signupId).get();
      expect(
        snap.data()?['blockedSundays'],
        {'2027-02-28': 'Prakat Din'},
      );
    });
  });
}
