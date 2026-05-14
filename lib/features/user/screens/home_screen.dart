import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/restaurant_provider.dart';
import '../widgets/restaurant_card.dart';
import '../widgets/filter_sheet.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/router/app_router.dart';
import '../../../models/user_model.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  PackageFilters _filters = const PackageFilters();

  @override
  void initState() {
    super.initState();
    PackageFilters.load().then((f) {
      if (mounted) setState(() => _filters = f);
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openFilters(List<dynamic> restaurants) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FilterSheet(
        current: _filters,
        restaurants: restaurants.cast(),
        onApply: (f) => setState(() => _filters = f),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = ref.watch(authProvider).user;
    final restaurantsAsync = ref.watch(restaurantProvider);

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 160,
            pinned: true,
            backgroundColor: AppColors.primary,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.primary, Color(0xFF7F0000)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                padding: const EdgeInsets.fromLTRB(20, 60, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'Hello, ${user?.name.split(' ').first ?? 'there'} 👋',
                      style: GoogleFonts.lato(
                        fontSize: 14,
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'What are you craving?',
                      style: GoogleFonts.lato(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              restaurantsAsync.whenData((restaurants) {
                    return Stack(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.tune, color: Colors.white),
                          tooltip: 'Filter',
                          onPressed: () => _openFilters(restaurants),
                        ),
                        if (_filters.activeCount > 0)
                          Positioned(
                            right: 6,
                            top: 6,
                            child: Container(
                              width: 16,
                              height: 16,
                              decoration: const BoxDecoration(
                                color: AppColors.secondary,
                                shape: BoxShape.circle,
                              ),
                              child: Center(
                                child: Text(
                                  '${_filters.activeCount}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.black,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  }).value ??
                  IconButton(
                    icon: const Icon(Icons.tune, color: Colors.white),
                    onPressed: null,
                  ),
              IconButton(
                icon: const Icon(
                  Icons.receipt_long_outlined,
                  color: Colors.white,
                ),
                tooltip: 'My Purchases',
                onPressed: () => context.push(AppRoutes.myPurchases),
              ),
              IconButton(
                icon: const Icon(Icons.person_outline, color: Colors.white),
                tooltip: 'Profile',
                onPressed: () => context.push(AppRoutes.profile),
              ),
              IconButton(
                icon: const Icon(Icons.logout, color: Colors.white),
                tooltip: 'Sign Out',
                onPressed: () async => ref.read(authProvider.notifier).logout(),
              ),
            ],
          ),

          // Owner-mode banner — only visible when an owner is browsing as customer
          if (user?.role == UserRole.owner)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.storefront_outlined,
                      color: AppColors.warning,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Browsing as customer',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.warning,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => context.pop(),
                      icon: const Icon(Icons.arrow_back, size: 14),
                      label: const Text('Owner Dashboard'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.warning,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Search bar
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v.toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'Search restaurants, packages or cuisine…',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                ),
              ),
            ),
          ),

          // Active filter chips row
          if (_filters.hasAny)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Wrap(
                  spacing: 8,
                  children: [
                    if (_filters.sort != PackageSort.newest)
                      Chip(
                        label: Text(_filters.sort.label),
                        deleteIcon: const Icon(Icons.close, size: 14),
                        onDeleted: () => setState(
                          () => _filters = _filters.copyWith(
                            sort: PackageSort.newest,
                          ),
                        ),
                        backgroundColor: AppColors.info.withValues(alpha: 0.1),
                        labelStyle: const TextStyle(color: AppColors.info),
                      ),
                    if (_filters.minRating > 0)
                      Chip(
                        avatar: const Icon(
                          Icons.star,
                          size: 14,
                          color: AppColors.warning,
                        ),
                        label: Text(
                          '${_filters.minRating.toStringAsFixed(1)}+',
                        ),
                        deleteIcon: const Icon(Icons.close, size: 14),
                        onDeleted: () => setState(
                          () => _filters = _filters.copyWith(minRating: 0.0),
                        ),
                        backgroundColor: AppColors.warning.withValues(
                          alpha: 0.1,
                        ),
                        labelStyle: const TextStyle(color: AppColors.warning),
                      ),
                    if (_filters.cuisine != null)
                      Chip(
                        label: Text(_filters.cuisine!),
                        deleteIcon: const Icon(Icons.close, size: 14),
                        onDeleted: () => setState(
                          () =>
                              _filters = _filters.copyWith(clearCuisine: true),
                        ),
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.1,
                        ),
                        labelStyle: const TextStyle(color: AppColors.primary),
                      ),
                    if (_filters.location != null)
                      Chip(
                        label: Text(_filters.location!),
                        deleteIcon: const Icon(Icons.close, size: 14),
                        onDeleted: () => setState(
                          () =>
                              _filters = _filters.copyWith(clearLocation: true),
                        ),
                        backgroundColor: AppColors.secondary.withValues(
                          alpha: 0.1,
                        ),
                        labelStyle: const TextStyle(color: AppColors.warning),
                      ),
                    if (_filters.maxPrice != null)
                      Chip(
                        label: Text('≤ RWF ${_filters.maxPrice!.toInt()}'),
                        deleteIcon: const Icon(Icons.close, size: 14),
                        onDeleted: () => setState(
                          () =>
                              _filters = _filters.copyWith(clearMaxPrice: true),
                        ),
                        backgroundColor: AppColors.success.withValues(
                          alpha: 0.1,
                        ),
                        labelStyle: const TextStyle(color: AppColors.success),
                      ),
                  ],
                ),
              ),
            ),

          // Content
          restaurantsAsync.when(
            loading: () => SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, _) => const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: RestaurantCardSkeleton(),
                ),
                childCount: 3,
              ),
            ),
            error: (e, _) => SliverFillRemaining(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.wifi_off,
                      size: 48,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(e.toString(), style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 16),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                      onPressed: () =>
                          ref.read(restaurantProvider.notifier).load(),
                    ),
                  ],
                ),
              ),
            ),
            data: (restaurants) {
              var filtered = restaurants.where((r) {
                if (_query.isNotEmpty &&
                    !r.name.toLowerCase().contains(_query) &&
                    !r.cuisine.toLowerCase().contains(_query) &&
                    !r.packages.any(
                        (p) => p.title.toLowerCase().contains(_query))) {
                  return false;
                }
                if (!_filters.matchesRestaurant(r)) return false;
                if (_filters.maxPrice != null &&
                    r.packages.every((p) => p.price > _filters.maxPrice!)) {
                  return false;
                }
                return true;
              }).toList();

              // Apply sort
              switch (_filters.sort) {
                case PackageSort.priceAsc:
                  filtered.sort((a, b) {
                    final aMin = a.packages.isEmpty
                        ? double.infinity
                        : a.packages
                              .map((p) => p.price)
                              .reduce((x, y) => x < y ? x : y);
                    final bMin = b.packages.isEmpty
                        ? double.infinity
                        : b.packages
                              .map((p) => p.price)
                              .reduce((x, y) => x < y ? x : y);
                    return aMin.compareTo(bMin);
                  });
                case PackageSort.priceDesc:
                  filtered.sort((a, b) {
                    final aMax = a.packages.isEmpty
                        ? 0.0
                        : a.packages
                              .map((p) => p.price)
                              .reduce((x, y) => x > y ? x : y);
                    final bMax = b.packages.isEmpty
                        ? 0.0
                        : b.packages
                              .map((p) => p.price)
                              .reduce((x, y) => x > y ? x : y);
                    return bMax.compareTo(aMax);
                  });
                case PackageSort.ratingDesc:
                  filtered.sort((a, b) => b.rating.compareTo(a.rating));
                case PackageSort.newest:
                  break; // keep original order
              }

              if (filtered.isEmpty) {
                return SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.search_off,
                          size: 48,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _query.isNotEmpty
                              ? 'No results for "$_query"'
                              : 'No restaurants match your filters',
                          style: theme.textTheme.bodyMedium,
                        ),
                        if (_filters.hasAny) ...[
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: () => setState(
                              () => _filters = const PackageFilters(),
                            ),
                            child: const Text('Clear filters'),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }

              return SliverList(
                delegate: SliverChildBuilderDelegate((ctx, i) {
                  final r = filtered[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: RestaurantCard(
                      restaurant: r,
                      onTap: () => ctx.push(
                        AppRoutes.restaurantDetailPath(r.id),
                        extra: r,
                      ),
                    ),
                  );
                }, childCount: filtered.length),
              );
            },
          ),

          const SliverPadding(padding: EdgeInsets.only(bottom: 80)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.receipt_long_outlined),
        label: const Text('My Purchases'),
        onPressed: () => context.push(AppRoutes.myPurchases),
      ),
    );
  }
}
