import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../shared/providers/app_update_provider.dart';
import '../../../../shared/providers/user_location_provider.dart';
import '../../../../shared/screens/app_settings_screen.dart';
import '../../../../shared/screens/location_addresses_screen.dart';
import '../../../notifications/presentation/widgets/notification_bell_button.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../hoster/presentation/providers/hoster_providers.dart';
import '../../../hoster/presentation/screens/my_requests_screen.dart';
import '../../../hoster/presentation/screens/vendor_list_screen.dart';
import '../../../hoster/presentation/screens/vendor_search_screen.dart';
import 'profile_screen.dart';

class HosterHomeScreen extends ConsumerStatefulWidget {
  const HosterHomeScreen({super.key});

  @override
  ConsumerState<HosterHomeScreen> createState() => _HosterHomeScreenState();
}

class _HosterHomeScreenState extends ConsumerState<HosterHomeScreen> {
  DateTime? _lastBackPressedAt;
  int _selectedTabIndex = 0;
  String? _vendorTabInitialCategory;
  bool _locationBootstrapAttempted = false;
  bool _updateDialogShown = false;

  void _onBottomTabTapped(int index) {
    if (index == _selectedTabIndex && index != 1) return;

    if (index == 1) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const VendorSearchScreen(),
        ),
      );
      return;
    }

    setState(() {
      if (index == 3) {
        _vendorTabInitialCategory = null;
      }
      _selectedTabIndex = index;
    });
  }

  void _openVendorTab({String? initialCategory}) {
    setState(() {
      _vendorTabInitialCategory = initialCategory;
      _selectedTabIndex = 3;
    });
  }

  void _openPlannerTab() {
    setState(() => _selectedTabIndex = 4);
  }

  void _openRequestsTab() {
    setState(() => _selectedTabIndex = 2);
  }

  void _openHomeTab() {
    if (_selectedTabIndex == 0) return;
    setState(() => _selectedTabIndex = 0);
  }

  void _openSearchScreen() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const VendorSearchScreen(),
      ),
    );
  }

  Widget _buildTabBody() {
    switch (_selectedTabIndex) {
      case 2:
        return const MyRequestsScreen();
      case 3:
        return VendorListScreen(
          key: ValueKey<String>('vendors-${_vendorTabInitialCategory ?? 'all'}'),
          initialCategory: _vendorTabInitialCategory,
          roleFilter: ProviderRoleFilter.vendor,
          customTitle: 'Vendors',
        );
      case 4:
        return const VendorListScreen(
          roleFilter: ProviderRoleFilter.planner,
          customTitle: 'Planners',
        );
      default:
        return const SizedBox.shrink();
    }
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
    if (_selectedTabIndex != 0) {
      _openHomeTab();
      return false;
    }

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
    final userId = user?.uid;

    if (userId != null && !_locationBootstrapAttempted) {
      _locationBootstrapAttempted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final service = ref.read(userLocationServiceProvider);
        final existing = await service.readUserLocation(userId);
        if (!context.mounted) return;
        if (existing.selectedAddress.trim().isNotEmpty) return;

        try {
          await service.fetchAndSaveCurrentAddress(userId);
        } catch (_) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Allow location permission to auto-detect address.'),
            ),
          );
        }
      });
    }

    final locationState = userId == null
        ? const AsyncData(UserLocationData.empty)
        : ref.watch(userLocationProvider(userId));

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
        appBar: _selectedTabIndex == 0
            ? AppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  'assets/images/tevent_ico.png',
                  width: 24,
                  height: 24,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 8),
              Text(context.l10n.t('app.name')),
            ],
          ),
          actions: [
            IconButton(
              tooltip: context.l10n.t('home.profile'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(forcedRole: 'host'),
                  ),
                );
              },
              icon: const Icon(Icons.person_outline),
            ),
            IconButton(
              tooltip: context.l10n.t('home.search'),
              onPressed: _openSearchScreen,
              icon: const Icon(Icons.search),
            ),
            IconButton(
              tooltip: context.l10n.t('home.myRequests'),
              onPressed: _openRequestsTab,
              icon: const Icon(Icons.mark_chat_unread_outlined),
            ),
            if (userId != null)
              NotificationBellButton(
                userId: userId,
                allowedTypes: const <String>{
                  'request_available',
                  'request_not_available',
                },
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
        )
            : null,
        body: _selectedTabIndex == 0
            ? CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: _HeroHeader(
                  onExplore: () => _openVendorTab(),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _LocationSelectorBar(
                locationText: locationState.when(
                  loading: () => 'Loading location...',
                  error: (_, _) => context.l10n.t('home.locationPlaceholder'),
                  data: (data) {
                    final selected = data.selectedAddress.trim();
                    return selected.isEmpty
                        ? context.l10n.t('home.locationPlaceholder')
                        : selected;
                  },
                ),
                onTap: () {
                  if (userId == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Please sign in to manage location.')),
                    );
                    return;
                  }
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LocationAddressesScreen(userId: userId),
                    ),
                  );
                },
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 170,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: 4,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    return _PromoImageCard(
                      index: index,
                      onExplore: () => _openVendorTab(),
                    );
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _SectionHeader(
                title: context.l10n.t('home.categories'),
                onViewAll: () => _openVendorTab(),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 106,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: hosterCategories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final category = hosterCategories[index];
                    return _CategoryCircle(
                      label: category,
                      icon: _categoryIcon(category),
                      onTap: () => _openVendorTab(initialCategory: category),
                    );
                  },
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: _SectionHeader(
                title: 'Top Demanding Categories',
                onViewAll: () => _openVendorTab(),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 290,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  children: [
                    _DemandingCard(
                      cardIndex: 0,
                      title: 'Photographer for you',
                      location: 'Your City',
                      rating: '4.6',
                      category: 'Photographer',
                      onExplore: _openVendorTab,
                    ),
                    const SizedBox(width: 12),
                    _DemandingCard(
                      cardIndex: 1,
                      title: 'Venues in your city',
                      location: 'Your City',
                      rating: '4.8',
                      category: 'Venue',
                      onExplore: _openVendorTab,
                    ),
                    const SizedBox(width: 12),
                    _DemandingCard(
                      cardIndex: 2,
                      title: 'Planners',
                      location: 'Your City',
                      rating: '4.7',
                      category: 'More',
                      onExplore: _openPlannerTab,
                    ),
                  ],
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 20)),
          ],
        )
            : _buildTabBody(),
        bottomNavigationBar: _HosterAnimatedBottomNav(
          selectedIndex: _selectedTabIndex,
          onTap: _onBottomTabTapped,
        ),
      ),
    );
  }
}

