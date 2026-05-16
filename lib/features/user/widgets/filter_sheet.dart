import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/constants/app_colors.dart';
import '../../../models/restaurant_model.dart';

// ── Sort options ──────────────────────────────────────────────────────────────
enum PackageSort {
  newest,
  priceAsc,
  priceDesc,
  ratingDesc;

  String get label {
    switch (this) {
      case PackageSort.newest:
        return 'Newest';
      case PackageSort.priceAsc:
        return 'Price: Low → High';
      case PackageSort.priceDesc:
        return 'Price: High → Low';
      case PackageSort.ratingDesc:
        return 'Top Rated';
    }
  }
}

// ── Filter model ──────────────────────────────────────────────────────────────
class PackageFilters {
  final double? maxPrice;
  final String? cuisine;
  final String? location;
  final bool availableOnly;
  final double minRating;
  final PackageSort sort;

  const PackageFilters({
    this.maxPrice,
    this.cuisine,
    this.location,
    this.availableOnly = true,
    this.minRating = 0.0,
    this.sort = PackageSort.newest,
  });

  PackageFilters copyWith({
    double? maxPrice,
    String? cuisine,
    String? location,
    bool? availableOnly,
    double? minRating,
    PackageSort? sort,
    bool clearMaxPrice = false,
    bool clearCuisine = false,
    bool clearLocation = false,
  }) => PackageFilters(
    maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
    cuisine: clearCuisine ? null : (cuisine ?? this.cuisine),
    location: clearLocation ? null : (location ?? this.location),
    availableOnly: availableOnly ?? this.availableOnly,
    minRating: minRating ?? this.minRating,
    sort: sort ?? this.sort,
  );

  bool get hasAny =>
      maxPrice != null ||
      cuisine != null ||
      location != null ||
      minRating > 0 ||
      sort != PackageSort.newest;

  int get activeCount => [
    maxPrice != null,
    cuisine != null,
    location != null,
    minRating > 0,
    sort != PackageSort.newest,
  ].where((b) => b).length;

  bool matchesRestaurant(RestaurantModel r) {
    if (cuisine != null && r.cuisine.toLowerCase() != cuisine!.toLowerCase()) {
      return false;
    }
    if (location != null &&
        !r.address.toLowerCase().contains(location!.toLowerCase())) {
      return false;
    }
    if (minRating > 0 && r.rating < minRating) return false;
    return true;
  }

  // ── Persistence ─────────────────────────────────────────────────────────────
  static const _prefsKey = 'pkg_filters_v1';

  Map<String, dynamic> toJson() => {
    if (maxPrice != null) 'maxPrice': maxPrice,
    if (cuisine != null) 'cuisine': cuisine,
    if (location != null) 'location': location,
    'availableOnly': availableOnly,
    'minRating': minRating,
    'sort': sort.index,
  };

  static PackageFilters fromJson(Map<String, dynamic> json) => PackageFilters(
    maxPrice: (json['maxPrice'] as num?)?.toDouble(),
    cuisine: json['cuisine'] as String?,
    location: json['location'] as String?,
    availableOnly: json['availableOnly'] as bool? ?? true,
    minRating: (json['minRating'] as num?)?.toDouble() ?? 0.0,
    sort: PackageSort.values[json['sort'] as int? ?? 0],
  );

  static Future<PackageFilters> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return const PackageFilters();
      return PackageFilters.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const PackageFilters();
    }
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(toJson()));
    } catch (_) {}
  }
}

// ── Filter bottom sheet ───────────────────────────────────────────────────────
class FilterSheet extends StatefulWidget {
  final PackageFilters current;
  final List<RestaurantModel> restaurants;
  final ValueChanged<PackageFilters> onApply;

  const FilterSheet({
    super.key,
    required this.current,
    required this.restaurants,
    required this.onApply,
  });

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late double _maxPrice;
  late String? _cuisine;
  late String? _location;
  late bool _availableOnly;
  late double _minRating;
  late PackageSort _sort;

  static const _maxPriceLimit = 500000.0;

  @override
  void initState() {
    super.initState();
    _maxPrice = widget.current.maxPrice ?? _maxPriceLimit;
    _cuisine = widget.current.cuisine;
    _location = widget.current.location;
    _availableOnly = widget.current.availableOnly;
    _minRating = widget.current.minRating;
    _sort = widget.current.sort;
  }

  List<String> get _cuisines =>
      widget.restaurants.map((r) => r.cuisine).toSet().toList()..sort();

