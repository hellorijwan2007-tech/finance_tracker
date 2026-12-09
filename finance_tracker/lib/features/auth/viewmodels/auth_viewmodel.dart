import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/datasources/remote/auth_remote_datasource.dart';
import '../../../data/repositories/auth_repository_impl.dart';
import '../../../domain/repositories/auth_repository.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>(
  (ref) => FirebaseAuth.instance,
);

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>(
  (ref) => AuthRemoteDataSource(ref.watch(firebaseAuthProvider)),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepositoryImpl(ref.watch(authRemoteDataSourceProvider)),
);

final authStateChangesProvider = StreamProvider<User?>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges,
);

class AuthFormState {
  const AuthFormState({
    this.isLoading = false,
    this.errorMessage,
    this.successMessage,
  });

  final bool isLoading;
  final String? errorMessage;
  final String? successMessage;

  AuthFormState copyWith({
    bool? isLoading,
    String? errorMessage,
    String? successMessage,
    bool clearError = false,
    bool clearSuccess = false,
  }) {
    return AuthFormState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      successMessage:
          clearSuccess ? null : (successMessage ?? this.successMessage),
    );
  }
}

final authViewModelProvider =
    NotifierProvider<AuthViewModel, AuthFormState>(AuthViewModel.new);

class AuthViewModel extends Notifier<AuthFormState> {
  AuthRepository get _repository => ref.read(authRepositoryProvider);

  @override
  AuthFormState build() => const AuthFormState();

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    state = const AuthFormState(isLoading: true);
    try {
      await _repository.signIn(email: email, password: password);
      state = const AuthFormState();
    } on FirebaseAuthException catch (error) {
      state = AuthFormState(errorMessage: _messageFor(error));
    } catch (_) {
      state = const AuthFormState(
        errorMessage: 'Unable to sign in. Please try again.',
      );
    }
  }

  Future<void> createAccount({
    required String name,
    required String email,
    required String password,
  }) async {
    state = const AuthFormState(isLoading: true);
    try {
      await _repository.createAccount(
        name: name,
        email: email,
        password: password,
      );
      state = const AuthFormState();
    } on FirebaseAuthException catch (error) {
      state = AuthFormState(errorMessage: _messageFor(error));
    } catch (_) {
      state = const AuthFormState(
        errorMessage: 'Unable to create your account. Please try again.',
      );
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    state = const AuthFormState(isLoading: true);
    try {
      await _repository.sendPasswordResetEmail(email);
      state = const AuthFormState(
        successMessage: 'Password reset email sent. Check your inbox.',
      );
    } on FirebaseAuthException catch (error) {
      state = AuthFormState(errorMessage: _messageFor(error));
    } catch (_) {
      state = const AuthFormState(
        errorMessage: 'Unable to send the reset email. Please try again.',
      );
    }
  }

  Future<void> signOut() async {
    state = const AuthFormState(isLoading: true);
    try {
      await _repository.signOut();
      state = const AuthFormState();
    } catch (_) {
      state = const AuthFormState(
        errorMessage: 'Unable to sign out. Please try again.',
      );
    }
  }

  String _messageFor(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'The email or password is incorrect.';
      case 'email-already-in-use':
        return 'An account already exists for this email.';
      case 'weak-password':
        return 'Choose a stronger password (at least 6 characters).';
      case 'network-request-failed':
        return 'Network error. Check your internet connection.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'operation-not-allowed':
        return 'Email/password sign-in is not enabled in Firebase Console.';
      default:
        return error.message ?? 'Authentication failed. Please try again.';
    }
  }
}
