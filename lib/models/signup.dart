import 'package:cloud_firestore/cloud_firestore.dart';

/// Lifecycle state of a [Signup].
enum SignupStatus {
  draft,
  published,
  closed;

  /// Parses a Firestore string value, defaulting to [draft] for a missing,
  /// wrong-typed, or unrecognized value rather than throwing.
  static SignupStatus fromValue(String? value) {
    if (value == Signup.publishedSponsorshipStatus) {
      return SignupStatus.published;
    }
    return SignupStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => SignupStatus.draft,
    );
  }
}

/// Kind of [Signup]: an ordinary slot sign-up, a weekly sponsorship sign-up,
/// or a weekly Sunday Prasad sign-up.
enum SignupType {
  standard,
  sponsorship,
  prasad;

  /// Firestore wire value stored in the `type` field of every signup document.
  String get wireValue {
    switch (this) {
      case SignupType.sponsorship:
        return 'sponsorship';
      case SignupType.prasad:
        return 'prasad';
      case SignupType.standard:
        return 'Regular-signup';
    }
  }

  static SignupType fromValue(String? value) {
    if (value == 'sponsorship') return SignupType.sponsorship;
    if (value == 'prasad') return SignupType.prasad;
    return SignupType.standard;
  }
}

/// Zelle payment details stored on a sponsorship [Signup] (never hardcoded).
class SignupZelleInfo {
  final String payeeName;
  final String id;
  final String url;

  const SignupZelleInfo({
    this.payeeName = '',
    this.id = '',
    this.url = '',
  });

  bool get isConfigured => id.isNotEmpty || url.isNotEmpty;

  factory SignupZelleInfo.fromMap(Map<String, dynamic> data) {
    return SignupZelleInfo(
      payeeName: data['payeeName'] is String ? data['payeeName'] as String : '',
      id: data['id'] is String ? data['id'] as String : '',
      url: data['url'] is String ? data['url'] as String : '',
    );
  }

  Map<String, dynamic> toMap() => {
    'payeeName': payeeName,
    'id': id,
    'url': url,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SignupZelleInfo &&
          runtimeType == other.runtimeType &&
          payeeName == other.payeeName &&
          id == other.id &&
          url == other.url;

  @override
  int get hashCode => Object.hash(payeeName, id, url);
}

/// Optional booking limits enforced server-side (e.g. max 2 Vastra bookings
/// per calendar month across the temple).
class SignupLimits {
  /// Global monthly cap per seva key (e.g. `{'vastra': 2}`).
  final Map<String, int> maxPerMonth;

  const SignupLimits({this.maxPerMonth = const {}});

  factory SignupLimits.fromMap(Map<String, dynamic> data) {
    final raw = data['maxPerMonth'];
    final parsed = <String, int>{};
    if (raw is Map) {
      raw.forEach((k, v) {
        if (k is String && v is num && v.toInt() > 0) {
          parsed[k] = v.toInt();
        }
      });
    }
    return SignupLimits(maxPerMonth: parsed);
  }

