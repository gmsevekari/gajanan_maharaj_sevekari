import 'package:cloud_firestore/cloud_firestore.dart';

/// Payment method chosen on a sponsorship booking.
enum SignupPaymentMethod {
  zelle,
  cash,
  alreadyPaid;

  static SignupPaymentMethod? fromValue(String? value) {
    for (final m in SignupPaymentMethod.values) {
      if (m.name == value) return m;
    }
    return null;
  }
}

/// Private contact and sponsorship fields stored at
/// `signups/{signupId}/entries/{entryId}/private/details`, readable only by
/// the entry's owner (`ownerUid`) and admins.
class SignupEntryPrivateDetails {
  final String? phone;
  final String? email;
  final String? gotra;
  final SignupPaymentMethod? paymentMethod;
  final String? note;
  final String? deviceId;
  final String? emailStatus;

  const SignupEntryPrivateDetails({
    this.phone,
    this.email,
    this.gotra,
    this.paymentMethod,
    this.note,
    this.deviceId,
    this.emailStatus,
  });

  factory SignupEntryPrivateDetails.fromMap(Map<String, dynamic> data) {
    return SignupEntryPrivateDetails(
      phone: data['phone'] is String ? data['phone'] as String : null,
      email: data['email'] is String ? data['email'] as String : null,
      gotra: data['gotra'] is String ? data['gotra'] as String : null,
      paymentMethod: SignupPaymentMethod.fromValue(
        data['paymentMethod'] is String ? data['paymentMethod'] as String : null,
      ),
      note: data['note'] is String ? data['note'] as String : null,
      deviceId: data['deviceId'] is String ? data['deviceId'] as String : null,
      emailStatus: data['emailStatus'] is String
          ? data['emailStatus'] as String
          : null,
    );
  }

  Map<String, dynamic> toMap() => {
    'phone': phone,
    'email': email,
    if (gotra != null) 'gotra': gotra,
    if (paymentMethod != null) 'paymentMethod': paymentMethod!.name,
    'note': note,
    if (deviceId != null) 'deviceId': deviceId,
    if (emailStatus != null) 'emailStatus': emailStatus,
  };
}

/// A devotee's claim on one [SignupSlot], stored in the signup's flat
/// `entries` subcollection.
class SignupEntry {
  /// The longest values the Firestore rules accept (they require `< 100`,
  /// `< 200` and `< 500` characters), so input fields can stop a user before
  /// the write is refused.
  static const int maxNameLength = 99;
  static const int maxGotraLength = 99;
  static const int maxEmailLength = 199;
  static const int maxNoteLength = 499;
  static const double maxPledgeAmount = 1000000;

  final String? id;
  final String slotId;
  final String name;
  final String? phone;
  final String? email;
  final String? deviceId;
  final String? ownerUid;
  final double? pledgeAmount;
  final String? note;
  final String? gotra;
  final SignupPaymentMethod? paymentMethod;
  final DateTime joinedAt;

  const SignupEntry({
    this.id,
    required this.slotId,
    required this.name,
    this.phone,
    this.email,
    this.deviceId,
    this.ownerUid,
    this.pledgeAmount,
    this.note,
    this.gotra,
    this.paymentMethod,
    required this.joinedAt,
  });

  factory SignupEntry.fromMap(String id, Map<String, dynamic> data) {
    return SignupEntry(
      id: id,
      slotId: data['slotId'] is String ? data['slotId'] as String : '',
      name: data['name'] is String ? data['name'] as String : '',
      phone: data['phone'] is String ? data['phone'] as String : null,
      email: data['email'] is String ? data['email'] as String : null,
      deviceId: data['deviceId'] is String ? data['deviceId'] as String : null,
      ownerUid: data['ownerUid'] is String ? data['ownerUid'] as String : null,
      pledgeAmount: data['pledgeAmount'] is num
          ? (data['pledgeAmount'] as num).toDouble()
          : null,
      note: data['note'] is String ? data['note'] as String : null,
      gotra: data['gotra'] is String ? data['gotra'] as String : null,
      paymentMethod: SignupPaymentMethod.fromValue(
        data['paymentMethod'] is String ? data['paymentMethod'] as String : null,
      ),
      joinedAt: data['joinedAt'] is Timestamp
          ? (data['joinedAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }

  /// Merges a [SignupEntryPrivateDetails] document onto this public entry.
  SignupEntry withPrivateDetails(SignupEntryPrivateDetails? details) {
    if (details == null) return this;
    return copyWith(
      phone: details.phone ?? phone,
      email: details.email ?? email,
      gotra: details.gotra ?? gotra,
      paymentMethod: details.paymentMethod ?? paymentMethod,
      note: details.note ?? note,
      deviceId: details.deviceId ?? deviceId,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'slotId': slotId,
      'name': name,
      'phone': phone,
      'email': email,
      'deviceId': deviceId,
      if (ownerUid != null) 'ownerUid': ownerUid,
      'pledgeAmount': pledgeAmount,
      'note': note,
      if (gotra != null) 'gotra': gotra,
      if (paymentMethod != null) 'paymentMethod': paymentMethod!.name,
      'joinedAt': Timestamp.fromDate(joinedAt),
    };
  }

  SignupEntry copyWith({
    String? id,
    String? slotId,
    String? name,
    String? phone,
    String? email,
    String? deviceId,
    String? ownerUid,
    double? pledgeAmount,
    String? note,
    String? gotra,
    SignupPaymentMethod? paymentMethod,
    DateTime? joinedAt,
  }) {
    return SignupEntry(
      id: id ?? this.id,
      slotId: slotId ?? this.slotId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      deviceId: deviceId ?? this.deviceId,
      ownerUid: ownerUid ?? this.ownerUid,
      pledgeAmount: pledgeAmount ?? this.pledgeAmount,
      note: note ?? this.note,
      gotra: gotra ?? this.gotra,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      joinedAt: joinedAt ?? this.joinedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SignupEntry &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          slotId == other.slotId &&
          name == other.name &&
          phone == other.phone &&
          email == other.email &&
          deviceId == other.deviceId &&
          ownerUid == other.ownerUid &&
          pledgeAmount == other.pledgeAmount &&
          note == other.note &&
          gotra == other.gotra &&
          paymentMethod == other.paymentMethod &&
          joinedAt == other.joinedAt;

  @override
  int get hashCode => Object.hash(
    id,
    slotId,
    name,
    phone,
    email,
    deviceId,
    ownerUid,
    pledgeAmount,
    note,
    gotra,
    paymentMethod,
    joinedAt,
  );
}
