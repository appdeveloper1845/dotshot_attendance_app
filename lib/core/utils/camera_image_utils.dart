import 'package:camera/camera.dart';
import 'package:flutter/services.dart';

class Yuv420PlaneData {
  final Uint8List bytes;
  final int bytesPerRow;
  final int? bytesPerPixel;

  const Yuv420PlaneData({
    required this.bytes,
    required this.bytesPerRow,
    required this.bytesPerPixel,
  });
}

class CameraImageUtils {
  static int rotationDegrees({
    required CameraDescription camera,
    required DeviceOrientation deviceOrientation,
  }) {
    final deviceRotation = switch (deviceOrientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };

    if (camera.lensDirection == CameraLensDirection.front) {
      return (camera.sensorOrientation + deviceRotation) % 360;
    }

    return (camera.sensorOrientation - deviceRotation + 360) % 360;
  }

  static Uint8List yuv420ToNv21({
    required int width,
    required int height,
    required Yuv420PlaneData yPlane,
    required Yuv420PlaneData uPlane,
    required Yuv420PlaneData vPlane,
  }) {
    if (width <= 0 || height <= 0 || width.isOdd || height.isOdd) {
      throw ArgumentError(
        'NV21 requires positive even dimensions: ${width}x$height.',
      );
    }

    _validatePlane(yPlane, 'Y');
    _validatePlane(uPlane, 'U');
    _validatePlane(vPlane, 'V');

    final ySize = width * height;
    final nv21 = Uint8List(ySize + ySize ~/ 2);
    final yPixelStride = yPlane.bytesPerPixel ?? 1;
    final uPixelStride = uPlane.bytesPerPixel ?? 1;
    final vPixelStride = vPlane.bytesPerPixel ?? 1;
    var outputIndex = 0;

    for (var row = 0; row < height; row++) {
      final rowOffset = row * yPlane.bytesPerRow;
      for (var col = 0; col < width; col++) {
        nv21[outputIndex++] = _readPlaneByte(
          yPlane,
          rowOffset + col * yPixelStride,
          'Y',
        );
      }
    }

    for (var row = 0; row < height ~/ 2; row++) {
      final uRowOffset = row * uPlane.bytesPerRow;
      final vRowOffset = row * vPlane.bytesPerRow;
      for (var col = 0; col < width ~/ 2; col++) {
        nv21[outputIndex++] = _readPlaneByte(
          vPlane,
          vRowOffset + col * vPixelStride,
          'V',
        );
        nv21[outputIndex++] = _readPlaneByte(
          uPlane,
          uRowOffset + col * uPixelStride,
          'U',
        );
      }
    }

    return nv21;
  }

  static void _validatePlane(Yuv420PlaneData plane, String name) {
    final pixelStride = plane.bytesPerPixel ?? 1;
    if (plane.bytesPerRow <= 0 || pixelStride <= 0) {
      throw ArgumentError(
        '$name plane has invalid strides: '
        'bytesPerRow=${plane.bytesPerRow}, bytesPerPixel=$pixelStride.',
      );
    }
  }

  static int _readPlaneByte(Yuv420PlaneData plane, int index, String name) {
    if (index < 0 || index >= plane.bytes.length) {
      throw StateError(
        '$name plane is truncated: byte index $index exceeds '
        'buffer length ${plane.bytes.length}.',
      );
    }
    return plane.bytes[index];
  }
}
