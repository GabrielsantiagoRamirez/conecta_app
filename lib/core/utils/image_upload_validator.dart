import 'dart:io';

class ImageUploadValidator {
  static const maxBytes = 5 * 1024 * 1024;
  static const maxVideoBytes = 25 * 1024 * 1024;
  static const allowedImageExtensions = {'.jpg', '.jpeg', '.png', '.webp'};
  static const allowedVideoExtensions = {'.mp4', '.mov', '.m4v', '.webm'};
  static const allowedExtensions = {
    ...allowedImageExtensions,
    ...allowedVideoExtensions,
  };

  static bool isVideo({String? path, String? fileName}) {
    final name = (fileName ?? path ?? '').toLowerCase();
    final ext = name.contains('.') ? '.${name.split('.').last}' : '';
    return allowedVideoExtensions.contains(ext);
  }

  static String? validate({
    required String path,
    String? fileName,
    bool allowVideo = false,
  }) {
    final file = File(path);
    if (!file.existsSync()) {
      return 'No se pudo leer el archivo seleccionado.';
    }
    final name = (fileName ?? path).toLowerCase();
    final ext = name.contains('.') ? '.${name.split('.').last}' : '';
    final video = allowedVideoExtensions.contains(ext);
    if (video && !allowVideo) {
      return 'Formato de imagen no permitido.';
    }
    final allowed = allowVideo ? allowedExtensions : allowedImageExtensions;
    if (!allowed.contains(ext)) {
      return video
          ? 'Formato de video no permitido.'
          : 'Formato de imagen no permitido.';
    }
    final size = file.lengthSync();
    final limit = video ? maxVideoBytes : maxBytes;
    if (size > limit) {
      return video
          ? 'El video supera el tamaño permitido.'
          : 'La imagen supera el tamaño permitido.';
    }
    return null;
  }
}
