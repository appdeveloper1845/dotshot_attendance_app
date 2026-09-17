import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Result data structure for office proximity validation
class LocationCheckResult {
  final bool isWithinOffice;
  final double distanceMeters;
  final double? latitude;
  final double? longitude;
  final String? errorMessage;

  const LocationCheckResult({
    required this.isWithinOffice,
    required this.distanceMeters,
    this.latitude,
    this.longitude,
    this.errorMessage,
  });

  factory LocationCheckResult.success({
    required double distanceMeters,
    required double latitude,
    required double longitude,
  }) {
    return LocationCheckResult(
      isWithinOffice: true,
      distanceMeters: distanceMeters,
      latitude: latitude,
      longitude: longitude,
    );
  }

  factory LocationCheckResult.failure({
    required String message,
    double distanceMeters = double.infinity,
    double? latitude,
    double? longitude,
  }) {
    return LocationCheckResult(
      isWithinOffice: false,
      distanceMeters: distanceMeters,
      latitude: latitude,
      longitude: longitude,
      errorMessage: message,
    );
  }
}

/// Service managing GPS verification within office perimeter (50m threshold)
class LocationService {
  LocationService._();
  static final LocationService instance = LocationService._();

  // Configured Office Coordinates
  static const double officeLatitude = 22.7144855;
  static const double officeLongitude = 75.9123616;

  // Maximum allowed radius from office in meters
  static const double maxOfficeDistanceMeters = 50.0;

  /// Calculate distance between current coordinates and office in meters
  static double calculateDistanceToOffice(double latitude, double longitude) {
    return Geolocator.distanceBetween(
      latitude,
      longitude,
      officeLatitude,
      officeLongitude,
    );
  }

  /// Request permissions and check if device is within 50m of office coordinates
  Future<LocationCheckResult> checkOfficeProximity() async {
    try {
      // 1. Check if location services are enabled
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return LocationCheckResult.failure(
          message: 'Location services are disabled. Please turn on GPS/Location in device settings.',
        );
      }

      // 2. Check and request location permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return LocationCheckResult.failure(
            message: 'Location permission was denied. Please allow location access to verify office presence.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return LocationCheckResult.failure(
          message: 'Location permissions are permanently denied. Please enable them in app settings.',
        );
      }

      // 3. Obtain current position with high accuracy
      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 15),
          ),
        );
      } catch (e) {
        debugPrint('High accuracy position timed out or failed: $e. Retrying with medium accuracy...');
        position = await Geolocator.getLastKnownPosition();
        position ??= await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 10),
          ),
        );
      }

      final double distance = calculateDistanceToOffice(
        position.latitude,
        position.longitude,
      );

      debugPrint(
        'GPS check: lat=${position.latitude}, lon=${position.longitude}, distance=${distance.toStringAsFixed(1)}m',
      );

      // 4. Verify distance against 50m perimeter
      if (distance <= maxOfficeDistanceMeters) {
        return LocationCheckResult.success(
          distanceMeters: distance,
          latitude:
          position.latitude,
          longitude: position.longitude,
        );
      } else {
        return LocationCheckResult.failure(
          distanceMeters: distance,
          latitude: position.latitude,
          longitude: position.longitude,
          message:
              'GPS Verification Failed: You are ${distance.toStringAsFixed(1)} m away from the office. Must be within ${maxOfficeDistanceMeters.toInt()} m to proceed.',
        );
      }
    } catch (e) {
      debugPrint('Location verification error: $e');
      return LocationCheckResult.failure(
        message: 'Could not obtain GPS location: $e',
      );
    }
  }
}
