import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Image / file uploads via Cloudinary unsigned uploads.
///
/// Why Cloudinary instead of Firebase Storage?
/// Firebase Storage requires the project to "Get started" in the console which
/// is paid above the free tier and was blocked for our project. Cloudinary's
/// free tier (25 GB bandwidth / 25 k transformations per month) is more than
/// enough for a student app and only needs an unsigned upload preset — no
/// backend, no Firebase Storage rules.
///
/// ── SETUP ─────────────────────────────────────────────────────────────────
/// 1. Sign up at https://cloudinary.com (free)
/// 2. Settings → Upload → Add upload preset
///       Signing Mode: **Unsigned**
///       Name:        dineix_unsigned
/// 3. Replace the constants below with your own cloud name + preset name.
///
/// ── KEEP THE SAME PUBLIC API AS FirebaseStorageService ────────────────────
/// All call sites (`uploadRestaurantImage`, `uploadPackageImage`,
/// `uploadBusinessDocument`, `uploadDisputeProof`) keep the same signatures so
/// the rest of the codebase doesn't change.
class CloudinaryStorageService {
  // ── CONFIGURE ME ─────────────────────────────────────────────────────────
  /// Your Cloudinary cloud name (visible at the top of the dashboard).
  static const String _cloudName = 'dineix';

  /// The name of the unsigned upload preset created in step 2 above.
  static const String _uploadPreset = 'dineix_unsigned';
  // ─────────────────────────────────────────────────────────────────────────

  static Uri _uploadUri(String resourceType) => Uri.parse(
      'https://api.cloudinary.com/v1_1/$_cloudName/$resourceType/upload');

  static Future<String> uploadBusinessDocument(
      String userId, File file) async {
    final isPdf = file.path.toLowerCase().endsWith('.pdf');
    return _upload(
      file,
      folder: 'business_documents/$userId',
      resourceType: isPdf ? 'raw' : 'image',
    );
  }

  static Future<String> uploadPackageImage(
      String packageId, File file) async {
    return _upload(file, folder: 'package_images/$packageId');
  }

  static Future<String> uploadRestaurantImage(
      String restaurantId, File file) async {
    return _upload(file, folder: 'restaurant_images/$restaurantId');
  }

  static Future<String> uploadDisputeProof(
      String customerId, String disputeId, File file) async {
    return _upload(file, folder: 'dispute_proofs/$customerId/$disputeId');
  }

  /// Cloudinary supports deletion only via signed admin API, so for unsigned
  /// uploads we leave the old file in place. New uploads simply replace it on
  /// the document. Cloudinary cleans up unused assets in its free tier on a
  /// rolling basis — fine for a student project.
  static Future<void> deleteFile(String _) async {}

  // ── Internal ──────────────────────────────────────────────────────────────

  static Future<String> _upload(
    File file, {
    required String folder,
    String resourceType = 'image',
  }) async {
    if (_cloudName == 'YOUR_CLOUD_NAME' || _cloudName.isEmpty) {
      throw Exception(
          'Cloudinary not configured. Set _cloudName in cloudinary_storage_service.dart.');
    }

    final request = http.MultipartRequest('POST', _uploadUri(resourceType))
      ..fields['upload_preset'] = _uploadPreset
      ..fields['folder'] = folder
      ..files.add(await http.MultipartFile.fromPath('file', file.path));

    try {
      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);

      if (response.statusCode != 200) {
        throw Exception(_friendly(response));
      }

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final url = body['secure_url'] as String?;
      if (url == null || url.isEmpty) {
        throw Exception('Cloudinary returned no URL.');
      }
      return url;
    } on SocketException {
      throw Exception('No internet connection. Try again.');
    } catch (e) {
      if (e is Exception) rethrow;
      throw Exception('Upload failed: $e');
    }
  }

  static String _friendly(http.Response r) {
    try {
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      final msg = body['error']?['message'] as String? ?? r.reasonPhrase ?? '';
      if (msg.contains('Upload preset not found')) {
        return 'Cloudinary upload preset "$_uploadPreset" not found. '
            'Create it in Settings → Upload → Add upload preset (Signing Mode: Unsigned).';
      }
      if (msg.contains('Invalid cloud_name') ||
          msg.contains('cloud name')) {
        return 'Cloudinary cloud name "$_cloudName" is wrong. '
            'Check the value at the top of your Cloudinary dashboard.';
      }
      return 'Upload failed (${r.statusCode}): $msg';
    } catch (_) {
      debugPrint('[Cloudinary] raw error body: ${r.body}');
      return 'Upload failed (${r.statusCode}).';
    }
  }
}