  Map<String, dynamic> toMap() => {'maxPerMonth': maxPerMonth};

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! SignupLimits ||
        other.maxPerMonth.length != maxPerMonth.length) {
      return false;
    }
    for (final entry in maxPerMonth.entries) {
      if (other.maxPerMonth[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAllUnordered(
    maxPerMonth.entries.map((e) => Object.hash(e.key, e.value)),
  );
}

/// A sign-up signup: an admin-published set of claimable [SignupSlot]s
/// (stored in its own `slots` subcollection) that devotees claim via
/// entries in a flat `entries` subcollection.
class Signup {
  /// Firestore status value stored for published sponsorship sign-ups so
  /// older app versions (which query `status == 'published'`) never display
  /// sponsorship sign-ups without Gotra, Payment Method, or Zelle support.
  static const String publishedSponsorshipStatus = 'published_sponsorship';

  final String? id;
  final String titleEn;
  final String titleMr;
  final String descriptionEn;
  final String descriptionMr;
  final String groupId;
  final SignupStatus status;
  final bool requiresJoinCode;
  final String? joinCode;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String createdBy;

  /// Download URL of an optional admin-uploaded header/display image
  /// (Firebase Storage, `signups/{id}/header`). Null when no image
  /// has been uploaded.
  final String? headerImageUrl;

  /// Whether this is an ordinary sign-up or a weekly sponsorship sign-up.
  final SignupType type;

  /// Zelle instructions stored on the sign-up document (sponsorships only).
  final SignupZelleInfo? zelle;

  /// Download URL of an optional admin-uploaded payment QR image
  /// (Firebase Storage, `signups/{id}/payment_qr`).
  final String? paymentQrImageUrl;

  /// When true, booking requires a Gotra field.
  final bool askGotra;

  /// Optional server-enforced booking limits (e.g. `maxPerMonth: {'vastra': 2}`).
  final SignupLimits? limits;

  /// Optional festival-blocked Sunday dates (`YYYY-MM-DD` -> festival reason),
  /// enforced server-side in `bookSlots` and skipped by Generate Sundays.
  final Map<String, String> blockedSundays;

  bool get isSponsorship => type == SignupType.sponsorship;
  bool get isPrasad => type == SignupType.prasad;
  bool get isSundaySchedule => isSponsorship || isPrasad;

  const Signup({
    this.id,
    required this.titleEn,
    required this.titleMr,
    this.descriptionEn = '',
    this.descriptionMr = '',
    required this.groupId,
    this.status = SignupStatus.draft,
    this.requiresJoinCode = false,
    this.joinCode,
    this.startDate,
    this.endDate,
    required this.createdAt,
    required this.updatedAt,
    required this.createdBy,
    this.headerImageUrl,
    this.type = SignupType.standard,
    this.zelle,
    this.paymentQrImageUrl,
    this.askGotra = false,
    this.limits,
    this.blockedSundays = const {},
  }) : assert(
         requiresJoinCode || joinCode == null,
         'joinCode must be null when requiresJoinCode is false',
       );

  factory Signup.fromMap(String id, Map<String, dynamic> data) {
    return Signup(
      id: id,
      titleEn: data['titleEn'] is String ? data['titleEn'] as String : '',
      titleMr: data['titleMr'] is String ? data['titleMr'] as String : '',
      descriptionEn: data['descriptionEn'] is String
          ? data['descriptionEn'] as String
          : '',
      descriptionMr: data['descriptionMr'] is String
          ? data['descriptionMr'] as String
          : '',
      groupId: data['groupId'] is String ? data['groupId'] as String : '',
      status: SignupStatus.fromValue(
        data['status'] is String ? data['status'] as String : null,
      ),
      requiresJoinCode: data['requiresJoinCode'] is bool
          ? data['requiresJoinCode'] as bool
          : false,
      joinCode: data['joinCode'] is String ? data['joinCode'] as String : null,
      startDate: data['startDate'] is Timestamp
          ? (data['startDate'] as Timestamp).toDate()
          : null,
      endDate: data['endDate'] is Timestamp
          ? (data['endDate'] as Timestamp).toDate()
          : null,
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      updatedAt: data['updatedAt'] is Timestamp
          ? (data['updatedAt'] as Timestamp).toDate()
          : DateTime.now(),
      createdBy: data['createdBy'] is String ? data['createdBy'] as String : '',
      headerImageUrl: data['headerImageUrl'] is String
          ? data['headerImageUrl'] as String
          : null,
      type: SignupType.fromValue(
        data['type'] is String ? data['type'] as String : null,
      ),
      zelle: data['zelle'] is Map<String, dynamic>
          ? SignupZelleInfo.fromMap(data['zelle'] as Map<String, dynamic>)
          : null,
      paymentQrImageUrl: data['paymentQrImageUrl'] is String
          ? data['paymentQrImageUrl'] as String
          : null,
      askGotra: data['askGotra'] is bool ? data['askGotra'] as bool : false,
      limits: data['limits'] is Map<String, dynamic>
          ? SignupLimits.fromMap(data['limits'] as Map<String, dynamic>)
          : null,
      blockedSundays: _parseStringMap(data['blockedSundays']),
    );
  }

  static Map<String, String> _parseStringMap(Object? raw) {
    if (raw is! Map) return const {};
    final out = <String, String>{};
    raw.forEach((k, v) {
      if (k is String && v is String) out[k] = v;
    });
    return out;
  }

  Map<String, dynamic> toMap() {
    return {
      'titleEn': titleEn,
      'titleMr': titleMr,
      'descriptionEn': descriptionEn,
      'descriptionMr': descriptionMr,
      'groupId': groupId,
      'status': isSponsorship && status == SignupStatus.published
          ? publishedSponsorshipStatus
          : status.name,
      'requiresJoinCode': requiresJoinCode,
      'joinCode': joinCode,
      'startDate': startDate != null ? Timestamp.fromDate(startDate!) : null,
      'endDate': endDate != null ? Timestamp.fromDate(endDate!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'createdBy': createdBy,
      'headerImageUrl': headerImageUrl,
      'type': type.wireValue,
      if (zelle != null) 'zelle': zelle!.toMap(),
      if (paymentQrImageUrl != null) 'paymentQrImageUrl': paymentQrImageUrl,
      if (askGotra) 'askGotra': askGotra,
      if (limits != null) 'limits': limits!.toMap(),
      if (blockedSundays.isNotEmpty) 'blockedSundays': blockedSundays,
    };
  }

  Signup copyWith({
    String? id,
    String? titleEn,
    String? titleMr,
    String? descriptionEn,
    String? descriptionMr,
    String? groupId,
    SignupStatus? status,
    bool? requiresJoinCode,
    String? joinCode,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? createdBy,
    String? headerImageUrl,
    SignupType? type,
    SignupZelleInfo? zelle,
    String? paymentQrImageUrl,
    bool? askGotra,
    SignupLimits? limits,
    Map<String, String>? blockedSundays,
  }) {
    final newRequiresJoinCode = requiresJoinCode ?? this.requiresJoinCode;
    return Signup(
      id: id ?? this.id,
      titleEn: titleEn ?? this.titleEn,
      titleMr: titleMr ?? this.titleMr,
      descriptionEn: descriptionEn ?? this.descriptionEn,
      descriptionMr: descriptionMr ?? this.descriptionMr,
      groupId: groupId ?? this.groupId,
      status: status ?? this.status,
      requiresJoinCode: newRequiresJoinCode,
      joinCode: newRequiresJoinCode ? (joinCode ?? this.joinCode) : null,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      createdBy: createdBy ?? this.createdBy,
      headerImageUrl: headerImageUrl ?? this.headerImageUrl,
      type: type ?? this.type,
      zelle: zelle ?? this.zelle,
      paymentQrImageUrl: paymentQrImageUrl ?? this.paymentQrImageUrl,
      askGotra: askGotra ?? this.askGotra,
      limits: limits ?? this.limits,
      blockedSundays: blockedSundays ?? this.blockedSundays,
    );
  }

  /// Whether the signup has finished by [now]: it has an [endDate], and that
  /// end instant has passed. A signup without an [endDate] is never past.
  bool isPast(DateTime now) => endDate != null && endDate!.isBefore(now);

  static bool _stringMapsEqual(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Signup &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          titleEn == other.titleEn &&
          titleMr == other.titleMr &&
          descriptionEn == other.descriptionEn &&
          descriptionMr == other.descriptionMr &&
          groupId == other.groupId &&
          status == other.status &&
          requiresJoinCode == other.requiresJoinCode &&
          joinCode == other.joinCode &&
          startDate == other.startDate &&
          endDate == other.endDate &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt &&
          createdBy == other.createdBy &&
          headerImageUrl == other.headerImageUrl &&
          type == other.type &&
          zelle == other.zelle &&
          paymentQrImageUrl == other.paymentQrImageUrl &&
          askGotra == other.askGotra &&
          limits == other.limits &&
          _stringMapsEqual(blockedSundays, other.blockedSundays);

  @override
  int get hashCode => Object.hashAll([
    id,
    titleEn,
    titleMr,
    descriptionEn,
    descriptionMr,
    groupId,
    status,
    requiresJoinCode,
    joinCode,
    startDate,
    endDate,
    createdAt,
    updatedAt,
    createdBy,
    headerImageUrl,
    type,
    zelle,
    paymentQrImageUrl,
    askGotra,
    limits,
    Object.hashAllUnordered(
      blockedSundays.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  ]);
}
