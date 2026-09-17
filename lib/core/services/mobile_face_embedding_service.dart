import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import '../config/face_recognition_config.dart';

/// Production-ready service managing the MobileFaceNet TensorFlow Lite model lifecycle,
/// camera frame preprocessing, dynamic tensor resolution, and facial embedding generation.
class MobileFaceEmbeddingService {
  MobileFaceEmbeddingService._();
  static final MobileFaceEmbeddingService instance = MobileFaceEmbeddingService._();

  Interpreter? _interpreter;
  bool _isInitialized = false;
  bool _isModelAvailable = false;
  String? _initErrorMessage;

  List<int>? _inputShape;
  List<int>? _outputShape;
  int? _embeddingDimension;
  int _inputHeight = 112;
  int _inputWidth = 112;

  bool get isInitialized => _isInitialized;
  bool get isModelAvailable => _isModelAvailable;
  String? get initErrorMessage => _initErrorMessage;
  List<int>? get inputShape => _inputShape;
  List<int>? get outputShape => _outputShape;
  int? get embeddingDimension => _embeddingDimension;

  /// Loads the MobileFaceNet model once from assets.
  /// If the model file is not present, sets a clean error state without crashing.
  Future<bool> initialize({String modelPath = FaceRecognitionConfig.modelAssetPath}) async {
    if (_isInitialized && _interpreter != null) {
      return true;
    }

    try {
      debugPrint('[MobileFaceEmbeddingService] Loading model from $modelPath...');
      final options = InterpreterOptions()..threads = 2;

      _interpreter = await Interpreter.fromAsset(modelPath, options: options);

      // Read tensor shapes dynamically from the model
      final inTensor = _interpreter!.getInputTensor(0);
      final outTensor = _interpreter!.getOutputTensor(0);

      _inputShape = inTensor.shape;
      _outputShape = outTensor.shape;

      // Extract model dimensions (standard MobileFaceNet is [1, 112, 112, 3])
      if (_inputShape != null && _inputShape!.length == 4) {
        _inputHeight = _inputShape![1];
        _inputWidth = _inputShape![2];
      }

      // Read embedding dimension dynamically from output shape (e.g. 128 or 192)
      if (_outputShape != null && _outputShape!.isNotEmpty) {
        _embeddingDimension = _outputShape!.last;
      }

      _isInitialized = true;
      _isModelAvailable = true;
      _initErrorMessage = null;

      debugPrint(
        '[MobileFaceEmbeddingService] Model loaded successfully: input=$_inputShape (${_inputWidth}x$_inputHeight), output=$_outputShape, embeddingDim=$_embeddingDimension',
      );
      return true;
    } catch (e) {
      _isInitialized = true;
      _isModelAvailable = false;
      _initErrorMessage =
          'MobileFaceNet TFLite model ($modelPath) is not available. Please place a licensed MobileFaceNet .tflite model in assets/models/.';
      debugPrint('[MobileFaceEmbeddingService] Model load failed: $_initErrorMessage (Error: $e)');
      return false;
    }
  }

  /// Extracts a normalized MobileFaceNet embedding from a cropped, aligned face image.
  List<double> generateEmbeddingFromCroppedImage(img.Image faceImage) {
    if (!_isModelAvailable || _interpreter == null) {
      throw StateError(_initErrorMessage ?? 'MobileFaceNet model is not loaded.');
    }

    // 1. Resize image to model expected input size (e.g., 112x112)
    final resized = (_inputWidth == faceImage.width && _inputHeight == faceImage.height)
        ? faceImage
        : img.copyResize(faceImage, width: _inputWidth, height: _inputHeight);

    // 2. Prepare normalized Float32 input tensor [1, H, W, 3]
    // MobileFaceNet standard normalization: (x - 127.5) / 128.0 maps [0..255] to [-0.996..0.996]
    final input = List.generate(
      1,
      (_) => List.generate(
        _inputHeight,
        (y) => List.generate(
          _inputWidth,
          (x) {
            final pixel = resized.getPixel(x, y);
            return [
              (pixel.r.toDouble() - 127.5) / 128.0,
              (pixel.g.toDouble() - 127.5) / 128.0,
              (pixel.b.toDouble() - 127.5) / 128.0,
            ];
          },
        ),
      ),
    );

    // 3. Prepare output tensor buffer [1, embeddingDimension]
    final dim = _embeddingDimension ?? 128;
    final output = List.generate(1, (_) => List.filled(dim, 0.0));

    // 4. Run inference
    _interpreter!.run(input, output);

    // 5. Flatten and normalize
    final rawEmbedding = output.first.map((v) => v.toDouble()).toList();
    return l2Normalize(rawEmbedding);
  }

