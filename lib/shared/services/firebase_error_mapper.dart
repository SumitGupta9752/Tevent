import 'package:firebase_auth/firebase_auth.dart';

class FirebaseErrorMapper {
  FirebaseErrorMapper._();

  static String mapAuthException(Object error) {
    if (error is! FirebaseAuthException) {
      return 'Something went wrong. Please try again.';
    }

    switch (error.code) {
      case 'invalid-email':
        return 'Invalid email address';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Wrong email or password';
      case 'user-not-found':
        return 'No account found with this email. Please sign up first';
      case 'email-already-in-use':
        return 'Email is already in use';
      case 'weak-password':
        return 'Password is too weak';
      case 'operation-not-allowed':
        return 'Email/password sign-in is disabled in Firebase settings';
      case 'too-many-requests':
        return 'Too many requests. Try again later';
      case 'email-not-verified':
        return 'Email not verified. We sent you a verification link. Please verify and login again.';
      case 'email-verification-send-failed':
        return 'Could not send verification email right now. Please try login again in a moment.';
      default:
        return error.message ?? 'Authentication failed';
    }
  }
}