class _LocationSelectorBar extends StatelessWidget {
  const _LocationSelectorBar({
    required this.onTap,
    required this.locationText,
  });

  final VoidCallback onTap;
  final String locationText;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: colorScheme.surface,
            border: Border.all(
              color: colorScheme.outline.withValues(alpha: 0.6),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.location_on_outlined),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  locationText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Icon(Icons.keyboard_arrow_down),
            ],
          ),
        ),
      ),
    );
  }
}

class _HosterNavItem {
  const _HosterNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class _HosterAnimatedBottomNav extends StatelessWidget {
  const _HosterAnimatedBottomNav({
    required this.selectedIndex,
    required this.onTap,
  });

  final int selectedIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    const items = <_HosterNavItem>[
      _HosterNavItem(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home,
        label: 'Home',
      ),
      _HosterNavItem(
        icon: Icons.search_outlined,
        selectedIcon: Icons.search,
        label: 'Search',
      ),
      _HosterNavItem(
        icon: Icons.chat_bubble_outline,
        selectedIcon: Icons.chat_bubble,
        label: 'Requests',
      ),
      _HosterNavItem(
        icon: Icons.storefront_outlined,
        selectedIcon: Icons.storefront,
        label: 'Vendors',
      ),
      _HosterNavItem(
        icon: Icons.event_outlined,
        selectedIcon: Icons.event,
        label: 'Planner',
      ),
    ];

    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: colorScheme.outline.withValues(alpha: 0.24),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: List<Widget>.generate(items.length, (index) {
            final item = items[index];
            final isSelected = selectedIndex == index;
            return Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onTap(index),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 340),
                        curve: Curves.easeOutCubic,
                        width: isSelected ? 48 : 36,
                        height: 34,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? colorScheme.primary.withValues(alpha: 0.16)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: AnimatedScale(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOut,
                          scale: isSelected ? 1.08 : 1,
                          child: Icon(
                            isSelected ? item.selectedIcon : item.icon,
                            color: isSelected
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant,
                            size: 21,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOut,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected
                              ? colorScheme.primary
                              : colorScheme.onSurfaceVariant,
                        ),
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final heroImageUrl = AppConstants.homeHeroImageUrl.trim();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: heroImageUrl.isEmpty
            ? LinearGradient(
                colors: [colorScheme.primary, colorScheme.secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        image: heroImageUrl.isEmpty
            ? null
            : DecorationImage(
                image: NetworkImage(heroImageUrl),
                fit: BoxFit.cover,
              ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: colorScheme.primary.withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 220,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.t('home.planFaster'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      shadows: const [
                        Shadow(
                          color: Colors.black54,
                          offset: Offset(0, 1),
                          blurRadius: 6,
                        ),
                      ],
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                context.l10n.t('home.discoverVendors'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white70,
                      shadows: const [
                        Shadow(
                          color: Colors.black54,
                          offset: Offset(0, 1),
                          blurRadius: 6,
                        ),
                      ],
                    ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: colorScheme.tertiary,
                  foregroundColor: colorScheme.onTertiary,
                  minimumSize: const Size(170, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: onExplore,
                child: Text(context.l10n.t('home.findVendors')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.onViewAll});

  final String title;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          TextButton(
            onPressed: onViewAll,
            child: Text(context.l10n.t('home.viewAll')),
          ),
        ],
      ),
    );
  }
}

class _CategoryCircle extends StatelessWidget {
  const _CategoryCircle({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 104,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    colorScheme.primary.withValues(alpha: 0.14),
                    colorScheme.secondary.withValues(alpha: 0.2),
                  ],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: colorScheme.outline.withValues(alpha: 0.4),
                ),
              ),
              child: Icon(icon, color: colorScheme.primary),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _DemandingCard extends StatelessWidget {
  const _DemandingCard({
    required this.cardIndex,
    required this.title,
    required this.location,
    required this.rating,
    required this.category,
    required this.onExplore,
  });

  final int cardIndex;
  final String title;
  final String location;
  final String rating;
  final String category;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final imageStart = cardIndex * 3;
    final cardImages = List<String>.generate(3, (index) {
      final imageIndex = imageStart + index;
      if (imageIndex >= 0 &&
          imageIndex < AppConstants.topDemandingImageUrls.length) {
        return AppConstants.topDemandingImageUrls[imageIndex].trim();
      }
      return '';
    });
    return SizedBox(
      width: 260,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 130,
              child: PageView.builder(
                itemCount: cardImages.length,
                itemBuilder: (context, index) {
                  final imageUrl = cardImages[index];
                  if (imageUrl.isEmpty) {
                    return Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            colorScheme.primary.withValues(alpha: 0.14),
                            colorScheme.secondary.withValues(alpha: 0.22),
                          ],
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        _categoryIcon(category),
                        size: 36,
                        color: colorScheme.primary,
                      ),
                    );
                  }

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        imageUrl,
                        fit: BoxFit.cover,
                      ),
                      Container(
                        color: Colors.black.withValues(alpha: 0.12),
                      ),
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(location),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.star, color: Colors.amber, size: 18),
                      const SizedBox(width: 4),
                      Text(rating),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                        foregroundColor: colorScheme.onTertiary,
                        backgroundColor: colorScheme.tertiary,
                        minimumSize: const Size(96, 36),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () {
                        onExplore();
                      },
                      child: Text(
                        context.l10n.t('requests.checkAvailability'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PromoImageCard extends StatelessWidget {
  const _PromoImageCard({required this.index, required this.onExplore});

  final int index;
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final imageUrl = index < AppConstants.homePromoImageUrls.length
        ? AppConstants.homePromoImageUrls[index].trim()
        : '';
    final promoTitles = <String>[
      'Pandit for your rituals',
      'Decor for every moment',
      'Mehendi artists near you',
      'DJ for your celebration',
    ];
    final promoSubtitles = <String>[
      'Book trusted pandit services for every ceremony.',
      'Find decor teams that match your event style.',
      'Discover top mehendi artists for your big day.',
      'Get energetic DJ services to keep guests dancing.',
    ];
    final promoTitle =
        index < promoTitles.length ? promoTitles[index] : context.l10n.t('home.planFaster');
    final promoSubtitle = index < promoSubtitles.length
        ? promoSubtitles[index]
        : context.l10n.t('home.discoverVendors');

    return Container(
      width: 280,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: imageUrl.isEmpty
            ? LinearGradient(
                colors: [colorScheme.primary, colorScheme.secondary],
              )
            : null,
        image: imageUrl.isEmpty
            ? null
            : DecorationImage(
                image: NetworkImage(imageUrl),
                fit: BoxFit.cover,
              ),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Colors.black.withValues(alpha: imageUrl.isEmpty ? 0.16 : 0.42),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              promoTitle,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              promoSubtitle,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white70,
                  ),
            ),
            const Spacer(),
            Align(
              alignment: Alignment.bottomRight,
              child: FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: colorScheme.tertiary,
                  foregroundColor: colorScheme.onTertiary,
                ),
                onPressed: onExplore,
                child: Text(context.l10n.t('home.explore')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _categoryIcon(String category) {
  switch (category) {
    case 'Photographer':
      return Icons.camera_alt_outlined;
    case 'DJ':
      return Icons.music_note_outlined;
    case 'Pandit':
      return Icons.temple_hindu_outlined;
    case 'Band':
      return Icons.queue_music_outlined;
    case 'Venue':
      return Icons.home_work_outlined;
    case 'Decor':
      return Icons.auto_awesome_outlined;
    case 'Catering':
      return Icons.restaurant_outlined;
    case 'Cars':
      return Icons.directions_car_outlined;
    default:
      return Icons.widgets_outlined;
  }
}
