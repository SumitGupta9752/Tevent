import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../shared/providers/app_update_provider.dart';
import '../../../../shared/screens/app_settings_screen.dart';
import '../../../notifications/presentation/widgets/notification_bell_button.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../requests/presentation/screens/incoming_requests_dashboard.dart';
import '../../../subscription/data/subscription_models.dart';
import '../../../subscription/presentation/providers/subscription_providers.dart';
import '../../../subscription/presentation/screens/subscription_overview_screen.dart';
import '../providers/onboarding_form_provider.dart';
import 'planner_onboarding_screen.dart';
import 'profile_screen.dart';

final plannerPackagesProvider =
    StreamProvider.family<List<PlannerPackageCardData>, String>((ref, userId) {
      return FirebaseFirestore.instance
          .collection('planner')
          .doc(userId)
          .collection('packages')
          .snapshots()
          .map((snapshot) {
            final packages = snapshot.docs
                .map(
                  (doc) => PlannerPackageCardData.fromMap(
                    doc.data(),
                    fallbackId: doc.id,
                  ),
                )
                .where((item) => item.isActive)
                .toList();

            packages.sort((a, b) => b.createdAt.compareTo(a.createdAt));
            return packages;
          });
    });

final plannerProfileProvider =
    StreamProvider.family<Map<String, dynamic>?, String>((ref, userId) {
      return FirebaseFirestore.instance
          .collection('planner')
          .doc(userId)
          .snapshots()
          .map((doc) => doc.data());
    });

class PlannerPackageCardData {
  PlannerPackageCardData({
    required this.id,
    required this.packageName,
    required this.serviceDetails,
    required this.services,
    required this.images,
    required this.pricingBase,
    required this.pricingCurrency,
    required this.createdAt,
    required this.isActive,
  });

  final String id;
  final String packageName;
  final String serviceDetails;
  final List<String> services;
  final List<String> images;
  final double pricingBase;
  final String pricingCurrency;
  final DateTime createdAt;
  final bool isActive;

  factory PlannerPackageCardData.fromMap(
    Map<String, dynamic> data, {
    String fallbackId = '',
  }) {
    final rawServices = data['services'];
    final services = rawServices is List
        ? rawServices
              .map((item) => item.toString().trim())
              .where((item) => item.isNotEmpty)
              .toList()
        : <String>[];
    final pricing = data['pricing'];
    final rawImages = data['images'];
    final images = rawImages is List
        ? rawImages
              .map((item) => item.toString().trim())
              .where((item) => item.isNotEmpty)
              .toList()
        : <String>[];

    final packageId = (data['packageId'] as String? ?? '').trim();

    return PlannerPackageCardData(
      id: packageId.isEmpty ? fallbackId.trim() : packageId,
      packageName: (data['packageName'] as String? ?? '').trim(),
      serviceDetails: (data['serviceDetails'] as String? ?? '').trim(),
      services: services,
      images: images,
      pricingBase: _parsePricingBase(pricing),
      pricingCurrency: _parsePricingCurrency(pricing),
      createdAt: _parseDateTime(data['createdAt']),
      isActive: (data['isActive'] as bool?) ?? true,
    );
  }

  static DateTime _parseDateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    return DateTime.now();
  }
}