  /// Preprocesses CameraImage + ML Kit Face into a cropped, aligned face image
  /// and runs MobileFaceNet inference to extract the embedding.
  List<double> generateEmbeddingFromCameraImage({
    required CameraImage cameraImage,
    required Face face,
    required int sensorOrientation,
    required bool isFrontCamera,
  }) {
    if (!_isModelAvailable || _interpreter == null) {
      throw StateError(_initErrorMessage ?? 'MobileFaceNet model is not loaded.');
    }

    // 1. Convert CameraImage to img.Image
    final fullImage = _convertCameraImage(cameraImage);
    if (fullImage == null) {
      throw Exception(
        'Failed to convert camera image to RGB (format: ${cameraImage.format.group}, planes: ${cameraImage.planes.length}, ${cameraImage.width}x${cameraImage.height}).',
      );
    }

    // 2. Correct rotation based on camera sensor orientation
    img.Image orientedImage;
    if (sensorOrientation == 90) {
      orientedImage = img.copyRotate(fullImage, angle: 90);
    } else if (sensorOrientation == 270) {
      orientedImage = img.copyRotate(fullImage, angle: 270);
    } else if (sensorOrientation == 180) {
      orientedImage = img.copyRotate(fullImage, angle: 180);
    } else {
      orientedImage = fullImage;
    }

    // If front camera, mirror horizontally
    if (isFrontCamera) {
      orientedImage = img.flipHorizontal(orientedImage);
    }

    // 3. Crop face bounding box with 15% margin to preserve facial contour context
    final int imgWidth = orientedImage.width;
    final int imgHeight = orientedImage.height;

    final box = face.boundingBox;
    final marginX = (box.width * 0.15).round();
    final marginY = (box.height * 0.15).round();

    final int cropX = (box.left - marginX).round().clamp(0, imgWidth - 1);
    final int cropY = (box.top - marginY).round().clamp(0, imgHeight - 1);
    final int cropW = (box.width + 2 * marginX).round().clamp(1, imgWidth - cropX);
    final int cropH = (box.height + 2 * marginY).round().clamp(1, imgHeight - cropY);

    if (cropW < 20 || cropH < 20) {
      throw Exception('Face bounding box is too small to extract.');
    }

    final croppedFace = img.copyCrop(
      orientedImage,
      x: cropX,
      y: cropY,
      width: cropW,
      height: cropH,
    );

    // 4. Generate embedding from cropped face
    return generateEmbeddingFromCroppedImage(croppedFace);
  }

  /// Converts CameraImage (YUV420 3-plane, NV21 2-plane, BGRA8888 1-plane, or JPEG) to img.Image
  img.Image? _convertCameraImage(CameraImage image) {
    try {
      final int width = image.width;
      final int height = image.height;
      if (width <= 0 || height <= 0 || image.planes.isEmpty) {
        debugPrint(
          '[MobileFaceEmbeddingService] Invalid camera image: ${width}x$height, planes=${image.planes.length}',
        );
        return null;
      }

      // Case 1: 3 planes (Standard Android YUV420 / YUV_420_888)
      if (image.planes.length >= 3) {
        return _convertYUV420ThreePlanes(image);
      }

      // Case 2: 2 planes (Standard Android NV21 / NV12 semi-planar)
      if (image.planes.length == 2) {
        return _convertNV21TwoPlanes(image);
      }

      // Case 3: 1 plane (iOS BGRA, JPEG, or unified NV21 buffer)
      if (image.planes.length == 1) {
        return _convertSinglePlane(image);
      }

      debugPrint('[MobileFaceEmbeddingService] Unsupported plane count: ${image.planes.length}');
      return null;
    } catch (e, st) {
      debugPrint('[MobileFaceEmbeddingService] Error converting camera frame: $e\n$st');
      return null;
    }
  }

