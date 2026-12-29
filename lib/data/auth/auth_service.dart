import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Google sign-in through Firebase. When Firebase is not configured yet
/// (no google-services.json / GoogleService-Info.plist), the app still runs
/// in guest mode and [available] is false.
class AuthService {
  AuthService({required this.available});

  /// OAuth "Web client" ID from the Firebase project. Android needs it to get
  /// an ID token. Normally read from google-services.json (as
  /// default_web_client_id); pass it with
  /// `--dart-define=GOOGLE_WEB_CLIENT_ID=...apps.googleusercontent.com`
  /// if login fails with a "serverClientId" error.
  static const webClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  /// True when Firebase initialised successfully.
  final bool available;
  bool _googleInitialised = false;

  /// Tries to start Firebase. Returns false if the native config files are
  /// missing, so the app can continue offline as a guest.
  static Future<bool> initFirebase() async {
    try {
      await Firebase.initializeApp();
      // The phone's SQLite database is already the offline copy; a second
      // Firestore cache would only use storage.
      FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
      return true;
    } catch (e) {
      debugPrint('Firebase not configured, guest mode only: $e');
      return false;
    }
  }

  User? get user => available ? FirebaseAuth.instance.currentUser : null;

  Stream<User?> get userChanges =>
      available ? FirebaseAuth.instance.authStateChanges() : Stream<User?>.value(null);

  /// Opens the Google account picker and signs in to Firebase.
  /// Returns null if the user cancelled.
  ///
  /// Uses the google_sign_in 7.x API. If you pin google_sign_in 6.x instead,
  /// replace with: `final acc = await GoogleSignIn().signIn();
  /// final auth = await acc!.authentication;` and pass both accessToken and
  /// idToken to GoogleAuthProvider.credential.
  Future<User?> signInWithGoogle() async {
    if (!available) {
      throw const AuthUnavailable();
    }
    final credential = await _googleCredential();
    if (credential == null) return null;
    final result = await FirebaseAuth.instance.signInWithCredential(credential);
    return result.user;
  }

  /// Shows the Google account picker. Null if the user cancelled.
  Future<AuthCredential?> _googleCredential() async {
    final google = GoogleSignIn.instance;
    if (!_googleInitialised) {
      await google.initialize(serverClientId: webClientId.isEmpty ? null : webClientId);
      _googleInitialised = true;
    }
    try {
      final account = await google.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) {
        throw StateError('Google returned no ID token: check the SHA-1 and the Web client ID');
      }
      return GoogleAuthProvider.credential(idToken: idToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      rethrow;
    }
  }

  /// Deletes the Firebase account (Play Store requires this option for apps
  /// with accounts). Delete the cloud data first: afterwards the rules no
  /// longer let anyone reach it. Returns false if the user cancelled the
  /// Google re-check.
  Future<bool> deleteAccount() async {
    final u = user;
    if (u == null) return true;
    try {
      await u.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code != 'requires-recent-login') rethrow;
      // Firebase asks for a fresh sign-in before deleting.
      final credential = await _googleCredential();
      if (credential == null) return false;
      await u.reauthenticateWithCredential(credential);
      await u.delete();
    }
    await signOut();
    return true;
  }

  Future<void> signOut() async {
    if (!available) return;
    try {
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // Not signed in with Google on this device; ignore.
    }
    await FirebaseAuth.instance.signOut();
  }
}

class AuthUnavailable implements Exception {
  const AuthUnavailable();
  @override
  String toString() => 'Firebase কনফিগার করা হয়নি';
}
