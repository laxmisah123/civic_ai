import 'dart:async';

import 'package:geolocator/geolocator.dart';

class LocationFailure implements Exception {
  const LocationFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class LocationService {
  Future<Position> getCurrentLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationFailure(
          'Turn on location services to tag this report.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const LocationFailure('Location permission was not granted.');
      }

      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
    } on LocationFailure {
      rethrow;
    } on LocationServiceDisabledException {
      throw const LocationFailure(
        'Turn on location services to tag this report.',
      );
    } on PermissionDefinitionsNotFoundException {
      throw const LocationFailure(
        'Location permission text is missing from this platform setup.',
      );
    } on PermissionRequestInProgressException {
      throw const LocationFailure(
        'A location permission request is already in progress.',
      );
    } on TimeoutException {
      throw const LocationFailure(
        'Could not get a GPS fix in time. Try again outdoors.',
      );
    }
  }
}
