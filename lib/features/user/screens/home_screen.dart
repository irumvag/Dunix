import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:intl/intl.dart';
import '../providers/restaurant_provider.dart';
import '../widgets/restaurant_card.dart';
import '../widgets/filter_sheet.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/router/app_router.dart';
import '../../../models/user_model.dart';
import '../../../models/meal_package_model.dart';
import '../../../models/restaurant_model.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  PackageFilters _filters = const PackageFilters();
  String? _quickCuisine;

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

  void _openFilters(List<RestaurantModel> restaurants) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FilterSheet(
        current: _filters,
        restaurants: restaurants,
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
          // ── App bar ───────────────────────────────────────────────────────
          SliverAppBar(
            expandedHeight: 140,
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
                padding: const EdgeInsets.fromLTRB(20, 56, 20, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      'Hello, ${user?.name.split(' ').first ?? 'there'}',
                      style: GoogleFonts.lato(
                          fontSize: 13, color: Colors.white70),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'What are you craving?',
                      style: GoogleFonts.lato(
                        fontSize: 20,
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
                icon: const Icon(Icons.receipt_long_outlined,
                    color: Colors.white),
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
                onPressed: () => ref.read(authProvider.notifier).logout(),
              ),
            ],
          ),

          // ── Owner browsing banner ─────────────────────────────────────────
          if (user?.role == UserRole.owner)
            SliverToBoxAdapter(
              child: Container(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.storefront_outlined,
                        color: AppColors.warning, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Browsing as customer',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.warning,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => context.pop(),
                      icon: const Icon(Icons.arrow_back, size: 14),
                      label: const Text('Dashboard'),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.warning,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        textStyle: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // ── Search bar ────────────────────────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() {
                  _query = v.toLowerCase();
                  _quickCuisine = null;
                }),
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

          // ── Active filter chips ────────────────────────────────────────────
          if (_filters.hasAny)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                child: Wrap(
                  spacing: 8,
                  children: [
                    if (_filters.sort != PackageSort.newest)
                      Chip(
                        label: Text(_filters.sort.label),
                        deleteIcon: const Icon(Icons.close, size: 14),
                        onDeleted: () => setState(() => _filters =
                            _filters.copyWith(sort: PackageSort.newest)),
                        backgroundColor:
                            AppColors.info.withValues(alpha: 0.1),
                        labelStyle:
                            const TextStyle(color: AppColors.info, fontSize: 12),
                      ),
                    if (_filters.minRating > 0)
                      Chip(
                        avatar: const Icon(Icons.star,
                            size: 14, color: AppColors.warning),
                        label:
                            Text('${_filters.minRating.toStringAsFixed(1)}+'),
                        deleteIcon: const Icon(Icons.close, size: 14),
                        onDeleted: () => setState(() =>
                            _filters = _filters.copyWith(minRating: 0.0)),
                        backgroundColor:
                            AppColors.warning.withValues(alpha: 0.1),
                        labelStyle: const TextStyle(
                            color: AppColors.warning, fontSize: 12),
                      ),
                    if (_filters.cuisine != null)
                      Chip(
                        label: Text(_filters.cuisine!),
                        deleteIcon: const Icon(Icons.close, size: 14),
                        onDeleted: () => setState(() => _filters =
                            _filters.copyWith(clearCuisine: true)),
                        backgroundColor:
                            AppColors.primary.withValues(alpha: 0.1),
                        labelStyle: const TextStyle(
                            color: AppColors.primary, fontSize: 12),
                      ),
                    if (_filters.maxPrice != null)
                      Chip(
                        label:
                            Text('≤ RWF ${_filters.maxPrice!.toInt()}'),
                        deleteIcon: const Icon(Icons.close, size: 14),
                        onDeleted: () => setState(() => _filters =
                            _filters.copyWith(clearMaxPrice: true)),
                        backgroundColor:
                            AppColors.success.withValues(alpha: 0.1),
                        labelStyle: const TextStyle(
                            color: AppColors.success, fontSize: 12),
                      ),
                  ],
                ),
              ),
            ),

          // ── Content ───────────────────────────────────────────────────────
          ...restaurantsAsync.when<List<Widget>>(
            loading: () => [
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (_, _) => const Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                    child: RestaurantCardSkeleton(),
                  ),
                  childCount: 3,
                ),
              ),
            ],
            error: (e, _) => [
              SliverFillRemaining(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.wifi_off,
                            size: 48, color: AppColors.textMuted),
                        const SizedBox(height: 12),
                        Text('Could not load restaurants',
                            style: theme.textTheme.titleMedium),
                        const SizedBox(height: 6),
                        Text(e.toString(),
                            style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.textMuted),
                            textAlign: TextAlign.center),
                        const SizedBox(height: 20),
                        FilledButton.icon(
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retry'),
                          onPressed: () =>
                              ref.read(restaurantProvider.notifier).load(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            data: (restaurants) {
              // Unique cuisines for quick-filter row
              final cuisines = restaurants
                  .map((r) => r.cuisine)
                  .toSet()
                  .where((c) => c.isNotEmpty)
                  .toList()
                ..sort();

              // All available packages across all restaurants
              final allPackages = restaurants
                  .expand((r) => r.packages
                      .where((p) => p.isAvailable)
                      .map((p) => _PackageWithRestaurant(p, r)))
                  .toList();

              // Filter restaurants
              var filtered = restaurants.where((r) {
                if (_quickCuisine != null && r.cuisine != _quickCuisine) {
                  return false;
                }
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
                  break;
              }

              final showDeals = allPackages.isNotEmpty &&
                  _query.isEmpty &&
                  !_filters.hasAny &&
                  _quickCuisine == null;

              return [
                // ── Cuisine quick-filter row ──────────────────────────────
                if (cuisines.isNotEmpty && _query.isEmpty)
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding:
                            const EdgeInsets.fromLTRB(16, 4, 16, 4),
                        children: [
                          _CuisineChip(
                            label: 'All',
                            selected: _quickCuisine == null,
                            onTap: () =>
                                setState(() => _quickCuisine = null),
                          ),
                          ...cuisines.map((c) => _CuisineChip(
                                label: c,
                                selected: _quickCuisine == c,
                                onTap: () =>
                                    setState(() => _quickCuisine = c),
                              )),
                        ],
                      ),
                    ),
                  ),

                // ── Today's Deals ─────────────────────────────────────────
                if (showDeals) ...[
                  SliverToBoxAdapter(
                    child: _SectionHeader(
                      title: "Today's Deals",
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 256,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding:
                            const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        itemCount: allPackages.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: 12),
                        itemBuilder: (ctx, i) {
                          final item = allPackages[i];
                          return _PackageDealCard(
                            package: item.package,
                            restaurant: item.restaurant,
                            onTap: () => ctx.push(
                              AppRoutes.packageDetailPath(item.package.id),
                              extra: item.package,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],

                // ── Restaurants header ────────────────────────────────────
                SliverToBoxAdapter(
                  child: _SectionHeader(
                    title: _quickCuisine != null
                        ? '$_quickCuisine Restaurants'
                        : 'Restaurants',
                    trailing: filtered.isNotEmpty
                        ? '${filtered.length} found'
                        : null,
                    padding: EdgeInsets.fromLTRB(
                        16, showDeals ? 4 : 14, 16, 8),
                  ),
                ),

                // ── Restaurant list ───────────────────────────────────────
                if (filtered.isEmpty)
                  SliverFillRemaining(
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.search_off,
                              size: 48, color: AppColors.textMuted),
                          const SizedBox(height: 12),
                          Text(
                            _query.isNotEmpty
                                ? 'No results for "$_query"'
                                : _quickCuisine != null
                                    ? 'No $_quickCuisine restaurants right now'
                                    : 'No restaurants match your filters',
                            style: theme.textTheme.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                          if (_filters.hasAny || _quickCuisine != null) ...[
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: () => setState(() {
                                _filters = const PackageFilters();
                                _quickCuisine = null;
                              }),
                              child: const Text('Clear filters'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  )
                else
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (ctx, i) {
                        final r = filtered[i];
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                          child: RestaurantCard(
                            restaurant: r,
                            onTap: () => ctx.push(
                              AppRoutes.restaurantDetailPath(r.id),
                              extra: r,
                            ),
                          ),
                        );
                      },
                      childCount: filtered.length,
                    ),
                  ),
              ];
            },
          ),

          const SliverPadding(padding: EdgeInsets.only(bottom: 32)),
        ],
      ),
    );
  }
}