  List<String> get _locations {
    return widget.restaurants
        .expand((r) => r.address.split(','))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  void _reset() => setState(() {
    _maxPrice = _maxPriceLimit;
    _cuisine = null;
    _location = null;
    _availableOnly = true;
    _minRating = 0.0;
    _sort = PackageSort.newest;
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).padding.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Header
            Row(
              children: [
                Text('Filter & Sort', style: theme.textTheme.headlineMedium),
                const Spacer(),
                TextButton(onPressed: _reset, child: const Text('Reset All')),
              ],
            ),
            const SizedBox(height: 16),

            // ── Sort ──────────────────────────────────────────────────────
            Text(
              'Sort By',
              style: GoogleFonts.lato(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<PackageSort>(
              initialValue: _sort,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              items: PackageSort.values
                  .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
                  .toList(),
              onChanged: (v) => setState(() => _sort = v!),
            ),
            const SizedBox(height: 20),

            // ── Minimum Rating ────────────────────────────────────────────
            Text(
              'Minimum Rating',
              style: GoogleFonts.lato(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                _ratingChip('Any', 0.0),
                _ratingChip('3.0+', 3.0),
                _ratingChip('4.0+', 4.0),
                _ratingChip('4.5+', 4.5),
              ],
            ),
            const SizedBox(height: 20),

            // ── Budget ────────────────────────────────────────────────────
            Text(
              'Max Budget',
              style: GoogleFonts.lato(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Text('0'),
                Expanded(
                  child: Slider(
                    value: _maxPrice,
                    min: 0,
                    max: _maxPriceLimit,
                    divisions: 50,
                    activeColor: AppColors.primary,
                    onChanged: (v) => setState(() => _maxPrice = v),
                  ),
                ),
                Text('RWF ${(_maxPrice / 1000).toStringAsFixed(0)}k'),
              ],
            ),
            if (_maxPrice < _maxPriceLimit)
              Text(
                'Up to RWF ${_maxPrice.toInt()}',
                style: GoogleFonts.lato(color: AppColors.primary, fontSize: 12),
              ),

            const SizedBox(height: 16),

            // ── Food Type ─────────────────────────────────────────────────
            Text(
              'Food Type',
              style: GoogleFonts.lato(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                FilterChip(
                  label: const Text('All'),
                  selected: _cuisine == null,
                  onSelected: (_) => setState(() => _cuisine = null),
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  selectedColor: AppColors.primary.withValues(alpha: 0.18),
                  side: BorderSide(
                    color: theme.colorScheme.outline.withValues(alpha: 0.4),
                  ),
                  checkmarkColor: AppColors.primary,
                  labelStyle: theme.textTheme.labelMedium,
                ),
                ..._cuisines.map(
                  (c) => FilterChip(
                    label: Text(c),
                    selected: _cuisine == c,
                    onSelected: (_) =>
                        setState(() => _cuisine = _cuisine == c ? null : c),
                    backgroundColor: theme.colorScheme.surfaceContainerHighest,
                    selectedColor: AppColors.primary.withValues(alpha: 0.18),
                    side: BorderSide(
                      color: theme.colorScheme.outline.withValues(alpha: 0.4),
                    ),
                    checkmarkColor: AppColors.primary,
                    labelStyle: theme.textTheme.labelMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Location ──────────────────────────────────────────────────
            Text(
              'Location',
              style: GoogleFonts.lato(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                FilterChip(
                  label: const Text('All'),
                  selected: _location == null,
                  onSelected: (_) => setState(() => _location = null),
                  backgroundColor: theme.colorScheme.surfaceContainerHighest,
                  selectedColor: AppColors.secondary.withValues(alpha: 0.18),
                  side: BorderSide(
                    color: theme.colorScheme.outline.withValues(alpha: 0.4),
                  ),
                  checkmarkColor: AppColors.warning,
                  labelStyle: theme.textTheme.labelMedium,
                ),
                ..._locations
                    .take(6)
                    .map(
                      (l) => FilterChip(
                        label: Text(
                          l,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        selected: _location == l,
                        onSelected: (_) => setState(
                          () => _location = _location == l ? null : l,
                        ),
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                        selectedColor: AppColors.secondary.withValues(
                          alpha: 0.18,
                        ),
                        side: BorderSide(
                          color: theme.colorScheme.outline.withValues(
                            alpha: 0.4,
                          ),
                        ),
                        checkmarkColor: AppColors.warning,
                        labelStyle: theme.textTheme.labelMedium,
                      ),
                    ),
              ],
            ),
            const SizedBox(height: 16),

            // ── Available only ────────────────────────────────────────────
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Show available deals only',
                style: GoogleFonts.lato(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                'Hide sold out and expired packages',
                style: GoogleFonts.lato(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
              value: _availableOnly,
              activeThumbColor: AppColors.primary,
              onChanged: (v) => setState(() => _availableOnly = v),
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  final result = PackageFilters(
                    maxPrice: _maxPrice < _maxPriceLimit ? _maxPrice : null,
                    cuisine: _cuisine,
                    location: _location,
                    availableOnly: _availableOnly,
                    minRating: _minRating,
                    sort: _sort,
                  );
                  result.save(); // persist
                  widget.onApply(result);
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Apply Filters',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ratingChip(String label, double value) {
    final selected = _minRating == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _minRating = value),
      selectedColor: AppColors.warning.withValues(alpha: 0.2),
      checkmarkColor: AppColors.warning,
      avatar: selected
          ? null
          : (value > 0
                ? const Icon(Icons.star, size: 14, color: AppColors.warning)
                : null),
    );
  }
}
