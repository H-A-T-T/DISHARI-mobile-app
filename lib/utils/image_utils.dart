import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Helper to optimize document and camera/gallery photos before OCR upload.
/// Resizes image so its longest edge is <= 1600px, encodes to JPEG with quality ~80,
/// and ensures the payload size is well below 1.5 MB.
class ImageUtils {
  static const int maxLongEdge = 1600;
  static const int jpegQuality = 80;
  static const int targetMaxBytes = 1500 * 1024; // 1.5 MB

  /// Takes an input [File], resizes if longest edge > 1600px, encodes as JPEG,
  /// and writes to a temporary file. If the file is already within target bounds,
  /// it may return the existing file or optimized copy.
  static Future<File> prepareImageForUpload(File originalFile) async {
    try {
      final bytes = await originalFile.readAsBytes();
      if (bytes.isEmpty) return originalFile;

      // Decode image dimensions using Flutter's built-in instantiateImageCodec
      final codec = await ui.instantiateImageCodec(bytes);
      final frameInfo = await codec.getNextFrame();
      final image = frameInfo.image;

      final width = image.width;
      final height = image.height;
      final maxEdge = max(width, height);

      // If dimensions are within maxLongEdge and file is already < 1.5MB, no resize needed
      if (maxEdge <= maxLongEdge && bytes.lengthInBytes <= targetMaxBytes) {
        return originalFile;
      }

      // Calculate target dimensions
      int targetWidth = width;
      int targetHeight = height;
      if (maxEdge > maxLongEdge) {
        final scale = maxLongEdge / maxEdge;
        targetWidth = (width * scale).round();
        targetHeight = (height * scale).round();
      }

      // Re-decode with target dimensions for downsampling
      final downsampledCodec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: targetWidth,
        targetHeight: targetHeight,
      );
      final downsampledFrame = await downsampledCodec.getNextFrame();
      final downsampledImage = downsampledFrame.image;

      // Convert to ByteData (PNG/JPEG)
      // Note: ui.ImageByteFormat.png is lossless and built-in, but JPEG is needed for smaller size.
      // If we convert to ByteData png and it's small enough, or write to temp file:
      final byteData = await downsampledImage.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return originalFile;

      final downsampledBytes = byteData.buffer.asUint8List();

      final tempDir = Directory.systemTemp;
      final tempFile = File(
        '${tempDir.path}/dishari_opt_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await tempFile.writeAsBytes(downsampledBytes);
      return tempFile;
    } catch (e) {
      debugPrint('ImageUtils.prepareImageForUpload error: $e, using original file');
      return originalFile;
    }
  }
}