double _parsePricingBase(dynamic value) {
  if (value is Map<String, dynamic>) {
    final base = value['base'];
    if (base is num) return base.toDouble();
    return double.tryParse(base?.toString() ?? '') ?? 0;
  }
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

String _parsePricingCurrency(dynamic value) {
  if (value is Map<String, dynamic>) {
    final currency = value['currency']?.toString().trim() ?? '';
    if (currency.isNotEmpty) return currency.toUpperCase();
  }
  return 'INR';
}

String _generatePackageId(String firebaseUid) {
  final now = DateTime.now();
  final datePart =
      '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
  final uidSource = firebaseUid.trim().isEmpty ? 'user' : firebaseUid.trim();
  final uidPart = uidSource.length <= 6 ? uidSource : uidSource.substring(0, 6);
  final randomPart = const Uuid()
      .v4()
      .replaceAll('-', '')
      .substring(0, 8)
      .toUpperCase();
  return 'PKG-$datePart-$uidPart-$randomPart';
}

class PlannerDashboardScreen extends ConsumerStatefulWidget {
  const PlannerDashboardScreen({super.key});

  @override
  ConsumerState<PlannerDashboardScreen> createState() =>
      _PlannerDashboardScreenState();
}

class _PlannerDashboardScreenState
    extends ConsumerState<PlannerDashboardScreen> {
  bool _limitDialogShown = false;
  DateTime? _lastBackPressedAt;
  int _selectedTabIndex = 0;
  bool _isPackageActionRunning = false;
  bool _updateDialogShown = false;

  void _onBottomTabTapped(int index) {
    if (index == _selectedTabIndex) return;

    if (index == 3) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const ProfileScreen(forcedRole: 'planner'),
        ),
      );
      return;
    }

    setState(() => _selectedTabIndex = index);
  }

  bool _shouldExitOnBack() {
    final now = DateTime.now();
    if (_lastBackPressedAt == null ||
        now.difference(_lastBackPressedAt!) > const Duration(seconds: 2)) {
      _lastBackPressedAt = now;
      return false;
    }
    return true;
  }

  Future<bool> _onWillPop() async {
    if (_shouldExitOnBack()) {
      return true;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(context.l10n.t('home.pressBackExit')),
          duration: Duration(seconds: 2),
        ),
      );
    return false;
  }

  Future<void> _openUpgradeFlow(String userId) async {
    await showSubscriptionUpgradePopup(
      context,
      role: SubscriptionRole.planner,
      userId: userId,
      heading: 'Get more planner leads',
      message:
          'Select a plan first. Checkout opens on website only after you tap Get Started.',
    );
  }

  Future<void> _openCreatePackageDialog({required String userId}) async {
    if (_isPackageActionRunning) return;

    final result = await _showPackageFormDialog(
      title: context.l10n.t('planner.addNew'),
      initialPackageName: '',
      initialServiceDetails: '',
      initialServices: const <String>[],
      initialPricingBase: '',
      initialCurrency: 'INR',
      initialImageUrls: const <String>[],
    );
    if (result == null) return;

    final packageId = _generatePackageId(userId);
    final selectedImages = result['selectedImages'] as List<XFile>;
    final existingImageUrls = result['existingImageUrls'] as List<String>;
    try {
      final uploadedImages = await _uploadPackageImages(
        userId: userId,
        packageId: packageId,
        images: selectedImages,
      );
      if (!mounted) return;

      await _upsertPackage(
        userId: userId,
        packageId: packageId,
        packageName: result['packageName'] as String,
        serviceDetails: result['serviceDetails'] as String,
        services: result['services'] as List<String>,
        imageUrls: <String>[...existingImageUrls, ...uploadedImages],
        pricingBase: result['pricingBase'] as double,
        pricingCurrency: result['pricingCurrency'] as String,
      );
    } catch (_) {
      return;
    }
  }

  Future<void> _openEditPackageDialog({
    required String userId,
    required PlannerPackageCardData package,
  }) async {
    if (_isPackageActionRunning || package.id.trim().isEmpty) return;

    final result = await _showPackageFormDialog(
      title: context.l10n.t('planner.editPackage'),
      initialPackageName: package.packageName,
      initialServiceDetails: package.serviceDetails,
      initialServices: package.services,
      initialPricingBase: package.pricingBase == 0
          ? ''
          : package.pricingBase.toString(),
      initialCurrency: package.pricingCurrency,
      initialImageUrls: package.images,
    );
    if (result == null) return;

    final selectedImages = result['selectedImages'] as List<XFile>;
    final existingImageUrls = result['existingImageUrls'] as List<String>;
    try {
      final uploadedImages = await _uploadPackageImages(
        userId: userId,
        packageId: package.id,
        images: selectedImages,
      );
      if (!mounted) return;

      await _upsertPackage(
        userId: userId,
        packageId: package.id,
        packageName: result['packageName'] as String,
        serviceDetails: result['serviceDetails'] as String,
        services: result['services'] as List<String>,
        imageUrls: <String>[...existingImageUrls, ...uploadedImages],
        pricingBase: result['pricingBase'] as double,
        pricingCurrency: result['pricingCurrency'] as String,
      );
    } catch (_) {
      return;
    }
  }

  Future<Map<String, dynamic>?> _showPackageFormDialog({
    required String title,
    required String initialPackageName,
    required String initialServiceDetails,
    required List<String> initialServices,
    required String initialPricingBase,
    required String initialCurrency,
    required List<String> initialImageUrls,
  }) async {
    final packageNameController = TextEditingController(
      text: initialPackageName,
    );
    final detailsController = TextEditingController(
      text: initialServiceDetails,
    );
    final servicesController = TextEditingController(
      text: initialServices.join(', '),
    );
    final pricingBaseController = TextEditingController(
      text: initialPricingBase,
    );
    final currencyController = TextEditingController(text: initialCurrency);
    final imagePicker = ImagePicker();
    final selectedImages = <XFile>[];
    final existingImageUrls = [...initialImageUrls];

    Future<void> pickImages(
      void Function(void Function()) setDialogState,
    ) async {
      final remainingSlots =
          5 - existingImageUrls.length - selectedImages.length;
      if (remainingSlots <= 0) return;

      try {
        final picked = await imagePicker.pickMultiImage();
        if (picked.isEmpty) return;

        setDialogState(() {
          selectedImages.addAll(picked.take(remainingSlots));
        });
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open gallery right now.')),
        );
      }
    }

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            return AlertDialog(
              title: Text(title),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: packageNameController,
                      decoration: InputDecoration(
                        labelText: context.l10n.t('planner.packageName'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: pricingBaseController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Pricing Base',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 90,
                          child: TextField(
                            controller: currencyController,
                            textCapitalization: TextCapitalization.characters,
                            decoration: const InputDecoration(
                              labelText: 'Currency',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: detailsController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: context.l10n.t('planner.serviceDetails'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: servicesController,
                      decoration: InputDecoration(
                        labelText: context.l10n.t('planner.servicesComma'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Package Images (${existingImageUrls.length + selectedImages.length}/5)',
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => pickImages(setDialogState),
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Add'),
                        ),
                      ],
                    ),
                    if (selectedImages.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 86,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: selectedImages.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, index) {
                            return Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    width: 86,
                                    height: 86,
                                    color: Colors.grey.shade200,
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.image_outlined,
                                      size: 22,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 2,
                                  right: 2,
                                  child: InkWell(
                                    onTap: () {
                                      setDialogState(
                                        () => selectedImages.removeAt(index),
                                      );
                                    },
                                    child: const CircleAvatar(
                                      radius: 10,
                                      child: Icon(Icons.close, size: 12),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                    if (existingImageUrls.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 86,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: existingImageUrls.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (_, index) {
                            return Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.network(
                                    existingImageUrls[index],
                                    width: 86,
                                    height: 86,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                Positioned(
                                  top: 2,
                                  right: 2,
                                  child: InkWell(
                                    onTap: () {
                                      setDialogState(
                                        () => existingImageUrls.removeAt(index),
                                      );
                                    },
                                    child: const CircleAvatar(
                                      radius: 10,
                                      child: Icon(Icons.close, size: 12),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(context.l10n.t('common.cancel')),
                ),
                FilledButton(
                  onPressed: () {
                    final packageName = packageNameController.text.trim();
                    final serviceDetails = detailsController.text.trim();
                    final pricingBase =
                        double.tryParse(pricingBaseController.text.trim()) ??
                        -1;
                    final pricingCurrency =
                        currencyController.text.trim().isEmpty
                        ? 'INR'
                        : currencyController.text.trim().toUpperCase();
                    final services = servicesController.text
                        .split(',')
                        .map((item) => item.trim())
                        .where((item) => item.isNotEmpty)
                        .toList();

                    if (packageName.isEmpty ||
                        serviceDetails.isEmpty ||
                        services.isEmpty ||
                        pricingBase < 0) {
                      return;
                    }

                    Navigator.of(dialogContext).pop({
                      'packageName': packageName,
                      'serviceDetails': serviceDetails,
                      'services': services,
                      'pricingBase': pricingBase,
                      'pricingCurrency': pricingCurrency,
                      'selectedImages': [...selectedImages],
                      'existingImageUrls': [...existingImageUrls],
                    });
                  },
                  child: Text(context.l10n.t('common.save')),
                ),
              ],
            );
          },
        );
      },
    );

    return result;
  }

  Future<List<String>> _uploadPackageImages({
    required String userId,
    required String packageId,
    required List<XFile> images,
  }) async {
    if (images.isEmpty) return const <String>[];

    try {
      final repository = ref.read(serviceOnboardingRepositoryProvider);
      return await repository.uploadImages(
        userId: '$userId/$packageId',
        role: 'planner',
        images: images,
      );
    } catch (_) {
      if (!mounted) return const <String>[];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.t('planner.updateFailed'))),
      );
      rethrow;
    }
  }

  Future<void> _upsertPackage({
    required String userId,
    required String packageId,
    required String packageName,
    required String serviceDetails,
    required List<String> services,
    required List<String> imageUrls,
    required double pricingBase,
    required String pricingCurrency,
  }) async {
    setState(() => _isPackageActionRunning = true);
    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final plannerRef = FirebaseFirestore.instance
            .collection('planner')
            .doc(userId);
        final packageRef = plannerRef.collection('packages').doc(packageId);
        final plannerSnapshot = await tx.get(plannerRef);
        final plannerData = plannerSnapshot.data() ?? <String, dynamic>{};
        final existingPackage = await tx.get(packageRef);

        final now = Timestamp.now();
        final plannerBusinessName =
            (plannerData['businessName'] as String? ??
                    plannerData['name'] as String? ??
                    '')
                .trim();
        final packageData = <String, dynamic>{
          'packageId': packageId,
          'packageName': packageName,
          'pricing': <String, dynamic>{
            'base': pricingBase,
            'currency': pricingCurrency,
          },
          'serviceDetails': serviceDetails,
          'services': services,
          'images': imageUrls,
          'image': imageUrls.isNotEmpty ? imageUrls.first : '',
          if (plannerBusinessName.isNotEmpty)
            'businessName': plannerBusinessName,
          'isActive': true,
          'updatedAt': now,
          if (!existingPackage.exists) 'createdAt': now,
        };

        tx.set(plannerRef, {
          'lastPackageId': packageId,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        tx.set(packageRef, {
          ...packageData,
          'plannerUserId': userId,
          'updatedAt': FieldValue.serverTimestamp(),
          if (!existingPackage.exists)
            'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.t('planner.updated'))),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.t('planner.updateFailed'))),
      );
    } finally {
      if (mounted) {
        setState(() => _isPackageActionRunning = false);
      }
    }
  }

  Future<void> _deletePackage({
    required String userId,
    required PlannerPackageCardData package,
  }) async {
    if (_isPackageActionRunning || package.id.trim().isEmpty) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(context.l10n.t('planner.removePackage')),
          content: Text(
            context.l10n.t(
              'planner.deletePackageConfirm',
              params: {'name': package.packageName},
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(context.l10n.t('common.cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(context.l10n.t('common.delete')),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    setState(() => _isPackageActionRunning = true);
    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final plannerRef = FirebaseFirestore.instance
            .collection('planner')
            .doc(userId);
        final packageRef = plannerRef.collection('packages').doc(package.id);

        final plannerSnapshot = await tx.get(plannerRef);
        final plannerData = plannerSnapshot.data() ?? <String, dynamic>{};
        final rootUpdate = <String, dynamic>{
          'updatedAt': FieldValue.serverTimestamp(),
        };

        final lastPackageId = (plannerData['lastPackageId'] as String? ?? '')
            .trim();
        if (lastPackageId == package.id) {
          rootUpdate.addAll({'lastPackageId': ''});
        }

        tx.set(plannerRef, rootUpdate, SetOptions(merge: true));
        tx.delete(packageRef);
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.t('planner.removed'))),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.t('planner.removeFailed'))),
      );
    } finally {
      if (mounted) {
        setState(() => _isPackageActionRunning = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<AppUpdateConfig>>(appUpdateConfigProvider, (_, next) {
      final config = next.valueOrNull;
      if (config == null || !mounted) return;

      if (!config.updateAvailable) {
        _updateDialogShown = false;
        return;
      }

      if (_updateDialogShown) return;
      _updateDialogShown = true;

      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await showAppUpdateDialog(context, config);
      });
    });

    final user = ref.watch(authStateProvider).valueOrNull;
    final plannerUserId = user?.uid;
    final plannerProfileState = user == null
        ? const AsyncData<Map<String, dynamic>?>(null)
        : ref.watch(plannerProfileProvider(user.uid));
    final packagesState = user == null
        ? const AsyncData<List<PlannerPackageCardData>>(
            <PlannerPackageCardData>[],
          )
        : ref.watch(plannerPackagesProvider(user.uid));
    final subState = user == null
        ? const AsyncData<SubscriptionStatus?>(null)
        : ref.watch(plannerSubscriptionProvider(user.uid));

    final plannerData = plannerProfileState.valueOrNull ?? <String, dynamic>{};
    final plannerName =
        ((plannerData['businessName'] as String?) ??
                (plannerData['name'] as String?) ??
                '')
            .trim();

    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.t('dashboard.title')),
          actions: [
            IconButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(forcedRole: 'planner'),
                  ),
                );
              },
              icon: const Icon(Icons.person_outline),
              tooltip: context.l10n.t('home.profile'),
            ),
            IconButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const PlannerOnboardingScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.edit_outlined),
              tooltip: context.l10n.t('profile.editProfile'),
            ),
            if (user != null)
              NotificationBellButton(
                userId: user.uid,
                allowedTypes: const <String>{'request_created'},
              ),
            IconButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AppSettingsScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.settings_outlined),
              tooltip: context.l10n.t('common.settings'),
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: _DashboardHero(
                title: context.l10n.t('dashboard.plannerTitle'),
                subtitle: plannerName.isEmpty
                    ? context.l10n.t('dashboard.plannerSubtitle')
                    : 'Welcome, $plannerName',
                icon: Icons.event_note_outlined,
              ),
            ),
            if (user != null)
              subState.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(16),
                  child: LinearProgressIndicator(),
                ),
                error: (_, _) => const SizedBox.shrink(),
                data: (sub) {
                  if (sub != null && !sub.needsRenewal) {
                    _limitDialogShown = false;
                  }

                  if (sub != null && sub.needsRenewal && !_limitDialogShown) {
                    _limitDialogShown = true;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (!mounted) return;
                      _openUpgradeFlow(user.uid);
                    });
                  }

                  final total = (sub?.totalRequestsAllowed ?? 0) <= 0
                      ? 1
                      : sub!.totalRequestsAllowed;
                  final progress = ((sub?.requestsUsed ?? 0) / total).clamp(
                    0.0,
                    1.0,
                  );

                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Theme.of(
                            context,
                          ).colorScheme.outline.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.l10n.t(
                              'dashboard.requestsUsed',
                              params: {
                                'used': '${sub?.requestsUsed ?? 0}',
                                'total': '${sub?.totalRequestsAllowed ?? 0}',
                              },
                            ),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Current plan: ${sub?.planName ?? 'No active plan'}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Leads remaining: ${sub?.leadsRemaining ?? 0}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(value: progress),
                          ),
                          if (sub == null || sub.needsRenewal) ...[
                            const SizedBox(height: 8),
                            Text(
                              sub == null
                                  ? 'No active subscription found. Buy from website.'
                                  : 'Subscription expired or leads finished. Renew from website.',
                            ),
                            const SizedBox(height: 8),
                            FilledButton.tonal(
                              onPressed: () => _openUpgradeFlow(user.uid),
                              child: const Text('Renew on Website'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            if (_selectedTabIndex == 0) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'My Packages',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton(
                      onPressed: plannerUserId == null
                          ? null
                          : () =>
                                _openCreatePackageDialog(userId: plannerUserId),
                      child: Text(context.l10n.t('planner.addNew')),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: packagesState.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) => Center(
                    child: Text(context.l10n.t('planner.updateFailed')),
                  ),
                  data: (packages) {
                    if (packages.isEmpty) {
                      return Center(
                        child: Text(context.l10n.t('planner.noPackages')),
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                      itemBuilder: (context, index) {
                        final package = packages[index];
                        return _PlannerPackageCard(
                          package: package,
                          actionInProgress:
                              _isPackageActionRunning || plannerUserId == null,
                          onEdit: plannerUserId == null
                              ? () {}
                              : () => _openEditPackageDialog(
                                  userId: plannerUserId,
                                  package: package,
                                ),
                          onDelete: plannerUserId == null
                              ? () {}
                              : () => _deletePackage(
                                  userId: plannerUserId,
                                  package: package,
                                ),
                        );
                      },
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemCount: packages.length,
                    );
                  },
                ),
              ),
            ] else if (_selectedTabIndex == 1) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Text(
                  'My Requests',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Expanded(
                child: IncomingRequestsDashboard(
                  vendorDisplayName: 'Event Planner',
                ),
              ),
            ] else if (_selectedTabIndex == 2 && user != null) ...[
              Expanded(
                child: SubscriptionOverviewScreen(
                  userId: user.uid,
                  role: SubscriptionRole.planner,
                  embedInScroll: true,
                ),
              ),
            ],
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedTabIndex,
          onDestinationSelected: _onBottomTabTapped,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              selectedIcon: Icon(Icons.chat_bubble),
              label: 'Chats',
            ),
            NavigationDestination(
              icon: Icon(Icons.workspace_premium_outlined),
              selectedIcon: Icon(Icons.workspace_premium),
              label: 'Subscription',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

class _PlannerPackageCard extends StatelessWidget {
  const _PlannerPackageCard({
    required this.package,
    required this.onEdit,
    required this.onDelete,
    required this.actionInProgress,
  });

  final PlannerPackageCardData package;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool actionInProgress;

  @override
  Widget build(BuildContext context) {
    final packageIdPreview = package.id.length <= 6
        ? package.id
        : package.id.substring(0, 6);
    final packageIdTag = package.id.length <= 8
        ? '#${package.id}'
        : '#${package.id.substring(package.id.length - 8)}';
    final title = package.packageName.isEmpty
        ? 'Package $packageIdPreview'
        : package.packageName;
    final pricingLabel =
        '${package.pricingCurrency} ${package.pricingBase.toStringAsFixed(package.pricingBase % 1 == 0 ? 0 : 2)}';

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (package.images.isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 130,
                  child: PageView.builder(
                    itemCount: package.images.length,
                    itemBuilder: (context, index) {
                      return Image.network(
                        package.images[index],
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: Colors.grey.shade300,
                          alignment: Alignment.center,
                          child: const Icon(Icons.broken_image_outlined),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.t('planner.editPackage'),
                  onPressed: actionInProgress ? null : onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                ),
                IconButton(
                  tooltip: context.l10n.t('planner.removePackage'),
                  onPressed: actionInProgress ? null : onDelete,
                  icon: const Icon(Icons.delete_outline, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              packageIdTag,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Pricing: $pricingLabel',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              package.serviceDetails,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (package.services.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                package.services.take(4).join(', '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DashboardHero extends StatelessWidget {
  const _DashboardHero({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [colorScheme.primary, colorScheme.secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: colorScheme.primary.withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: Colors.white),
          ),
        ],
      ),
    );
  }
}
