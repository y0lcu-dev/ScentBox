import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_service.dart';

class AuthService {
  final _client = SupabaseService.client;

  // ─── Email / Password ───────────────────────────────────────────────────────

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
  }) =>
      _client.auth.signUp(email: email, password: password);

  Future<AuthResponse> signInWithEmail({
    required String email,
    required String password,
  }) =>
      _client.auth.signInWithPassword(email: email, password: password);

  Future<void> sendPasswordResetEmail(String email) =>
      _client.auth.resetPasswordForEmail(email);

  /// Verifies the 6-digit OTP the user received via password-reset email
  /// and opens a recovery session.
  Future<AuthResponse> verifyPasswordResetOtp({
    required String email,
    required String token,
  }) =>
      _client.auth.verifyOTP(
        email: email,
        token: token,
        type: OtpType.recovery,
      );

  /// Updates the password of the currently authenticated user
  /// (used inside the recovery session opened by [verifyPasswordResetOtp]).
  Future<UserResponse> updatePassword(String newPassword) =>
      _client.auth.updateUser(UserAttributes(password: newPassword));

  // ─── Google ─────────────────────────────────────────────────────────────────

  Future<AuthResponse> signInWithGoogle() async {
    const webClientId = 'YOUR_GOOGLE_WEB_CLIENT_ID'; // TODO: set after Supabase setup
    const iosClientId = 'YOUR_GOOGLE_IOS_CLIENT_ID'; // TODO: set after Supabase setup

    final googleSignIn = GoogleSignIn(
      clientId: iosClientId,
      serverClientId: webClientId,
    );

    final googleUser = await googleSignIn.signIn();
    if (googleUser == null) throw Exception('Google sign-in aborted');

    final googleAuth = await googleUser.authentication;
    final accessToken = googleAuth.accessToken;
    final idToken = googleAuth.idToken;

    if (accessToken == null || idToken == null) {
      throw Exception('Failed to get Google auth tokens');
    }

    return _client.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );
  }

  // ─── Session ─────────────────────────────────────────────────────────────────

  Future<void> signOut() => _client.auth.signOut();

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;
}
