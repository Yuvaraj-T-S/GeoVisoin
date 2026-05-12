import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:image/image.dart' as img;

/// CameraService — manages camera lifecycle and frame capture.
class CameraService {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];

  CameraController? get controller => _controller;
  bool get isInitialized => _controller?.value.isInitialized ?? false;

  // ─── Initialise ──────────────────────────────────────────────────────────
  Future<void> init() async {
    _cameras = await availableCameras();
    if (_cameras.isEmpty) throw Exception('No cameras found');

    // Prefer front camera for face recognition
    final cam = _cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.front,
      orElse: () => _cameras.first,
    );

    _controller = CameraController(
      cam,
      ResolutionPreset.high,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.yuv420
          : ImageFormatGroup.bgra8888,
    );

    await _controller!.initialize();
  }

  // ─── Capture a single frame as base64 JPEG ───────────────────────────────
  Future<String?> captureBase64() async {
    if (_controller == null || !isInitialized) return null;
    try {
      final xfile = await _controller!.takePicture();
      final bytes = await xfile.readAsBytes();

      // Resize to 640×480 for reasonable payload size
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;

      final resized = img.copyResize(decoded, width: 640);
      final jpeg = img.encodeJpg(resized, quality: 85);

      return _bytesToBase64(Uint8List.fromList(jpeg));
    } catch (e) {
      return null;
    }
  }

  // ─── Convert CameraImage (YUV/BGRA) → base64 JPEG ───────────────────────
  static String? cameraImageToBase64(CameraImage cameraImage) {
    try {
      img.Image? imgFrame;

      if (cameraImage.format.group == ImageFormatGroup.yuv420) {
        imgFrame = _convertYUV420(cameraImage);
      } else if (cameraImage.format.group == ImageFormatGroup.bgra8888) {
        imgFrame = _convertBGRA8888(cameraImage);
      } else {
        return null;
      }

      // Resize and encode
      final resized = img.copyResize(imgFrame, width: 640);
      final jpeg = img.encodeJpg(resized, quality: 80);
      return _bytesToBase64(Uint8List.fromList(jpeg));
    } catch (_) {
      return null;
    }
  }

  static img.Image _convertYUV420(CameraImage image) {
    final width  = image.width;
    final height = image.height;
    final yPlane = image.planes[0].bytes;
    final uPlane = image.planes[1].bytes;
    final vPlane = image.planes[2].bytes;

    final uvRowStride = image.planes[1].bytesPerRow;
    final uvPixelStride = image.planes[1].bytesPerPixel!;

    final outImg = img.Image(width: width, height: height);

    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final yIdx = y * image.planes[0].bytesPerRow + x;
        final uvIdx = (y ~/ 2) * uvRowStride + (x ~/ 2) * uvPixelStride;

        final yv = yPlane[yIdx];
        final u  = uPlane[uvIdx] - 128;
        final v  = vPlane[uvIdx] - 128;

        final r = (yv + 1.370705 * v).clamp(0, 255).toInt();
        final g = (yv - 0.337633 * u - 0.698001 * v).clamp(0, 255).toInt();
        final b = (yv + 1.732446 * u).clamp(0, 255).toInt();

        outImg.setPixelRgb(x, y, r, g, b);
      }
    }

    return outImg;
  }

  static img.Image _convertBGRA8888(CameraImage image) {
    return img.Image.fromBytes(
      width: image.width,
      height: image.height,
      bytes: image.planes[0].bytes.buffer,
      order: img.ChannelOrder.bgra,
    );
  }

  static String _bytesToBase64(Uint8List bytes) {
    // Chunk-based base64 to avoid stack overflow on large buffers
    const chunkSize = 0x8000;
    final sb = StringBuffer();
    for (var i = 0; i < bytes.length; i += chunkSize) {
      final end = (i + chunkSize < bytes.length) ? i + chunkSize : bytes.length;
      sb.write(String.fromCharCodes(bytes.sublist(i, end)));
    }
    // ignore: deprecated_member_use
    return Uri.encodeFull(sb.toString()) == sb.toString()
        ? _base64Encode(bytes)
        : _base64Encode(bytes);
  }

  static String _base64Encode(Uint8List bytes) {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
    final result = StringBuffer();
    for (var i = 0; i < bytes.length; i += 3) {
      final b0 = bytes[i];
      final b1 = i + 1 < bytes.length ? bytes[i + 1] : 0;
      final b2 = i + 2 < bytes.length ? bytes[i + 2] : 0;
      result.write(chars[(b0 >> 2) & 0x3F]);
      result.write(chars[((b0 & 0x3) << 4) | ((b1 & 0xF0) >> 4)]);
      result.write(i + 1 < bytes.length ? chars[((b1 & 0xF) << 2) | ((b2 & 0xC0) >> 6)] : '=');
      result.write(i + 2 < bytes.length ? chars[b2 & 0x3F] : '=');
    }
    return result.toString();
  }

  // ─── Cleanup ─────────────────────────────────────────────────────────────
  Future<void> dispose() async {
    await _controller?.dispose();
    _controller = null;
  }
}
