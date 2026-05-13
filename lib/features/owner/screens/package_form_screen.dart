import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../providers/owner_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../mock/mock_data.dart';
import '../../../mock/mock_flag.dart';
import '../../../models/meal_package_model.dart';

class PackageFormScreen extends ConsumerStatefulWidget {
  final MealPackageModel? existingPackage;

  const PackageFormScreen({super.key, this.existingPackage});

  @override
  ConsumerState<PackageFormScreen> createState() => _PackageFormScreenState();
}

class _PackageFormScreenState extends ConsumerState<PackageFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleCtrl;
  late TextEditingController _descCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _slotsCtrl;
  late TextEditingController _itemsCtrl;
  late DateTime _expiresAt;
  bool _isLoading = false;

  File? _imageFile;
  String? _imageUrl;
  int _discountPercent = 0;
  PackageType _packageType = PackageType.oneTime;
  int _mealsPerDay = 1;
  late TextEditingController _mealsPerDayCtrl;

  bool get _isEditing => widget.existingPackage != null;

  @override
  void initState() {
    super.initState();
    final p = widget.existingPackage;
    _titleCtrl = TextEditingController(text: p?.title ?? '');
    _descCtrl = TextEditingController(text: p?.description ?? '');
    _priceCtrl =
        TextEditingController(text: p != null ? p.price.toInt().toString() : '');
    _slotsCtrl =
        TextEditingController(text: p != null ? p.totalSlots.toString() : '');
    _itemsCtrl =
        TextEditingController(text: p?.includedItems.join(', ') ?? '');
    _expiresAt = p?.expiresAt ?? DateTime.now().add(const Duration(days: 7));
    _imageUrl = p?.imageUrl;
    _discountPercent = p?.discountPercent ?? 0;
    _packageType = p?.packageType ?? PackageType.oneTime;
    _mealsPerDay = p?.mealsPerDay ?? 1;
    _mealsPerDayCtrl =
        TextEditingController(text: _mealsPerDay.toString());
  }

  void _onPackageTypeChanged(PackageType type) {
    setState(() {
      _packageType = type;
      final days = type.subscriptionDays;
      if (days != null) {
        _expiresAt = DateTime.now().add(Duration(days: days));
      } else {
        _expiresAt = DateTime.now().add(const Duration(days: 7));
      }
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _slotsCtrl.dispose();
    _itemsCtrl.dispose();
    _mealsPerDayCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Camera'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final picked =
        await picker.pickImage(source: source, maxWidth: 1200, imageQuality: 85);
    if (picked != null) {
      setState(() {
        _imageFile = File(picked.path);
        _imageUrl = null;
      });
    }
  }

  /// Returns a persisted URL for the package image.
  /// In Firebase mode: uploads the selected file to Firebase Storage and
  ///   returns the download URL. Falls back to the existing URL if no new
  ///   file was picked.
  /// In mock mode: returns the local file path (sufficient for development).
  Future<String?> _resolveImageUrl(String ownerId) async {
    if (_imageFile == null) return _imageUrl; // no change
    if (useFirebase) {
      try {
        final ext = _imageFile!.path.split('.').last;
        final ref = FirebaseStorage.instance.ref(
          'packages/$ownerId/${DateTime.now().millisecondsSinceEpoch}.$ext',
        );
        await ref.putFile(_imageFile!);
        return await ref.getDownloadURL();
      } catch (_) {
        // Upload failed — keep existing URL rather than storing a broken path
        return _imageUrl;
      }
    } else {
      return _imageFile!.path; // mock: local path is fine
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);

    try {
      final ownerId = ref.read(authProvider).state.user!.id;

      // Look up the owner's restaurant — Firestore in production, MockData in dev
      String restaurantId;
      String restaurantName;
      if (useFirebase) {
        final snap = await FirebaseFirestore.instance
            .collection('restaurants')
            .where('ownerId', isEqualTo: ownerId)
            .limit(1)
            .get();
        if (snap.docs.isEmpty) {
          throw AppException(
              'No restaurant found for your account. '
              'Please contact support or create your restaurant first.');
        }
        restaurantId = snap.docs.first.id;
        restaurantName =
            snap.docs.first.data()['name'] as String? ?? 'My Restaurant';
      } else {
        final r = MockData.restaurants.firstWhere(
            (r) => r.ownerId == ownerId,
            orElse: () => MockData.restaurants.first);
        restaurantId = r.id;
        restaurantName = r.name;
      }

      final pkg = MealPackageModel(
        id: widget.existingPackage?.id ?? MockData.generateId(),
        restaurantId: restaurantId,
        restaurantName: restaurantName,
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        price: double.parse(_priceCtrl.text.trim()),
        totalSlots: int.parse(_slotsCtrl.text.trim()),
        remainingSlots: widget.existingPackage?.remainingSlots ??
            int.parse(_slotsCtrl.text.trim()),
        expiresAt: _expiresAt,
        includedItems: _itemsCtrl.text
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        isActive: true,
        discountPercent: _discountPercent,
        imageUrl: await _resolveImageUrl(ownerId),
        packageType: _packageType,
        mealsPerDay: _packageType.isSubscription ? _mealsPerDay : 1,
      );

      if (_isEditing) {
        await ref.read(ownerPackageProvider.notifier).update(pkg);
      } else {
        await ref.read(ownerPackageProvider.notifier).create(pkg);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text(_isEditing ? 'Package updated!' : 'Package created!'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString()),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Package' : 'New Package'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image picker
              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  height: 160,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: Colors.grey.shade300, width: 1.5),
                  ),
                  child: _imageFile != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.file(_imageFile!, fit: BoxFit.cover),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: GestureDetector(
                                  onTap: () => setState(() {
                                    _imageFile = null;
                                    _imageUrl = null;
                                  }),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle),
                                    child: const Icon(Icons.close,
                                        size: 16, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : _imageUrl != null
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(_imageUrl!,
                                  fit: BoxFit.cover,
                                  width: double.infinity),
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                    Icons.add_photo_alternate_outlined,
                                    size: 40,
                                    color: AppColors.textMuted),
                                const SizedBox(height: 8),
                                Text('Tap to add a photo',
                                    style: GoogleFonts.lato(
                                        color: AppColors.textMuted)),
                                const SizedBox(height: 4),
                                Text('Camera or Gallery',
                                    style: GoogleFonts.lato(
                                        fontSize: 11,
                                        color: AppColors.textMuted)),
                              ],
                            ),
                ),
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _titleCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Package Title *',
                  prefixIcon: Icon(Icons.restaurant_menu_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().length < 3) ? 'Enter a title' : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description *',
                  alignLabelWithHint: true,
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(bottom: 48),
                    child: Icon(Icons.description_outlined),
                  ),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter a description' : null,
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Price (RWF) *',
                        prefixIcon: Icon(Icons.payments_outlined),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Enter price';
                        if (double.tryParse(v.trim()) == null) {
                          return 'Invalid price';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _slotsCtrl,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: _packageType.isSubscription
                            ? 'Subscriber Slots *'
                            : 'Total Slots *',
                        prefixIcon: const Icon(Icons.people_outline),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Enter slots';
                        if (int.tryParse(v.trim()) == null ||
                            int.parse(v.trim()) < 1) {
                          return 'Invalid slots';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _itemsCtrl,
                decoration: const InputDecoration(
                  labelText: 'Included Items (comma-separated)',
                  hintText: 'Rice, Chicken, Salad, Drink',
                  prefixIcon: Icon(Icons.list_alt_outlined),
                ),
              ),

              // Package Type selector
              const SizedBox(height: 20),
              Text('Package Type', style: theme.textTheme.labelLarge),
              const SizedBox(height: 10),
              SegmentedButton<PackageType>(
                segments: PackageType.values
                    .map((t) => ButtonSegment<PackageType>(
                          value: t,
                          label: Text(t.label,
                              style: const TextStyle(fontSize: 12)),
                        ))
                    .toList(),
                selected: {_packageType},
                onSelectionChanged: (s) => _onPackageTypeChanged(s.first),
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor:
                      AppColors.primary.withValues(alpha: 0.15),
                  selectedForegroundColor: AppColors.primary,
                ),
              ),
              if (_packageType.isSubscription) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline,
                          size: 18, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Subscription: ${_packageType.label} plan — '
                          '${_packageType.subscriptionDays} days access. '
                          'Set how many meals subscribers can redeem per day below.',
                          style: GoogleFonts.lato(
                              fontSize: 12, color: AppColors.primary),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _mealsPerDayCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Meals per Day *',
                    hintText: '1',
                    prefixIcon: Icon(Icons.today_outlined),
                    helperText:
                        'How many meals each subscriber can redeem daily',
                  ),
                  onChanged: (v) {
                    final parsed = int.tryParse(v.trim());
                    if (parsed != null && parsed > 0) {
                      setState(() => _mealsPerDay = parsed);
                    }
                  },
                  validator: (v) {
                    if (!_packageType.isSubscription) return null;
                    if (v == null || v.trim().isEmpty) {
                      return 'Enter meals per day';
                    }
                    final n = int.tryParse(v.trim());
                    if (n == null || n < 1) return 'Must be at least 1';
                    return null;
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  'Subscriber slots: ${_slotsCtrl.text.isNotEmpty ? _slotsCtrl.text : "?"} people '
                  '× ${_packageType.subscriptionDays} days '
                  '× $_mealsPerDay meal(s)/day',
                  style: GoogleFonts.lato(
                      fontSize: 12, color: AppColors.textMuted),
                ),
              ],

              // Discount percent slider
              const SizedBox(height: 16),
              Text('Multi-meal Discount', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      value: _discountPercent.toDouble(),
                      min: 0,
                      max: 30,
                      divisions: 6,
                      activeColor: AppColors.primary,
                      label: '$_discountPercent%',
                      onChanged: (v) =>
                          setState(() => _discountPercent = v.toInt()),
                    ),
                  ),
                  Container(
                    width: 56,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _discountPercent > 0
                          ? AppColors.secondary.withValues(alpha: 0.15)
                          : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$_discountPercent%',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _discountPercent > 0
                            ? AppColors.warning
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              if (_discountPercent > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Customers buying 2+ meals save $_discountPercent%',
                    style: GoogleFonts.lato(
                        fontSize: 12, color: AppColors.success),
                  ),
                ),

              const SizedBox(height: 20),

              // Expiry date picker
              Text('Expiry Date', style: theme.textTheme.labelLarge),
              const SizedBox(height: 8),
              InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _expiresAt,
                    firstDate: DateTime.now(),
                    lastDate:
                        DateTime.now().add(const Duration(days: 365)),
                  );
                  if (picked != null) setState(() => _expiresAt = picked);
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined,
                          color: AppColors.primary),
                      const SizedBox(width: 12),
                      Text(
                        '${_expiresAt.day}/${_expiresAt.month}/${_expiresAt.year}',
                        style: theme.textTheme.bodyLarge,
                      ),
                      const Spacer(),
                      Text(
                        '${_expiresAt.difference(DateTime.now()).inDays} days from now',
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 32),
              PrimaryButton(
                label: _isEditing ? 'Save Changes' : 'Create Package',
                onPressed: _save,
                isLoading: _isLoading,
                icon: _isEditing
                    ? Icons.save_outlined
                    : Icons.add_circle_outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
