import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../shared/services/cloudinary_upload_service.dart';
import '../../../role_selection/presentation/providers/role_switch_providers.dart';
import '../../data/auth_repository.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final firebaseFirestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(firebaseAuthProvider),
    ref.watch(firebaseFirestoreProvider),
  );
});

class PendingAuthCredentials {
  const PendingAuthCredentials({required this.email, required this.password});

  final String email;
  final String password;
}

class PendingAuthCredentialsStorage {
  static const _emailKey = 'pending_auth_email';
  static const _passwordKey = 'pending_auth_password';

  Future<void> save({required String email, required String password}) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty || password.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_emailKey, normalizedEmail);
    await prefs.setString(_passwordKey, password);
  }

  Future<PendingAuthCredentials?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString(_emailKey)?.trim() ?? '';
    final password = prefs.getString(_passwordKey) ?? '';
    if (email.isEmpty || password.isEmpty) return null;
    return PendingAuthCredentials(email: email, password: password);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_emailKey);
    await prefs.remove(_passwordKey);
  }
}

final pendingAuthCredentialsStorageProvider =
    Provider<PendingAuthCredentialsStorage>((ref) {
      return PendingAuthCredentialsStorage();
    });

final pendingAuthCredentialsProvider = FutureProvider<PendingAuthCredentials?>((
  ref,
) {
  return ref.watch(pendingAuthCredentialsStorageProvider).read();
});

final currentUserEmailVerifiedProvider = FutureProvider.family<bool, String>((
  ref,
  userId,
) async {
  final user = ref.watch(firebaseAuthProvider).currentUser;
  if (user == null || user.uid != userId) return false;

  await user.reload();
  final refreshedUser = ref.watch(firebaseAuthProvider).currentUser;
  return refreshedUser?.emailVerified ?? false;
});

final cloudinaryUploadServiceProvider = Provider<CloudinaryUploadService>((
  ref,
) {
  const cloudinaryCloudName = String.fromEnvironment(
    'CLOUDINARY_CLOUD_NAME',
    defaultValue: 'dybruexet',
  );
  const cloudinaryUploadPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET',
    defaultValue: 'pictures',
  );
  const cloudinaryPid = String.fromEnvironment(
    'CLOUDINARY_PID',
    defaultValue: 'a516c86d-ffe7-4e9f-85a6-bfcbbe21a6e1',
  );

  return CloudinaryUploadService(
    cloudName: cloudinaryCloudName,
    uploadPreset: cloudinaryUploadPreset,
    pid: cloudinaryPid,
  );
});

final authStateProvider = StreamProvider<User?>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges();
});

final userProfileProvider =
    StreamProvider.family<Map<String, dynamic>?, String>((ref, userId) {
      return ref.watch(authRepositoryProvider).watchUserProfile(userId);
    });

final currentUserRoleProvider = Provider<AsyncValue<String?>>((ref) {
  final authState = ref.watch(authStateProvider);

  return authState.when(
    loading: () => const AsyncLoading(),
    error: (error, stackTrace) => AsyncError(error, stackTrace),
    data: (user) {
      if (user == null) {
        return const AsyncData(null);
      }

      final profile = ref.watch(userProfileProvider(user.uid));
      return profile.whenData((value) {
        final role = value?['role'] as String?;
        if (role != null && role.isNotEmpty) {
          return _normalizeRole(role);
        }

        return null;
      });
    },
  );
});

String? _normalizeRole(String rawRole) {
  final normalized = rawRole.trim().toLowerCase();
  switch (normalized) {
    case 'vendor':
      return 'vendor';
    case 'eventplanner':
    case 'event planner':
    case 'planner':
      return 'planner';
    case 'eventhoster':
    case 'event hoster':
    case 'event host':
    case 'host':
      return 'host';
    default:
      return null;
  }
}

final authControllerProvider =
    AutoDisposeAsyncNotifierProvider<AuthController, void>(AuthController.new);

class AuthController extends AutoDisposeAsyncNotifier<void> {
  AuthRepository get _repository => ref.read(authRepositoryProvider);

  Future<void> _runWithErrorPropagation(Future<void> Function() action) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(action);
    state = result;
    if (result.hasError) {
      throw result.error!;
    }
  }

  @override
  Future<void> build() async {}

  Future<void> login({required String email, required String password}) async {
    await _runWithErrorPropagation(() async {
      final result = await _repository.signIn(email: email, password: password);
      final user = result.user;
      if (user != null) {
        try {
          await _repository.ensureHosterProfile(user);
        } catch (_) {}

        try {
          await ref
              .read(roleSelectionStorageProvider)
              .setRolePickRequired(user.uid, true);
        } catch (_) {}

        await ref.read(pendingAuthCredentialsStorageProvider).clear();
      }
    });
  }

  Future<void> signup({
    required String email,
    required String password,
    required String name,
    required String mobile,
    XFile? profileImage,
  }) async {
    await _runWithErrorPropagation(() async {
      final result = await _repository.signUp(email: email, password: password);
      final user = result.user;
      if (user != null) {
        try {
          String? profileImageUrl;
          if (profileImage != null) {
            profileImageUrl = await ref
                .read(cloudinaryUploadServiceProvider)
                .uploadImage(
                  userId: user.uid,
                  image: profileImage,
                  folder: 'profile_photos',
                );
          }

          await _repository.createUserProfile(
            user,
            name: name,
            mobile: mobile,
            profileImageUrl: profileImageUrl,
          );
          await ref
              .read(roleSelectionStorageProvider)
              .setRolePickRequired(user.uid, true);
          await _repository.sendVerificationEmailForCurrentUser();
        } finally {
          await ref.read(pendingAuthCredentialsStorageProvider).clear();
          try {
            await _repository.signOut();
          } catch (_) {}
        }
      }
    });
  }

  Future<void> resendVerificationEmail({
    required String email,
    required String password,
  }) async {
    await _runWithErrorPropagation(() {
      return _repository.resendVerificationEmailWithCredentials(
        email: email,
        password: password,
      );
    });
  }

  Future<void> forgotPassword(String email) async {
    await _runWithErrorPropagation(
      () => _repository.sendResetPasswordEmail(email),
    );
  }

  Future<void> signOut() async {
    await _runWithErrorPropagation(_repository.signOut);
  }
}
