import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_service.dart';

/// Handles file uploads to Supabase Storage.
abstract final class StorageService {
  static const _perfumeBucket = 'perfume-images';
  static const _avatarBucket = 'avatars';
  static const _listCoverBucket = 'list-covers';

  static SupabaseStorageClient get _storage => SupabaseService.client.storage;

  /// Uploads a perfume image file to Supabase Storage and returns its public URL.
  static Future<String> uploadPerfumeImage({
    required File file,
    required String perfumeSlug,
  }) async {
    final ext = file.path.split('.').last.toLowerCase();
    final path = '$perfumeSlug.$ext';

    await _storage.from(_perfumeBucket).upload(
          path,
          file,
          fileOptions: FileOptions(
            upsert: true,
            contentType: _mimeType(ext),
          ),
        );

    return _storage.from(_perfumeBucket).getPublicUrl(path);
  }

  /// Uploads the current user's avatar and returns its public URL.
  /// Object path: '{user_id}/avatar.{ext}'.
  ///
  /// A cache-busting query string is appended so the new image
  /// shows immediately after re-upload.
  static Future<String> uploadAvatar({
    required File file,
    required String userId,
  }) async {
    final ext = file.path.split('.').last.toLowerCase();
    final path = '$userId/avatar.$ext';

    await _storage.from(_avatarBucket).upload(
          path,
          file,
          fileOptions: FileOptions(
            upsert: true,
            contentType: _mimeType(ext),
          ),
        );

    final base = _storage.from(_avatarBucket).getPublicUrl(path);
    return '$base?v=${DateTime.now().millisecondsSinceEpoch}';
  }

  /// Uploads a cover image for a user-owned list.
  /// Object path: '{user_id}/{list_id}.{ext}'.
  static Future<String> uploadListCover({
    required File file,
    required String userId,
    required String listId,
  }) async {
    final ext = file.path.split('.').last.toLowerCase();
    final path = '$userId/$listId.$ext';

    await _storage.from(_listCoverBucket).upload(
          path,
          file,
          fileOptions: FileOptions(
            upsert: true,
            contentType: _mimeType(ext),
          ),
        );

    final base = _storage.from(_listCoverBucket).getPublicUrl(path);
    return '$base?v=${DateTime.now().millisecondsSinceEpoch}';
  }

  static Future<void> deletePerfumeImage(String perfumeSlug, String ext) async {
    await _storage.from(_perfumeBucket).remove(['$perfumeSlug.$ext']);
  }

  static String _mimeType(String ext) {
    switch (ext) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }
}
