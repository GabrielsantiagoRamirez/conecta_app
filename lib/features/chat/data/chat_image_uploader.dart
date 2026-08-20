import '../../../../core/di/service_locator.dart';
import '../../../../core/firebase/firebase_storage_service.dart';
import '../../../../core/utils/image_upload_validator.dart';

class ChatImageUploader {
  const ChatImageUploader();

  Future<({String mediaUrl, String storagePath, String? mediaType})?>
  uploadForConversation({
    required String conversationId,
    required String localPath,
    String? fileName,
    String? userId,
  }) async {
    final storage = getIt<FirebaseStorageService>();
    if (!storage.isAvailable) return null;

    final video = ImageUploadValidator.isVideo(
      path: localPath,
      fileName: fileName,
    );
    final extension = ((fileName ?? localPath).split('.').last).toLowerCase();
    final path = video
        ? storage.chatMediaPath(conversationId, extension: extension)
        : storage.chatImagePath(conversationId);
    final upload = await storage.uploadFile(
      storagePath: path,
      localPath: localPath,
      contentType: video ? _videoContentType(extension) : 'image/jpeg',
    );
    if (upload == null) return null;
    return (
      mediaUrl: upload.downloadUrl,
      storagePath: upload.storagePath,
      mediaType: upload.contentType ?? (video ? 'video/mp4' : 'image/jpeg'),
    );
  }

  String _videoContentType(String extension) => switch (extension) {
    'mov' => 'video/quicktime',
    'webm' => 'video/webm',
    'm4v' => 'video/x-m4v',
    _ => 'video/mp4',
  };
}
