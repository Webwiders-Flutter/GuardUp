import 'dart:ui' as ui;

import 'package:image_picker/image_picker.dart' show XFile;

/// The one shape every advertisement banner is uploaded and shown in.
final class BannerSpec {
  BannerSpec._();

  static const double aspectRatio = 16 / 9;
  static const int minWidth = 1280;
  static const int minHeight = 720;

  /// Larger pictures are scaled down to this.
  static const int maxWidth = 1920;

  /// The banner shows the description on [descriptionLines] lines, which this
  /// many characters fill.
  static const int descriptionMaxLength = 150;
  static const int descriptionLines = 3;

  /// Allows for the pixel or two a crop rounds away.
  static const double _tolerance = 0.02;

  static bool fits(int width, int height) =>
      width >= minWidth &&
      height >= minHeight &&
      (width / height - aspectRatio).abs() <= _tolerance;

  /// Whether [file] is an image of an accepted size.
  static Future<bool> accepts(XFile file) async {
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(
        await file.readAsBytes(),
      );
      final image = await ui.ImageDescriptor.encoded(buffer);
      final result = fits(image.width, image.height);
      image.dispose();
      buffer.dispose();
      return result;
    } on Exception {
      return false;
    }
  }
}
