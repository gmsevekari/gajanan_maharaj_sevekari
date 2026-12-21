import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Manages silent Firebase Anonymous Auth so devotees get a verifiable
/// `request.auth.uid` for owning their sign-up entries without creating an
/// account, while keeping admin checks strictly isolated from anonymous users.
class AnonymousAuthService {
  AnonymousAuthService._();

  /// Returns true only when [user] is a real signed-in account (never an
  /// anonymous devotee session).
  static bool isSignedInAdmin(User? user) => user != null && !user.isAnonymous;

  /// Ensures the client has a Firebase Auth session (signing in anonymously if
  /// currently signed out). Returns the current UID, or `null` if offline or
  /// anonymous sign-in is unavailable.
  static Future<String?> ensureSignedIn({FirebaseAuth? auth}) async {
    final instance = auth ?? FirebaseAuth.instance;
    final current = instance.currentUser;
    if (current != null) return current.uid;

    try {
      final credential = await instance.signInAnonymously();
      return credential.user?.uid;
    } catch (e) {
      debugPrint('AnonymousAuthService.ensureSignedIn failed: $e');
      return null;
    }
  }
}
