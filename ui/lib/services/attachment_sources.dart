import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ui/services/storage_service.dart';

typedef AttachmentCopyProgress = ({int files, int bytes});

/// Camera, folders and cloud files for the chat composer.
class AttachmentSources {
  static const channel = MethodChannel('cn.com.omnimind.bot/attachment_source');
  static const _photoPendingKey = 'chat_attachment_photo_pending';

  /// These providers read from the phone, so the prompt can copy them later.
  static const _localAuthorities = {
    'media',
    'com.android.externalstorage.documents',
    'com.android.providers.downloads.documents',
    'com.android.providers.media.documents',
  };

  @visibleForTesting
  static ImagePicker imagePicker = ImagePicker();

  static bool needsImport(String source) {
    final uri = Uri.tryParse(source);
    return uri?.scheme == 'content' && !_localAuthorities.contains(uri!.host);
  }

  /// The flag tells a lost chat photo from an image that another page picked.
  static Future<XFile?> takePhoto() async {
    await StorageService.setBool(_photoPendingKey, true);
    try {
      return await imagePicker.pickImage(source: ImageSource.camera);
    } finally {
      await StorageService.remove(_photoPendingKey);
    }
  }

  /// Returns the photo when Android ended the app while the camera was open.
  static Future<XFile?> recoverPhoto() async {
    if (StorageService.getBool(_photoPendingKey) != true) return null;
    await StorageService.remove(_photoPendingKey);
    final lost = await imagePicker.retrieveLostData();
    if (lost.exception case final error?) throw error;
    return lost.files?.firstOrNull ?? lost.file;
  }

  static Future<Map<String, dynamic>?> pickFolder() =>
      channel.invokeMapMethod<String, dynamic>('pickFolder');

  static Future<List<Map<String, dynamic>>> importFiles(
    List<({String uri, String name})> files,
  ) async {
    final copied = await channel.invokeListMethod<Map>('importFiles', {
      'files': [
        for (final file in files) {'uri': file.uri, 'name': file.name},
      ],
    });
    return [for (final item in copied ?? const <Map>[]) Map.from(item)];
  }

  static Future<void> cancel() => channel.invokeMethod<void>('cancel');
}
