import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../shared/services/cloudinary_upload_service.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../hoster/presentation/screens/my_requests_screen.dart';
import '../providers/role_switch_providers.dart';
import 'planner_onboarding_screen.dart';
import 'role_switch_screen.dart';
import 'vendor_onboarding_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key, this.forcedRole});

  final String? forcedRole;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).valueOrNull;
    if (user == null) {
      return Scaffold(
        body: Center(child: Text(context.l10n.t('auth.userNotFound'))),
      );
    }

    final selectedRoleState = ref.watch(selectedRoleProvider(user.uid));
    final userProfileState = ref.watch(userProfileProvider(user.uid));

    final role =
        _normalizeRole(forcedRole) ??
        _normalizeRole(selectedRoleState.valueOrNull) ??
        'host';
    final roleLabel = _roleLabel(role);

    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.t('profile.title'))),
      body: userProfileState.when(
        loading: () {
          if (role == 'host') {
            return _buildHostBody(context, ref, user.uid, <String, dynamic>{
              'email': user.email ?? '',
            }, roleLabel);
          }
          return const Center(child: CircularProgressIndicator());
        },
        error: (error, _) {
          if (role == 'host') {
            return _buildHostBody(context, ref, user.uid, <String, dynamic>{
              'email': user.email ?? '',
            }, roleLabel);
          }

          return Center(
            child: Text(
              context.l10n.t('profile.failedLoad', params: {'error': '$error'}),
            ),
          );
        },
        data: (profileData) {
          final userData = profileData ?? <String, dynamic>{};

          if (role == 'host') {
            return _buildHostBody(context, ref, user.uid, userData, roleLabel);
          }

          final roleRef = FirebaseFirestore.instance
              .collection(_roleCollection(role))
              .doc(user.uid);

          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: roleRef.snapshots(),
            builder: (context, roleSnapshot) {
              if (roleSnapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (roleSnapshot.hasError) {
                return Center(
                  child: Text(
                    context.l10n.t(
                      'profile.failedLoadRole',
                      params: {'error': '${roleSnapshot.error}'},
                    ),
                  ),
                );
              }

              final roleData = roleSnapshot.data?.data() ?? <String, dynamic>{};
              final roleDetailsSection = role == 'planner'
                  ? StreamBuilder<int>(
                      stream: _plannerPackagesCountStream(user.uid),
                      builder: (context, packageSnapshot) {
                        final packageCount = packageSnapshot.data ?? 0;
                        return _SectionCard(
                          title: _roleSectionTitle(role),
                          rows: _roleRows(
                            role,
                            roleData,
                            packagesCount: packageCount,
                          ),
                        );
                      },
                    )
                  : _SectionCard(
                      title: _roleSectionTitle(role),
                      rows: _roleRows(role, roleData),
                    );

              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _HeaderCard(userData: userData, roleLabel: roleLabel),
                  const SizedBox(height: 12),
                  _SectionCard(
                    title: context.l10n.t('profile.accountDetails'),
                    rows: [
                      _profileRow(
                        'Name',
                        _firstNonEmpty([
                          userData['name'],
                          roleData['businessName'],
                          roleData['name'],
                        ]),
                      ),
                      _profileRow('Email', userData['email'] as String?),
                      _profileRow('Mobile', userData['mobile'] as String?),
                      _profileRow('Role', roleLabel),
                      _profileRow(
                        'Created At',
                        _formatTimestamp(userData['createdAt']),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  roleDetailsSection,
                  const SizedBox(height: 12),
                  _quickActions(context, ref, role, user.uid, userData),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => RoleSwitchScreen(
                            userId: user.uid,
                            forceChoose: true,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.swap_horiz_outlined),
                    label: const Text('Switch Role'),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildHostBody(
    BuildContext context,
    WidgetRef ref,
    String userId,
    Map<String, dynamic> userData,
    String roleLabel,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _HeaderCard(userData: userData, roleLabel: roleLabel),
        const SizedBox(height: 12),
        _SectionCard(
          title: context.l10n.t('profile.accountDetails'),
          rows: [
            _profileRow(
              'Name',
              _firstNonEmpty([userData['name'], userData['businessName']]),
            ),
            _profileRow('Email', userData['email'] as String?),
            _profileRow('Mobile', userData['mobile'] as String?),
            _profileRow('Role', roleLabel),
            _profileRow('Created At', _formatTimestamp(userData['createdAt'])),
          ],
        ),
        const SizedBox(height: 12),
        _quickActions(context, ref, 'host', userId, userData),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    RoleSwitchScreen(userId: userId, forceChoose: true),
              ),
            );
          },
          icon: const Icon(Icons.swap_horiz_outlined),
          label: const Text('Switch Role'),
        ),
      ],
    );
  }

  String _roleCollection(String role) {
    switch (role) {
      case 'vendor':
        return 'vendors';
      case 'planner':
        return 'planner';
      case 'host':
        return 'hosts';
      default:
        return 'users';
    }
  }

  String? _normalizeRole(String? role) {
    if (role == null) return null;
    final normalized = role.trim().toLowerCase();
    switch (normalized) {
      case 'vendor':
        return 'vendor';
      case 'planner':
      case 'eventplanner':
      case 'event planner':
        return 'planner';
      case 'host':
      case 'eventhoster':
      case 'event hoster':
      case 'event host':
        return 'host';
      default:
        return null;
    }
  }

  String _roleSectionTitle(String role) {
    switch (role) {
      case 'vendor':
        return 'Vendor Details';
      case 'planner':
        return 'Planner Details';
      case 'host':
        return 'Event Hoster Details';
      default:
        return 'Details';
    }
  }

  static String _roleLabel(String role) {
    switch (role) {
      case 'vendor':
        return 'Vendor';
      case 'planner':
        return 'Event Planner';
      case 'host':
        return 'Event Hoster';
      default:
        return role;
    }
  }

  List<Widget> _roleRows(
    String role,
    Map<String, dynamic> roleData, {
    int? packagesCount,
  }) {
    switch (role) {
      case 'vendor':
        return [
          _profileRow(
            'Business Name',
            _firstNonEmpty([roleData['businessName'], roleData['name']]),
          ),
          _profileRow(
            'Category',
            _firstNonEmpty([roleData['category'], roleData['serviceType']]),
          ),
          _profileRow('Location', roleData['location'] as String?),
          _profileRow('Description', roleData['description'] as String?),
          _profileRow(
            'Pricing',
            _firstNonEmpty([
              roleData['pricing'],
              roleData['priceRange']?.toString(),
            ]),
          ),
          _profileRow('Rating', roleData['rating']?.toString()),
          _profileRow(
            'Active',
            (roleData['isActive'] as bool?) == false ? 'No' : 'Yes',
          ),
          _profileRow('Total Images', _imagesCount(roleData).toString()),
        ];
      case 'planner':
        return [
          _profileRow(
            'Service Name',
            _firstNonEmpty([roleData['businessName'], roleData['name']]),
          ),
          _profileRow('Location', roleData['location'] as String?),
          _profileRow('Description', roleData['description'] as String?),
          _profileRow('Packages Available', '${packagesCount ?? 0}'),
          _profileRow(
            'Package Management',
            'Use Planner Dashboard to create, edit and delete packages.',
          ),
        ];
      case 'host':
        return [
          _profileRow('Name', roleData['name'] as String?),
          _profileRow('Organization', roleData['organization'] as String?),
          _profileRow('Host Id', roleData['userId'] as String?),
        ];
      default:
        return [_profileRow('Data', '-')];
    }
  }

  Widget _quickActions(
    BuildContext context,
    WidgetRef ref,
    String role,
    String userId,
    Map<String, dynamic> userData,
  ) {
    if (role == 'vendor') {
      return FilledButton.icon(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const VendorOnboardingScreen(),
            ),
          );
        },
        icon: const Icon(Icons.edit_outlined),
        label: Text(context.l10n.t('profile.editServiceProfile')),
      );
    }

    if (role == 'planner') {
      return FilledButton.icon(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const PlannerOnboardingScreen(),
            ),
          );
        },
        icon: const Icon(Icons.edit_outlined),
        label: Text(context.l10n.t('profile.editPlannerProfile')),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          onPressed: () => _showHostEditDialog(context, ref, userId, userData),
          icon: const Icon(Icons.edit_outlined),
          label: Text(context.l10n.t('profile.editProfile')),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const MyRequestsScreen()),
            );
          },
          icon: const Icon(Icons.mark_chat_unread_outlined),
          label: Text(context.l10n.t('profile.viewMyRequests')),
        ),
      ],
    );
  }

  Future<void> _showHostEditDialog(
    BuildContext context,
    WidgetRef ref,
    String userId,
    Map<String, dynamic> userData,
  ) async {
    final pageMessenger = ScaffoldMessenger.of(context);
    final imageUrl = _firstNonEmpty([
      userData['profilepic'],
      userData['profileImage'],
      userData['profilePic'],
    ]);

    final updated = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _HostProfileEditDialog(
        userId: userId,
        initialName: (userData['name'] as String?)?.trim() ?? '',
        initialMobile: (userData['mobile'] as String?)?.trim() ?? '',
        initialImageUrl: imageUrl == '-' ? '' : imageUrl,
        uploader: ref.read(cloudinaryUploadServiceProvider),
      ),
    );

    if (!context.mounted) return;
    if (updated == true) {
      pageMessenger.showSnackBar(
        SnackBar(content: Text(context.l10n.t('profile.updated'))),
      );
    }
  }

  static Widget _profileRow(String label, String? value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              (value == null || value.trim().isEmpty) ? '-' : value.trim(),
            ),
          ),
        ],
      ),
    );
  }

  static String _firstNonEmpty(List<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    return '-';
  }

  static String _formatTimestamp(dynamic value) {
    if (value is! Timestamp) return '-';
    final dt = value.toDate();
    final mm = dt.month.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}-$mm-$dd $hh:$min';
  }

  static int _imagesCount(Map<String, dynamic> roleData) {
    final images = roleData['images'];
    if (images is List) {
      return images.where((item) => item.toString().trim().isNotEmpty).length;
    }

    final image = roleData['image']?.toString().trim() ?? '';
    return image.isEmpty ? 0 : 1;
  }

  Stream<int> _plannerPackagesCountStream(String userId) {
    return FirebaseFirestore.instance
        .collection('planner')
        .doc(userId)
        .collection('packages')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.where((doc) {
            final data = doc.data();
            return (data['isActive'] as bool?) ?? true;
          }).length,
        );
  }
}

