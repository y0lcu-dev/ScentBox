import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/supabase_service.dart';

final authServiceProvider = Provider<AuthService>((ref) => AuthService());

/// Emits the current [User] or null when auth state changes.
final authStateProvider = StreamProvider<User?>((ref) {
  return SupabaseService.auth.onAuthStateChange.map((event) => event.session?.user);
});

/// True when a user is signed in.
final isAuthenticatedProvider = Provider<bool>((ref) {
  return ref.watch(authStateProvider).valueOrNull != null;
});

// ─── Sign Up ──────────────────────────────────────────────────────────────────

class SignUpState {
  final bool isLoading;
  final String? error;

  const SignUpState({this.isLoading = false, this.error});
  SignUpState copyWith({bool? isLoading, String? error}) =>
      SignUpState(isLoading: isLoading ?? this.isLoading, error: error);
}

class SignUpNotifier extends StateNotifier<SignUpState> {
  SignUpNotifier(this._auth) : super(const SignUpState());

  final AuthService _auth;

  Future<bool> signUp({required String email, required String password}) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _auth.signUpWithEmail(email: email, password: password);
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }
}

final signUpProvider = StateNotifierProvider<SignUpNotifier, SignUpState>(
  (ref) => SignUpNotifier(ref.watch(authServiceProvider)),
);

// ─── Sign In ──────────────────────────────────────────────────────────────────

class SignInState {
  final bool isLoading;
  final String? error;

  const SignInState({this.isLoading = false, this.error});
  SignInState copyWith({bool? isLoading, String? error}) =>
      SignInState(isLoading: isLoading ?? this.isLoading, error: error);
}

class SignInNotifier extends StateNotifier<SignInState> {
  SignInNotifier(this._auth) : super(const SignInState());

  final AuthService _auth;

  Future<bool> signInWithEmail({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _auth.signInWithEmail(email: email, password: password);
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  Future<bool> signInWithGoogle() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _auth.signInWithGoogle();
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  Future<void> signOut() => _auth.signOut();
}

final signInProvider = StateNotifierProvider<SignInNotifier, SignInState>(
  (ref) => SignInNotifier(ref.watch(authServiceProvider)),
);
