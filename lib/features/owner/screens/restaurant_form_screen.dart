import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/services/cloudinary_storage_service.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../models/restaurant_model.dart';
import '../../user/providers/restaurant_provider.dart';

class RestaurantFormScreen extends ConsumerStatefulWidget {
  final RestaurantModel? existing;
  const RestaurantFormScreen({super.key, this.existing});

  @override
  ConsumerState<RestaurantFormScreen> createState() =>
      _RestaurantFormScreenState();
}

class _RestaurantFormScreenState extends ConsumerState<RestaurantFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _cuisineCtrl;
  late final TextEditingController _addressCtrl;
  bool _isLoading = false;
  File? _imageFile;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _cuisineCtrl = TextEditingController(
        text: (e?.cuisine == 'Various' ? '' : e?.cuisine) ?? '');
    _addressCtrl = TextEditingController(text: e?.address ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _cuisineCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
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
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1200,
      imageQuality: 85,
    );
    if (picked != null) setState(() => _imageFile = File(picked.path));
  }

  Future<String?> _uploadImage(String restaurantId) async {
    if (_imageFile == null) return null;
    return CloudinaryStorageService.uploadRestaurantImage(restaurantId, _imageFile!);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isLoading = true);
    try {
      final ownerId = ref.read(authProvider).user!.id;
      final cuisine = _cuisineCtrl.text.trim().isEmpty
          ? 'Various'
          : _cuisineCtrl.text.trim();

      if (_isEdit) {
        final restaurantId = widget.existing!.id;
        final imageUrl = await _uploadImage(restaurantId);
        final updated = widget.existing!.copyWith(
          name: _nameCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          cuisine: cuisine,
          address: _addressCtrl.text.trim(),
          imageUrl: imageUrl ?? widget.existing!.imageUrl,
        );
        await ref.read(ownerRestaurantProvider.notifier).updateInfo(updated);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Restaurant updated!'),
              backgroundColor: AppColors.success,
              behavior: SnackBarBehavior.floating,
            ),
          );
          context.pop();
        }
      } else {
        // 1. Create the restaurant doc first (no image yet) so the storage
        //    rule check `firestore.get(/restaurants/{id}).ownerId` succeeds
        //    when we upload below.
        final restaurantId =
            FirebaseFirestore.instance.collection('restaurants').doc().id;
        final restaurant = RestaurantModel(
          id: restaurantId,
          ownerId: ownerId,
          name: _nameCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          cuisine: cuisine,
          address: _addressCtrl.text.trim(),
          isActive: false,
        );
        await ref.read(ownerRestaurantProvider.notifier).create(restaurant);

        // 2. Upload the image (if any) and patch the doc with the URL.
        if (_imageFile != null) {
          try {
            final imageUrl = await _uploadImage(restaurantId);
            if (imageUrl != null) {
              final withImage = restaurant.copyWith(imageUrl: imageUrl);
              await ref
                  .read(ownerRestaurantProvider.notifier)
                  .updateInfo(withImage);
            }
          } catch (e) {
            // Restaurant exists; only the image failed. Tell the user but
            // don't undo the create.
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Restaurant created, but image upload failed: $e'),
                  backgroundColor: AppColors.warning,
                  behavior: SnackBarBehavior.floating,
                  duration: const Duration(seconds: 6),
                ),
              );
            }
          }
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Restaurant created! You can now add meal packages.'),
              backgroundColor: AppColors.success,
              behavior: SnackBarBehavior.floating,
            ),
          );
          context.pop();
        }
      }
    } catch (e) {
      if (mounted) {
        String msg = e.toString();
        if (msg.startsWith('Exception: ')) msg = msg.substring(11);
        if (msg.contains('permission-denied') || msg.contains('PERMISSION_DENIED')) {
          msg = 'You don\'t have permission to save this restaurant.';
        } else if (msg.contains('network') || msg.contains('unavailable')) {
          msg = 'Network error. Check your connection and try again.';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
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
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Restaurant' : 'Set Up Restaurant'),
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
              // Header
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.storefront, color: AppColors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _isEdit
                            ? 'Update your restaurant profile details.'
                            : 'Your restaurant profile is shown to customers browsing meal packages.',
                        style: const TextStyle(fontSize: 13, color: AppColors.primary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Image picker
              GestureDetector(
                onTap: _pickImage,
                child: Container(
                  height: 140,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300, width: 1.5),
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
                                  onTap: () => setState(() => _imageFile = null),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: const BoxDecoration(
                                      color: Colors.black54,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.close,
                                        size: 16, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.add_photo_alternate_outlined,
                                size: 36, color: AppColors.textMuted),
                            const SizedBox(height: 8),
                            Text('Add restaurant photo (optional)',
                                style: TextStyle(
                                    color: AppColors.textMuted, fontSize: 13)),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 20),

              TextFormField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Restaurant Name *',
                  prefixIcon: Icon(Icons.storefront_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().length < 2) ? 'Enter a name' : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'Tell customers what makes your restaurant special',
                  alignLabelWithHint: true,
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(bottom: 48),
                    child: Icon(Icons.description_outlined),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _cuisineCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Food Type / Cuisine',
                  hintText: 'e.g. Rwandan, Italian, Fast Food',
                  prefixIcon: Icon(Icons.restaurant_menu_outlined),
                ),
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _addressCtrl,
                decoration: const InputDecoration(
                  labelText: 'Address *',
                  hintText: 'e.g. KG 5 Ave, Kigali',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Enter an address' : null,
              ),
              const SizedBox(height: 32),

              PrimaryButton(
                label: _isEdit ? 'Save Changes' : 'Create Restaurant',
                onPressed: _save,
                isLoading: _isLoading,
                icon: Icons.check_circle_outline,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