class _HostProfileEditDialog extends StatefulWidget {
  const _HostProfileEditDialog({
    required this.userId,
    required this.initialName,
    required this.initialMobile,
    required this.initialImageUrl,
    required this.uploader,
  });

  final String userId;
  final String initialName;
  final String initialMobile;
  final String initialImageUrl;
  final CloudinaryUploadService uploader;

  @override
  State<_HostProfileEditDialog> createState() => _HostProfileEditDialogState();
}

class _HostProfileEditDialogState extends State<_HostProfileEditDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _mobileController;
  final ImagePicker _imagePicker = ImagePicker();
  XFile? _selectedImage;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _mobileController = TextEditingController(text: widget.initialMobile);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (_isSaving) return;
    try {
      final picked = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (!mounted || picked == null) return;
      setState(() => _selectedImage = picked);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open gallery. Please try again.'),
        ),
      );
    }
  }

  ImageProvider<Object>? _profileImageProvider() {
    if (_selectedImage != null) {
      return FileImage(File(_selectedImage!.path));
    }

    if (widget.initialImageUrl.trim().isNotEmpty) {
      return NetworkImage(widget.initialImageUrl.trim());
    }

    return null;
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final mobile = _mobileController.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.t('profile.nameRequired'))),
      );
      return;
    }

    if (mobile.isEmpty || mobile.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.t('profile.mobileInvalid'))),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      String? uploadedImageUrl;
      if (_selectedImage != null) {
        uploadedImageUrl = await widget.uploader.uploadImage(
          userId: widget.userId,
          image: _selectedImage!,
          folder: 'profile_photos',
        );
      }

      final updates = <String, dynamic>{
        'name': name,
        'mobile': mobile,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (uploadedImageUrl != null && uploadedImageUrl.trim().isNotEmpty) {
        updates['profilepic'] = uploadedImageUrl.trim();
        updates['profileImage'] = uploadedImageUrl.trim();
        updates['profilePic'] = uploadedImageUrl.trim();
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .set({...updates}, SetOptions(merge: true));

      if (!mounted) return;
      FocusScope.of(context).unfocus();
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      final message = error.toString().replaceFirst('Exception: ', '').trim();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            message.isEmpty ? context.l10n.t('profile.updateFailed') : message,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.t('profile.editProfile')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Stack(
                children: [
                  CircleAvatar(
                    radius: 38,
                    backgroundImage: _profileImageProvider(),
                    child: _profileImageProvider() == null
                        ? const Icon(Icons.person_outline, size: 34)
                        : null,
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: InkWell(
                      onTap: _isSaving ? null : _pickImage,
                      borderRadius: BorderRadius.circular(99),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.camera_alt_outlined,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _isSaving ? null : _pickImage,
              child: const Text('Change profile photo'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: context.l10n.t('common.name'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _mobileController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: context.l10n.t('common.mobile'),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(false),
          child: Text(context.l10n.t('common.cancel')),
        ),
        FilledButton(
          onPressed: _isSaving ? null : _save,
          child: _isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(context.l10n.t('common.save')),
        ),
      ],
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({required this.userData, required this.roleLabel});

  final Map<String, dynamic> userData;
  final String roleLabel;

  @override
  Widget build(BuildContext context) {
    final imageUrl = ProfileScreen._firstNonEmpty([
      userData['profilepic'],
      userData['profileImage'],
      userData['profilePic'],
    ]);
    final name = ProfileScreen._firstNonEmpty([
      userData['name'],
      userData['email'],
    ]);
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colorScheme.primary, colorScheme.secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 30,
            backgroundImage: (imageUrl != '-' && imageUrl.isNotEmpty)
                ? NetworkImage(imageUrl)
                : null,
            backgroundColor: Colors.white.withValues(alpha: 0.2),
            child: (imageUrl == '-' || imageUrl.isEmpty)
                ? const Icon(Icons.person, size: 30, color: Colors.white)
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: Theme.of(
                    context,
                  ).textTheme.titleMedium?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  'Role: $roleLabel',
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          ...rows,
        ],
      ),
    );
  }
}
