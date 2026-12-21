import 'package:gajanan_maharaj_sevekari/models/signup_entry.dart';

/// The details of a sign-up entry that the edit dialog collects and that a
/// devotee or admin can change later. Text is trimmed and a blank phone,
/// email or note is null.
class SignupEntryDetails {
  final String name;
  final String? phone;
  final String? email;
  final double? pledgeAmount;
  final String? note;
  final String? gotra;
  final SignupPaymentMethod? paymentMethod;

  const SignupEntryDetails({
    required this.name,
    this.phone,
    this.email,
    this.pledgeAmount,
    this.note,
    this.gotra,
    this.paymentMethod,
  });
}