  /// Converts 2-plane semi-planar NV21 / NV12 camera frame to img.Image
  img.Image _convertNV21TwoPlanes(CameraImage image) {
    final int width = image.width;
    final int height = image.height;
    final img.Image rgbImage = img.Image(width: width, height: height);

    final Uint8List yPlane = image.planes[0].bytes;
    final Uint8List uvPlane = image.planes[1].bytes;

    final int yRowStride = image.planes[0].bytesPerRow;
    final int uvRowStride = image.planes[1].bytesPerRow;
    final int uvPixelStride = image.planes[1].bytesPerPixel ?? 2;

    for (int y = 0; y < height; y++) {
      final int yRowOffset = y * yRowStride;
      final int uvRowOffset = (y >> 1) * uvRowStride;

      for (int x = 0; x < width; x++) {
        final int yIndex = yRowOffset + x;
        final int uvIndex = uvRowOffset + (x >> 1) * uvPixelStride;

        if (yIndex >= yPlane.length || uvIndex + 1 >= uvPlane.length) {
          continue;
        }

        final int yp = yPlane[yIndex];
        // In NV21, Plane 1 is VU interleaved: uvPlane[uvIndex] is V (Cr), uvPlane[uvIndex + 1] is U (Cb)
        final int vp = uvPlane[uvIndex] - 128;
        final int up = uvPlane[uvIndex + 1] - 128;

        // Fast fixed-point BT.601 integer conversion
        int r = yp + ((1436 * vp) >> 10);
        int g = yp - ((352 * up + 731 * vp) >> 10);
        int b = yp + ((1815 * up) >> 10);

        r = r < 0 ? 0 : (r > 255 ? 255 : r);
        g = g < 0 ? 0 : (g > 255 ? 255 : g);
        b = b < 0 ? 0 : (b > 255 ? 255 : b);

        rgbImage.setPixelRgb(x, y, r, g, b);
      }
    }

    return rgbImage;
  }

  /// Converts 3-plane planar or semi-planar YUV420 camera frame to img.Image
  img.Image _convertYUV420ThreePlanes(CameraImage image) {
    final int width = image.width;
    final int height = image.height;
    final img.Image rgbImage = img.Image(width: width, height: height);

    final Uint8List yPlane = image.planes[0].bytes;
    final Uint8List uPlane = image.planes[1].bytes;
    final Uint8List vPlane = image.planes[2].bytes;

    final int yRowStride = image.planes[0].bytesPerRow;
    final int uRowStride = image.planes[1].bytesPerRow;
    final int vRowStride = image.planes[2].bytesPerRow;

    final int uPixelStride = image.planes[1].bytesPerPixel ?? 1;
    final int vPixelStride = image.planes[2].bytesPerPixel ?? 1;

    for (int y = 0; y < height; y++) {
      final int yRowOffset = y * yRowStride;
      final int uvRowIndex = y >> 1;
      final int uRowOffset = uvRowIndex * uRowStride;
      final int vRowOffset = uvRowIndex * vRowStride;

      for (int x = 0; x < width; x++) {
        final int yIndex = yRowOffset + x;
        final int uvColIndex = x >> 1;
        final int uIndex = uRowOffset + uvColIndex * uPixelStride;
        final int vIndex = vRowOffset + uvColIndex * vPixelStride;

        if (yIndex >= yPlane.length || uIndex >= uPlane.length || vIndex >= vPlane.length) {
          continue;
        }

        final int yp = yPlane[yIndex];
        final int up = uPlane[uIndex] - 128;
        final int vp = vPlane[vIndex] - 128;

        int r = yp + ((1436 * vp) >> 10);
        int g = yp - ((352 * up + 731 * vp) >> 10);
        int b = yp + ((1815 * up) >> 10);

        r = r < 0 ? 0 : (r > 255 ? 255 : r);
        g = g < 0 ? 0 : (g > 255 ? 255 : g);
        b = b < 0 ? 0 : (b > 255 ? 255 : b);

        rgbImage.setPixelRgb(x, y, r, g, b);
      }
    }

    return rgbImage;
  }

