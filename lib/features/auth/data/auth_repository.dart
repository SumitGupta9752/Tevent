import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthRepository {
  AuthRepository(this._auth, this._firestore);

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  Stream<User?> authStateChanges() => _auth.userChanges();

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();

    final credential = await _auth.signInWithEmailAndPassword(
      email: normalizedEmail,
      password: password,
    );

    final user = credential.user;
    if (user == null) {
      return credential;
    }

    await ensureEmailVerifiedOrSignOut(user, sendVerificationIfNeeded: true);

    return credential;
  }

  Future<UserCredential> signUp({
    required String email,
    required String password,
  }) {
    final normalizedEmail = email.trim().toLowerCase();

    return _auth.createUserWithEmailAndPassword(
      email: normalizedEmail,
      password: password,
    );
  }

  Future<void> sendVerificationEmailForCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'User session not found. Please login again.',
      );
    }

    await user.reload();
    final refreshedUser = _auth.currentUser;
    if (refreshedUser == null || refreshedUser.emailVerified) {
      return;
    }

    try {
      await refreshedUser.sendEmailVerification();
    } on FirebaseAuthException catch (error) {
      throw FirebaseAuthException(
        code: 'email-verification-send-failed',
        message:
            error.message ??
            'Unable to send verification email right now. Please try again.',
      );
    }
  }

  Future<void> resendVerificationEmailWithCredentials({
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();

    final credential = await _auth.signInWithEmailAndPassword(
      email: normalizedEmail,
      password: password,
    );

    final user = credential.user;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'User session not found. Please login again.',
      );
    }

    await sendVerificationEmailForCurrentUser();
    await _auth.signOut();
  }

  Future<bool> signInAndCheckEmailVerified({
    required String email,
    required String password,
    bool signOutIfUnverified = true,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();

    final credential = await _auth.signInWithEmailAndPassword(
      email: normalizedEmail,
      password: password,
    );

    final user = credential.user;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'User session not found. Please login again.',
      );
    }

    await user.reload();
    final refreshedUser = _auth.currentUser;
    if (refreshedUser == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'User session not found. Please login again.',
      );
    }

    if (!refreshedUser.emailVerified) {
      if (signOutIfUnverified) {
        await _auth.signOut();
      }
      return false;
    }

    return true;
  }

  Future<bool?> checkCurrentUserEmailVerifiedOrNull() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    await user.reload();
    final refreshedUser = _auth.currentUser;
    if (refreshedUser == null) return null;
    return refreshedUser.emailVerified;
  }

  Future<void> sendResetPasswordEmail(String email) async {
    final normalizedEmail = email.trim().toLowerCase();

    if (normalizedEmail.isEmpty) {
      throw FirebaseAuthException(
        code: 'invalid-email',
        message: 'Please enter a valid email address.',
      );
    }

    await _auth.sendPasswordResetEmail(email: normalizedEmail);
  }

  Future<void> ensureEmailVerifiedOrSignOut(
    User user, {
    bool sendVerificationIfNeeded = true,
  }) async {
    await user.reload();
    final refreshedUser = _auth.currentUser;
    if (refreshedUser == null || refreshedUser.emailVerified) {
      return;
    }

    if (sendVerificationIfNeeded) {
      try {
        await refreshedUser.sendEmailVerification();
      } on FirebaseAuthException catch (error) {
        await _auth.signOut();
        throw FirebaseAuthException(
          code: 'email-verification-send-failed',
          message:
              error.message ??
              'Unable to send verification email right now. Please try again.',
        );
      }
    }

    await _auth.signOut();
    throw FirebaseAuthException(
      code: 'email-not-verified',
      message: 'Your email is not verified. Please verify and login again.',
    );
  }

  Future<void> createUserProfile(
    User user, {
    required String name,
    required String mobile,
    String? profileImageUrl,
  }) async {
    final userId = user.uid;
    final cleanName = name.trim();
    final cleanMobile = mobile.trim();

    final userRef = _firestore.collection('users').doc(userId);
    final hostRef = _firestore.collection('hosts').doc(userId);

    final batch = _firestore.batch();
    batch.set(userRef, {
      'email': user.email?.trim().toLowerCase(),
      'name': cleanName,
      'mobile': cleanMobile,
      'role': 'EventHoster',
      'roles': <String>['EventHoster'],
      'profilepic': profileImageUrl?.trim(),
      'profileImage': profileImageUrl?.trim(),
      'profilePic': profileImageUrl?.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'userId': FieldValue.delete(),
    }, SetOptions(merge: true));
    batch.set(hostRef, {
      'userId': userId,
      'role': 'host',
      'name': cleanName,
      'mobile': cleanMobile,
      'email': user.email?.trim().toLowerCase(),
      'organization': '',
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await batch.commit();
  }

  Future<void> ensureHosterProfile(User user) async {
    final userRef = _firestore.collection('users').doc(user.uid);
    final hostRef = _firestore.collection('hosts').doc(user.uid);
    final snapshot = await userRef.get();
    final data = snapshot.data() ?? <String, dynamic>{};

    final normalizedRole = _roleLabel(
      _normalizeRole((data['role'] as String?) ?? ''),
    );
    final updates = <String, dynamic>{};

    final resolvedRoles = await _resolveRolesFromProfiles(user.uid, data);
    final existingRoles = _extractRoleLabels(data);
    if (!_sameStringSet(existingRoles, resolvedRoles)) {
      updates['roles'] = resolvedRoles;
    }

    if (normalizedRole == null || !resolvedRoles.contains(normalizedRole)) {
      updates['role'] = resolvedRoles.first;
    }

    final email = user.email?.trim().toLowerCase();
    if (email != null && email.isNotEmpty) {
      final existingEmail = (data['email'] as String?)?.trim().toLowerCase();
      if (existingEmail != email) {
        updates['email'] = email;
      }
    }

    if (data['createdAt'] == null) {
      updates['createdAt'] = FieldValue.serverTimestamp();
    }

    final batch = _firestore.batch();

    if (updates.isNotEmpty) {
      batch.set(userRef, updates, SetOptions(merge: true));
    }

    final resolvedName = _pickUserName(data, user.uid);
    final resolvedEmail = user.email?.trim().toLowerCase();
    batch.set(hostRef, {
      'userId': user.uid,
      'role': 'host',
      'name': resolvedName,
      'email': resolvedEmail,
      'organization': '',
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await batch.commit();
  }

  Stream<Map<String, dynamic>?> watchUserProfile(String userId) {
    return _firestore.collection('users').doc(userId).snapshots().map((doc) {
      return doc.data();
    });
  }

  Future<Map<String, dynamic>?> getUserProfile(String userId) async {
    final snapshot = await _firestore.collection('users').doc(userId).get();
    return snapshot.data();
  }

  Future<void> updateRole({
    required String userId,
    required String role,
  }) async {
    final normalizedRole = _normalizeRole(role);
    if (normalizedRole == null) {
      throw Exception('Invalid role selected.');
    }

    final userRef = _firestore.collection('users').doc(userId);
    final userSnapshot = await userRef.get();
    final userData = userSnapshot.data() ?? <String, dynamic>{};
    final userName = _pickUserName(userData, userId);

    final batch = _firestore.batch();
    final roleLabel = _roleLabel(normalizedRole)!;
    batch.set(userRef, {
      'role': roleLabel,
      'roles': FieldValue.arrayUnion(<String>[roleLabel]),
      'userId': FieldValue.delete(),
    }, SetOptions(merge: true));

    final roleRef = _roleCollectionRef(normalizedRole, userId);
    final roleSnapshot = await roleRef.get();
    if (!roleSnapshot.exists) {
      batch.set(roleRef, _defaultRolePayload(normalizedRole, userId, userName));
    }

    await batch.commit();
  }

  Future<void> signOut() => _auth.signOut();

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

  String? _roleLabel(String? normalizedRole) {
    switch (normalizedRole) {
      case 'vendor':
        return 'Vendor';
      case 'planner':
        return 'EventPlanner';
      case 'host':
        return 'EventHoster';
      default:
        return null;
    }
  }

  List<String> _extractRoleLabels(Map<String, dynamic> userData) {
    final out = <String>{};

    final rawRoles = userData['roles'];
    if (rawRoles is List) {
      for (final value in rawRoles) {
        final normalized = _normalizeRole(value?.toString() ?? '');
        final label = _roleLabel(normalized);
        if (label != null) {
          out.add(label);
        }
      }
    }

    final roleValue = userData['role']?.toString() ?? '';
    final normalizedRole = _normalizeRole(roleValue);
    final roleLabel = _roleLabel(normalizedRole);
    if (roleLabel != null) {
      out.add(roleLabel);
    }

    if (out.isEmpty) {
      out.add('EventHoster');
    }

    return _orderedRoles(out);
  }

  List<String> _orderedRoles(Set<String> roles) {
    final ordered = <String>[];
    if (roles.contains('EventHoster')) {
      ordered.add('EventHoster');
    }
    if (roles.contains('Vendor')) {
      ordered.add('Vendor');
    }
    if (roles.contains('EventPlanner')) {
      ordered.add('EventPlanner');
    }
    return ordered;
  }

  Future<List<String>> _resolveRolesFromProfiles(
    String userId,
    Map<String, dynamic> userData,
  ) async {
    final roles = _extractRoleLabels(userData).toSet();

    final vendorDoc = await _firestore.collection('vendors').doc(userId).get();
    final vendorQuery = await _firestore
        .collection('vendors')
        .where('userId', isEqualTo: userId)
        .limit(10)
        .get();
    final plannerDoc = await _firestore.collection('planner').doc(userId).get();

    if (vendorDoc.exists) {
      final vendorData = vendorDoc.data() ?? <String, dynamic>{};
      final normalized = _normalizeRole(
        (vendorData['role'] as String?) ?? 'vendor',
      );
      if (normalized == 'planner') {
        roles.add('EventPlanner');
      } else {
        roles.add('Vendor');
      }
    }

    for (final doc in vendorQuery.docs) {
      final vendorData = doc.data();
      final normalized = _normalizeRole(
        (vendorData['role'] as String?) ?? 'vendor',
      );
      if (normalized == 'planner') {
        roles.add('EventPlanner');
      } else {
        roles.add('Vendor');
      }
    }

    if (plannerDoc.exists) {
      roles.add('EventPlanner');
    }

    // Keep host available for default app usage.
    roles.add('EventHoster');

    return _orderedRoles(roles);
  }

  bool _sameStringSet(List<String> left, List<String> right) {
    if (left.length != right.length) return false;
    final a = left.toSet();
    final b = right.toSet();
    if (a.length != b.length) return false;
    for (final value in a) {
      if (!b.contains(value)) return false;
    }
    return true;
  }

  String _pickUserName(Map<String, dynamic> data, String userId) {
    final name = data['name'] as String?;
    if (name != null && name.trim().isNotEmpty) {
      return name.trim();
    }

    final email = data['email'] as String?;
    if (email != null && email.contains('@')) {
      return email.split('@').first;
    }

    return 'user_$userId';
  }

  DocumentReference<Map<String, dynamic>> _roleCollectionRef(
    String normalizedRole,
    String userId,
  ) {
    switch (normalizedRole) {
      case 'vendor':
        return _firestore.collection('vendors').doc(userId);
      case 'planner':
        return _firestore.collection('planner').doc(userId);
      case 'host':
        return _firestore.collection('hosts').doc(userId);
      default:
        throw Exception('Invalid role selected.');
    }
  }

  Map<String, dynamic> _defaultRolePayload(
    String normalizedRole,
    String userId,
    String userName,
  ) {
    switch (normalizedRole) {
      case 'vendor':
        return {
          'userId': userId,
          'role': 'vendor',
          'name': userName,
          'serviceType': '',
          'priceRange': 0,
          'location': '',
          'rating': 0,
          'image': '',
        };
      case 'planner':
        return {
          'userId': userId,
          'role': 'planner',
          'name': userName,
          'experience': 0,
          'rating': 0,
          'location': '',
        };
      case 'host':
        return {
          'userId': userId,
          'role': 'host',
          'name': userName,
          'organization': '',
        };
      default:
        throw Exception('Invalid role selected.');
    }
  }
}
