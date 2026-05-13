import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';

/// Handles file uploads to Firebase Storage.
///
/// Paths:
///   business_documents/{userId}/{filename}  — owner KYC documents
///   package_images/{packageId}/{filename}   — meal package photos
///   restaurant_images/{restaurantId}/{filename} — restaurant banners
class FirebaseStorageService {
  static final _storage = FirebaseStorage.instance;

  static Future<String> uploadBusinessDocument(
      String userId, File file) async {
    final filename = file.path.split(Platform.pathSeparator).last;
    final ref =
        _storage.ref('business_documents/$userId/$filename');
    await ref.putFile(file);
    return ref.getDownloadURL();
  }

  static Future<String> uploadPackageImage(
      String packageId, File file) async {
    final filename = file.path.split(Platform.pathSeparator).last;
    final ref = _storage.ref('package_images/$packageId/$filename');
    await ref.putFile(file);
    return ref.getDownloadURL();
  }

  static Future<String> uploadRestaurantImage(
      String restaurantId, File file) async {
    final filename = file.path.split(Platform.pathSeparator).last;
    final ref =
        _storage.ref('restaurant_images/$restaurantId/$filename');
    await ref.putFile(file);
    return ref.getDownloadURL();
  }

  static Future<void> deleteFile(String downloadUrl) async {
    try {
      final ref = _storage.refFromURL(downloadUrl);
      await ref.delete();
    } catch (_) {
      // Ignore if file doesn't exist
    }
  }
}