  /// Converts single-plane camera frame (iOS BGRA, JPEG, or unified NV21) to img.Image
  img.Image? _convertSinglePlane(CameraImage image) {
    final plane = image.planes[0];
    final bytes = plane.bytes;
    final int width = image.width;
    final int height = image.height;

    // 1. JPEG frame check (SOI marker 0xFF, 0xD8)
    if (bytes.length > 4 && bytes[0] == 0xFF && bytes[1] == 0xD8) {
      return img.decodeJpg(bytes);
    }

    // 2. BGRA8888 (iOS default: 4 bytes per pixel)
    if (image.format.group == ImageFormatGroup.bgra8888 ||
        bytes.length == width * height * 4) {
      return img.Image.fromBytes(
        width: width,
        height: height,
        bytes: bytes.buffer,
        order: img.ChannelOrder.bgra,
      );
    }

    // 3. Unified NV21 buffer (width * height * 1.5)
    final int expectedYuvSize = (width * height * 3) ~/ 2;
    if (bytes.length >= expectedYuvSize) {
      final img.Image rgbImage = img.Image(width: width, height: height);
      final int uvOffset = width * height;

      for (int y = 0; y < height; y++) {
        final int yRowOffset = y * width;
        final int uvRowOffset = uvOffset + (y >> 1) * width;

        for (int x = 0; x < width; x++) {
          final int yIndex = yRowOffset + x;
          final int uvIndex = uvRowOffset + (x & ~1);

          if (yIndex >= bytes.length || uvIndex + 1 >= bytes.length) continue;

          final int yp = bytes[yIndex];
          final int vp = bytes[uvIndex] - 128;
          final int up = bytes[uvIndex + 1] - 128;

          int r = yp + ((1436 * vp) >> 10);
          int g = yp - ((352 * up + 731 * vp) >> 10);
          int b = yp + ((1815 * up) >> 10);

          r = r < 0 ? 0 : (r > 255 ? 255 : r);
          g = g < 0 ? 0 : (g > 255 ? 255 : g);
          b = b < 0 ? 0 : (b > 255 ? 255 : b);

          rgbImage.setPixelRgb(x, y, r, g, b);
        }
      }
      return rgbImage;
    }

    // Fallback: try decoding via package:image general decoder
    return img.decodeImage(bytes);
  }

  /// L2 unit vector normalization
  static List<double> l2Normalize(List<double> vector) {
    if (vector.isEmpty) return [];
    double sumSquares = 0.0;
    for (final v in vector) {
      if (v.isNaN || v.isInfinite) return [];
      sumSquares += v * v;
    }
    final norm = math.sqrt(sumSquares);
    if (norm <= 0.0) return List<double>.filled(vector.length, 0.0);
    return vector.map((v) => v / norm).toList();
  }

  /// Validates embedding integrity: correct dimension, no NaN, no Inf.
  bool isValidEmbedding(List<double>? embedding) {
    if (embedding == null || embedding.isEmpty) return false;
    final expectedDim = _embeddingDimension;
    if (expectedDim != null && embedding.length != expectedDim) {
      return false;
    }
    for (final v in embedding) {
      if (v.isNaN || v.isInfinite) return false;
    }
    return true;
  }

  /// Dispose interpreter resource
  void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _isInitialized = false;
    _isModelAvailable = false;
  }
}
