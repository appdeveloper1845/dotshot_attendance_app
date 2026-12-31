import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Result data structure for office proximity validation
class LocationCheckResult {
  final bool isWithinOffice;
  final double distanceMeters;
  final double? latitude;
  final double? longitude;
  final bool isMocked;
  final String? errorMessage;

  const LocationCheckResult({
    required this.isWithinOffice,
    required this.distanceMeters,
    this.latitude,
    this.longitude,
    this.isMocked = false,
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
      isMocked: false,
    );
  }

  factory LocationCheckResult.failure({
    required String message,
    double distanceMeters = double.infinity,
    double? latitude,
    double? longitude,
    bool isMocked = false,
  }) {
    return LocationCheckResult(
      isWithinOffice: false,
      distanceMeters: distanceMeters,
      latitude: latitude,
      longitude: longitude,
      isMocked: isMocked,
      errorMessage: message,
    );
  }
}

/// Service managing GPS verification within office perimeter (50m threshold).
///
/// SECURITY NOTE:
/// Client-side geofence and `isMocked` checks provide defense-in-depth only.
/// Sophisticated location spoofing or modified APKs require server-side
/// location validation and Firebase App Check / Play Integrity attestation.
class LocationService {
  LocationService._();
  static final LocationService instance = LocationService._();

  // Configured Office Coordinates (recommended to move server-side)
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

  /// Pure evaluation helper (unit-testable without platform GPS channels).
  /// Rejects mock/spoofed positions and positions outside [maxOfficeDistanceMeters].
  static LocationCheckResult evaluatePosition({
    required double latitude,
    required double longitude,
    required bool isMocked,
    double? distanceOverrideMeters,
    double maxAllowedMeters = maxOfficeDistanceMeters,
  }) {
    if (isMocked) {
      return LocationCheckResult.failure(
        isMocked: true,
        message:
            'GPS Verification Failed: Mock or spoofed location detected. Please disable fake GPS apps and try again.',
      );
    }

    final double distance =
        distanceOverrideMeters ?? calculateDistanceToOffice(latitude, longitude);

    if (distance <= maxAllowedMeters) {
      return LocationCheckResult.success(
        distanceMeters: distance,
        latitude: latitude,
        longitude: longitude,
      );
    }

    return LocationCheckResult.failure(
      distanceMeters: distance,
      latitude: latitude,
      longitude: longitude,
      message:
          'GPS Verification Failed: You are ${distance.toStringAsFixed(1)} m away from the office. Must be within ${maxAllowedMeters.toInt()} m to proceed.',
    );
  }

  /// Request permissions and check if device is within 50m of office coordinates
  Future<LocationCheckResult> checkOfficeProximity() async {
    try {
      // 1. Check if location services are enabled
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return LocationCheckResult.failure(
          message:
              'Location services are disabled. Please turn on GPS/Location in device settings.',
        );
      }

      // 2. Check and request location permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return LocationCheckResult.failure(
            message:
                'Location permission was denied. Please allow location access to verify office presence.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return LocationCheckResult.failure(
          message:
              'Location permissions are permanently denied. Please enable them in app settings.',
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
        if (kDebugMode) {
          debugPrint(
            '[LocationService] High accuracy position failed; retrying medium accuracy.',
          );
        }
        position = await Geolocator.getLastKnownPosition();
        position ??= await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 10),
          ),
        );
      }

      final result = evaluatePosition(
        latitude: position.latitude,
        longitude: position.longitude,
        isMocked: position.isMocked,
      );

      if (kDebugMode) {
        debugPrint(
          '[LocationService] Proximity check complete: withinOffice=${result.isWithinOffice}, isMocked=${result.isMocked}, distance=${result.distanceMeters.toStringAsFixed(1)}m',
        );
      }

      return result;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[LocationService] Location verification error: $e');
      }
      return LocationCheckResult.failure(
        message: 'Could not obtain GPS location. Please try again.',
      );
    }
  }
}