// ── Section header ────────────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  final String title;
  final String? trailing;
  final EdgeInsets padding;

  const _SectionHeader({
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 8),
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Text(title, style: theme.textTheme.headlineMedium),
          if (trailing != null) ...[
            const Spacer(),
            Text(
              trailing!,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Cuisine quick-filter chip ─────────────────────────────────────────────────
class _CuisineChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CuisineChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : Colors.grey.shade300,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.textDark,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Helper data class ─────────────────────────────────────────────────────────
class _PackageWithRestaurant {
  final MealPackageModel package;
  final RestaurantModel restaurant;
  const _PackageWithRestaurant(this.package, this.restaurant);
}

// ── Horizontal deal card ──────────────────────────────────────────────────────
class _PackageDealCard extends StatelessWidget {
  final MealPackageModel package;
  final RestaurantModel restaurant;
  final VoidCallback? onTap;

  const _PackageDealCard({
    required this.package,
    required this.restaurant,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currFmt = NumberFormat('#,##0', 'en_US');
    final hasDiscount = package.discountPercent > 0;

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 200,
        child: Card(
          clipBehavior: Clip.antiAlias,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image with badges
              Stack(
                children: [
                  SizedBox(
                    height: 140,
                    width: double.infinity,
                    child: package.imageUrl != null
                        ? CachedNetworkImage(
                            imageUrl: package.imageUrl!,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => Container(
                              color: AppColors.primary
                                  .withValues(alpha: 0.08),
                            ),
                            errorWidget: (_, _, _) => Container(
                              color: AppColors.primary
                                  .withValues(alpha: 0.08),
                              child: const Center(
                                child: Icon(Icons.restaurant_menu,
                                    size: 32, color: AppColors.primary),
                              ),
                            ),
                          )
                        : Container(
                            color:
                                AppColors.primary.withValues(alpha: 0.08),
                            child: const Center(
                              child: Icon(Icons.restaurant_menu,
                                  size: 32, color: AppColors.primary),
                            ),
                          ),
                  ),
                  if (hasDiscount)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.error,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${package.discountPercent}% OFF',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  // Slots left badge — bottom
                  Positioned(
                    bottom: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${package.remainingSlots} left',
                        style: TextStyle(
                          color: package.remainingSlots <= 3
                              ? AppColors.secondary
                              : Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      package.title,
                      style: theme.textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      restaurant.name,
                      style: theme.textTheme.labelSmall
                          ?.copyWith(color: AppColors.textMuted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Text(
                          'RWF ${currFmt.format(package.price)}',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const Spacer(),
                        const Icon(Icons.arrow_forward_ios,
                            size: 10, color: AppColors.textMuted),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
