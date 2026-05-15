import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../models/meal_package_model.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/router/app_router.dart';
import '../../../core/widgets/primary_button.dart';

class PackageDetailScreen extends StatefulWidget {
  final String packageId;
  final MealPackageModel? package;

  const PackageDetailScreen({super.key, required this.packageId, this.package});

  @override
  State<PackageDetailScreen> createState() => _PackageDetailScreenState();
}

class _PackageDetailScreenState extends State<PackageDetailScreen> {
  int _qty = 1;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pkg = widget.package;
    if (pkg == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Package')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final currFmt = NumberFormat('#,##0', 'en_US');
    final dateFmt = DateFormat('d MMM yyyy');
    final daysLeft = pkg.expiresAt.difference(DateTime.now()).inDays;
    final slotPct = pkg.totalSlots > 0
        ? pkg.remainingSlots / pkg.totalSlots
        : 0.0;
    final maxQty = pkg.remainingSlots < 5 ? pkg.remainingSlots : 5;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 220,
            pinned: true,
            backgroundColor: AppColors.primary,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
              onPressed: () => context.pop(),
            ),
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                pkg.restaurantName,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              background: pkg.imageUrl != null
                  ? CachedNetworkImage(
                      imageUrl: pkg.imageUrl!,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => Shimmer.fromColors(
                        baseColor: AppColors.primary.withValues(alpha: 0.6),
                        highlightColor: AppColors.primary.withValues(alpha: 0.3),
                        child: Container(color: AppColors.primary),
                      ),
                      errorWidget: (_, _, _) => Container(
                        color: AppColors.primary.withValues(alpha: 0.8),
                        child: const Icon(
                          Icons.restaurant,
                          size: 64,
                          color: Colors.white54,
                        ),
                      ),
                    )
                  : Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.primary, Color(0xFF7F0000)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: const Icon(
                        Icons.restaurant_menu,
                        size: 64,
                        color: Colors.white54,
                      ),
                    ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title + price
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          pkg.title,
                          style: theme.textTheme.displaySmall,
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'RWF ${currFmt.format(pkg.price)}',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'per package',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                          if (pkg.discountPercent > 0)
                            Text(
                              '${pkg.discountPercent}% off 2+',
                              style: GoogleFonts.lato(
                                fontSize: 11,
                                color: AppColors.success,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Description
                  Text(pkg.description, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 20),

                  // Quantity selector
                  if (pkg.isAvailable) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Quantity', style: theme.textTheme.labelLarge),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              IconButton(
                                onPressed: _qty > 1
                                    ? () => setState(() => _qty--)
                                    : null,
                                icon: const Icon(Icons.remove_circle_outlined),
                                color: AppColors.primary,
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: Text(
                                  '$_qty',
                                  style: theme.textTheme.headlineMedium,
                                ),
                              ),
                              IconButton(
                                onPressed: _qty < maxQty
                                    ? () => setState(() => _qty++)
                                    : null,
                                icon: const Icon(Icons.add_circle_outlined),
                                color: AppColors.primary,
                              ),
                              const Spacer(),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'RWF ${currFmt.format(pkg.totalPrice(_qty))}',
                                    style: theme.textTheme.headlineMedium
                                        ?.copyWith(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                  if (_qty > 1 && pkg.discountPercent > 0)
                                    Text(
                                      '${pkg.discountPercent}% off!',
                                      style: GoogleFonts.lato(
                                        fontSize: 12,
                                        color: AppColors.success,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Availability card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Availability',
                              style: theme.textTheme.labelLarge,
                            ),
                            Text(
                              '${pkg.remainingSlots} / ${pkg.totalSlots} left',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: slotPct < 0.2
                                    ? AppColors.error
                                    : AppColors.success,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: slotPct,
                            minHeight: 8,
                            backgroundColor: Colors.grey.shade200,
                            color: slotPct < 0.2
                                ? AppColors.error
                                : AppColors.success,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(
                              Icons.timer_outlined,
                              size: 14,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              daysLeft <= 0
                                  ? 'Expires today!'
                                  : 'Expires in $daysLeft day${daysLeft == 1 ? '' : 's'} '
                                        '(${dateFmt.format(pkg.expiresAt)})',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: daysLeft <= 1
                                    ? AppColors.warning
                                    : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Included items
                  if (pkg.includedItems.isNotEmpty) ...[
                    Text(
                      "What's Included",
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 10),
                    ...pkg.includedItems.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.check_circle,
                              size: 16,
                              color: AppColors.secondary,
                            ),
                            const SizedBox(width: 8),
                            Text(item, style: theme.textTheme.bodyMedium),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          MediaQuery.of(context).padding.bottom + 12,
        ),
        child: PrimaryButton(
          label: pkg.isAvailable
              ? 'Buy $_qty meal${_qty > 1 ? 's' : ''} · RWF ${currFmt.format(pkg.totalPrice(_qty))}'
              : pkg.remainingSlots == 0
              ? 'Sold Out'
              : 'Not Available',
          onPressed: pkg.isAvailable
              ? () => context.push(
                  AppRoutes.checkoutPath(pkg.id),
                  extra: {'package': pkg, 'quantity': _qty},
                )
              : null,
          icon: pkg.isAvailable ? Icons.shopping_bag_outlined : null,
        ),
      ),
    );
  }
}
