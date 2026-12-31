import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'firebase_id_token.dart';

/// Wrapper del SDK Firebase Auth (teléfono + email).
class FirebaseAuthService {
  FirebaseAuthService({GoogleSignIn? googleSignIn})
    : _googleSignIn =
          googleSignIn ??
          GoogleSignIn(
            scopes: const ['email', 'profile'],
            // Google Play Services requires the web client to belong to the
            // project that owns the OAuth client for the Android signing key.
            serverClientId:
                '420721280337-h6e1r9fe7jce15cl7t2j2sk76g97foo3.apps.googleusercontent.com',
          );

  final GoogleSignIn _googleSignIn;
  DateTime? _idTokenIssuedAt;

  FirebaseAuth get _auth => FirebaseAuth.instance;

  User? get currentUser => _auth.currentUser;

  bool get isSignedIn => currentUser != null;

  bool get isEmailVerified => currentUser?.emailVerified ?? false;

  String? get phoneNumber => currentUser?.phoneNumber;

  String? get email => currentUser?.email;

  Future<String> freshIdToken({bool forceRefresh = true}) async {
    final user = currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'no-user',
        message: 'No hay sesión Firebase activa.',
      );
    }

    Object? lastError;
    for (var attempt = 0; attempt < 3; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(Duration(milliseconds: 350 * attempt));
        await user.reload();
      }
      try {
        final result = await user.getIdTokenResult(forceRefresh || attempt > 0);
        final token = result.token;
        if (token != null &&
            token.isNotEmpty &&
            FirebaseIdToken.isValidIdToken(token)) {
          return token;
        }
        lastError = 'Token sin kid o malformado (intento ${attempt + 1}).';
      } catch (error) {
        lastError = error;
      }
    }

    throw FirebaseAuthException(
      code: 'no-token',
      message:
          'No se pudo obtener el ID token de Firebase. '
                  '${lastError ?? ''}'
              .trim(),
    );
  }

  Future<void> reloadUser() async {
    await currentUser?.reload();
  }

  Future<void> sendEmailVerification() async {
    final user = currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'no-user',
        message: 'Inicia sesión para verificar tu correo.',
      );
    }
    await user.sendEmailVerification();
  }

  /// Cierra sesión Firebase antes de un nuevo flujo SMS (evita conflictos de credencial).
  Future<void> prepareForPhoneAuth() async {
    if (currentUser != null) {
      if (kDebugMode) {
        debugPrint('[AUTH] Cerrando sesión Firebase previa al flujo SMS.');
      }
      await signOut();
    }
  }

  Future<UserCredential> signInWithPhoneCredential({
    required String verificationId,
    required String smsCode,
  }) {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode.trim(),
    );
    return signInWithCredentialRecovering(credential);
  }

  /// Login SMS normal con `signInWithCredential` (nunca `linkWithCredential`).
  Future<UserCredential> signInWithCredentialRecovering(
    AuthCredential credential,
  ) async {
    try {
      return await _auth.signInWithCredential(credential);
    } on FirebaseAuthException catch (error) {
      if (_shouldRetryAfterSignOut(error.code)) {
        if (kDebugMode) {
          debugPrint(
            '[AUTH] Reintentando signIn tras signOut (${error.code}).',
          );
        }
        await signOut();
        return _auth.signInWithCredential(credential);
      }
      rethrow;
    }
  }

  bool _shouldRetryAfterSignOut(String code) {
    return code == 'credential-already-in-use' ||
        code == 'provider-already-linked' ||
        code == 'account-exists-with-different-credential';
  }

  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) =>
      _auth.signInWithEmailAndPassword(email: email.trim(), password: password);

  Future<UserCredential> createUserWithEmail({
    required String email,
    required String password,
  }) => _auth.createUserWithEmailAndPassword(
    email: email.trim(),
    password: password,
  );

  Future<void> linkEmailToCurrentUser(String email) async {
    final user = currentUser;
    if (user == null) return;
    final trimmed = email.trim();
    if (trimmed.isEmpty || user.email == trimmed) return;
    await user.verifyBeforeUpdateEmail(trimmed);
  }

  Future<void> verifyPhoneNumber({
    required String phoneNumber,
    required void Function(String verificationId, int? resendToken) onCodeSent,
    required void Function(PhoneAuthCredential credential) onCompleted,
    required void Function(FirebaseAuthException error) onFailed,
    int? forceResendingToken,
  }) async {
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: const Duration(seconds: 60),
      forceResendingToken: forceResendingToken,
      verificationCompleted: onCompleted,
      verificationFailed: onFailed,
      codeSent: onCodeSent,
      codeAutoRetrievalTimeout: (_) {},
    );
  }

  /// Vincula SMS a la sesión actual (correo). No reemplaza el usuario Firebase.
  Future<void> linkPhoneCredential({
    required String verificationId,
    required String smsCode,
  }) async {
    final credential = PhoneAuthProvider.credential(
      verificationId: verificationId,
      smsCode: smsCode.trim(),
    );
    final user = currentUser;
    if (user == null) {
      await signInWithCredentialRecovering(credential);
      return;
    }
    try {
      await user.linkWithCredential(credential);
    } on FirebaseAuthException catch (error) {
      if (error.code == 'provider-already-linked' ||
          error.code == 'credential-already-in-use') {
        return;
      }
      rethrow;
    }
  }

  /// `true` si el usuario eligió una cuenta. `false` si canceló el selector.
  Future<bool> signInWithGoogle() async {
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) return false;
      final googleAuth = await account.authentication;
      final credential = GoogleAuthProvider.credential(
        idToken: googleAuth.idToken,
        accessToken: googleAuth.accessToken,
      );
      await signInWithCredentialRecovering(credential);
      _idTokenIssuedAt = DateTime.now();
      return true;
    } on PlatformException catch (error) {
      final code = error.code.toLowerCase();
      if (code.contains('cancel')) return false;
      rethrow;
    }
  }

  void noteIdTokenIssued() {
    _idTokenIssuedAt = DateTime.now();
  }

  /// Refresca el ID token si la sesión de Google lleva más de 50 minutos.
  Future<String> googleIdToken() {
    final issuedAt = _idTokenIssuedAt;
    final stale =
        issuedAt == null ||
        DateTime.now().difference(issuedAt) > const Duration(minutes: 50);
    return freshIdToken(forceRefresh: stale);
  }

  Future<void> signOut() async {
    await _auth.signOut();
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    _idTokenIssuedAt = null;
  }

  /// Revierte registro Firebase si el backend falló tras crear la cuenta.
  Future<void> rollbackRecentRegistration() async {
    final user = currentUser;
    if (user == null) return;
    try {
      await user.delete();
    } catch (_) {
      await signOut();
    }
  }
}
