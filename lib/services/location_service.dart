import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

enum LocationResultStatus {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
  pluginUnavailable,
  error,
}

class UserLocation {
  final double? latitude;
  final double? longitude;
  final String city;
  final String state;
  final String pincode;

  const UserLocation({
    this.latitude,
    this.longitude,
    required this.city,
    required this.state,
    this.pincode = '',
  });

  String get displayLabel {
    final parts = <String>[];
    if (city.isNotEmpty) parts.add(city);
    if (state.isNotEmpty) parts.add(state);
    if (parts.isNotEmpty) {
      return pincode.isNotEmpty ? '${parts.join(', ')} ($pincode)' : parts.join(', ');
    }
    if (pincode.isNotEmpty) return 'Pincode $pincode';
    if (latitude != null && longitude != null) {
      return '${latitude!.toStringAsFixed(3)}, ${longitude!.toStringAsFixed(3)}';
    }
    return 'Selected Location';
  }
}

class LocationFetchResult {
  final LocationResultStatus status;
  final UserLocation? location;
  final String? message;

  const LocationFetchResult({
    required this.status,
    this.location,
    this.message,
  });
}

class LocationService {
  static const _keyLat = 'user_loc_lat';
  static const _keyLng = 'user_loc_lng';
  static const _keyCity = 'user_loc_city';
  static const _keyState = 'user_loc_state';
  static const _keyPincode = 'user_loc_pincode';
  static const _keyPromptCompleted = 'user_loc_prompt_completed';

  static Future<bool> hasCompletedLocationSetup() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyPromptCompleted) ?? false;
  }

  static Future<UserLocation?> getSavedLocation() async {
    final prefs = await SharedPreferences.getInstance();
    final city = prefs.getString(_keyCity) ?? '';
    final state = prefs.getString(_keyState) ?? '';
    final pincode = prefs.getString(_keyPincode) ?? '';
    final lat = prefs.getDouble(_keyLat);
    final lng = prefs.getDouble(_keyLng);
    if (city.isEmpty && state.isEmpty && pincode.isEmpty && (lat == null || lng == null)) {
      return null;
    }
    return UserLocation(
      latitude: lat,
      longitude: lng,
      city: city,
      state: state,
      pincode: pincode,
    );
  }

  static Future<void> saveLocation(UserLocation loc) async {
    final prefs = await SharedPreferences.getInstance();
    if (loc.latitude != null) {
      await prefs.setDouble(_keyLat, loc.latitude!);
    } else {
      await prefs.remove(_keyLat);
    }
    if (loc.longitude != null) {
      await prefs.setDouble(_keyLng, loc.longitude!);
    } else {
      await prefs.remove(_keyLng);
    }
    await prefs.setString(_keyCity, loc.city);
    await prefs.setString(_keyState, loc.state);
    await prefs.setString(_keyPincode, loc.pincode);
    await prefs.setBool(_keyPromptCompleted, true);
  }

  /// Resolves a 6-digit Indian pincode first against backend `/api/locations`
  /// and then via the live India Post public pincode API (`api.postalpincode.in`).
  static Future<LocationFetchResult> resolvePincode(
    String rawPincode, {
    List<dynamic> backendLocations = const [],
  }) async {
    final pin = rawPincode.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      return const LocationFetchResult(
        status: LocationResultStatus.error,
        message: 'Please enter a valid 6-digit pincode.',
      );
    }

    // 1. Exact match in backend /api/locations first
    for (final loc in backendLocations) {
      if (loc is Map) {
        final dbPin = (loc['pin'] ?? '').toString().trim();
        if (dbPin == pin) {
          final userLoc = UserLocation(
            city: (loc['city'] ?? '').toString().trim(),
            state: (loc['state'] ?? '').toString().trim(),
            pincode: pin,
          );
          await saveLocation(userLoc);
          return LocationFetchResult(
            status: LocationResultStatus.granted,
            location: userLoc,
          );
        }
      }
    }

    // 2. Fallback to live India Post API
    try {
      final uri = Uri.parse('https://api.postalpincode.in/pincode/$pin');
      final res = await http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        if (body is List && body.isNotEmpty) {
          final first = body[0];
          if (first is Map &&
              first['Status'] == 'Success' &&
              first['PostOffice'] is List &&
              (first['PostOffice'] as List).isNotEmpty) {
            final po = (first['PostOffice'] as List).first as Map;
            final city = (po['Block'] ?? po['District'] ?? po['Name'] ?? '').toString().trim();
            final district = (po['District'] ?? '').toString().trim();
            final resolvedCity =
                (city.isEmpty || city.toLowerCase() == 'na') ? district : city;
            final state = (po['State'] ?? '').toString().trim();
            final userLoc = UserLocation(
              city: resolvedCity,
              state: state,
              pincode: pin,
            );
            await saveLocation(userLoc);
            return LocationFetchResult(
              status: LocationResultStatus.granted,
              location: userLoc,
            );
          }
        }
        return const LocationFetchResult(
          status: LocationResultStatus.error,
          message: 'Pincode not found. Please check and try again.',
        );
      }
    } catch (e) {
      debugPrint('Pincode lookup error: $e');
    }

    return const LocationFetchResult(
      status: LocationResultStatus.error,
      message: 'Could not verify pincode right now. Check your internet connection.',
    );
  }

  /// Requests location permission cleanly on Android, iOS, and Web, fetches real GPS
  /// coordinates, reverse-geocodes city/state, and saves the result locally.
  static Future<LocationFetchResult> requestPermissionAndGetLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationFetchResult(
          status: LocationResultStatus.serviceDisabled,
          message: 'Location (GPS) is turned off. Please turn on location or enter your pincode.',
        );
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return const LocationFetchResult(
          status: LocationResultStatus.denied,
          message: 'Location permission denied. You can enter your pincode instead.',
        );
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationFetchResult(
          status: LocationResultStatus.deniedForever,
          message: 'Location permission is blocked. Open Settings or enter your pincode below.',
        );
      }

      Position? position;
      try {
        position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 8),
          ),
        );
      } catch (_) {
        if (!kIsWeb) {
          position = await Geolocator.getLastKnownPosition();
        }
      }

      if (position == null) {
        final cached = await getSavedLocation();
        if (cached != null) {
          return LocationFetchResult(
            status: LocationResultStatus.granted,
            location: cached,
          );
        }
        return const LocationFetchResult(
          status: LocationResultStatus.error,
          message: 'Could not fetch GPS location right now. Please enter your pincode.',
        );
      }

      final geo = await _reverseGeocode(position.latitude, position.longitude);
      final userLoc = UserLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        city: geo['city'] ?? '',
        state: geo['state'] ?? '',
        pincode: geo['pincode'] ?? '',
      );
      await saveLocation(userLoc);

      return LocationFetchResult(
        status: LocationResultStatus.granted,
        location: userLoc,
      );
    } on MissingPluginException {
      return const LocationFetchResult(
        status: LocationResultStatus.pluginUnavailable,
        message: 'GPS plugin is not active in this build. Please fully restart the app or enter your pincode below.',
      );
    } catch (e) {
      debugPrint('LocationService error: $e');
      return const LocationFetchResult(
        status: LocationResultStatus.error,
        message: 'Unable to turn on GPS right now. Please enter your pincode below.',
      );
    }
  }

  /// Reverse-geocodes coordinates to real city, state & pincode using OpenStreetMap Nominatim.
  static Future<Map<String, String>> _reverseGeocode(double lat, double lng) async {
    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse?format=jsonv2&lat=$lat&lon=$lng&zoom=12&addressdetails=1',
      );
      final headers = kIsWeb
          ? const <String, String>{}
          : const <String, String>{'User-Agent': 'ResortHubApp/1.0'};
      final res = await http.get(uri, headers: headers).timeout(const Duration(seconds: 5));
      if (res.statusCode == 200) {
        final body = jsonDecode(res.body);
        if (body is Map && body['address'] is Map) {
          final addr = body['address'] as Map;
          final city = (addr['city'] ??
                  addr['town'] ??
                  addr['municipality'] ??
                  addr['village'] ??
                  addr['suburb'] ??
                  addr['county'] ??
                  addr['state_district'] ??
                  '')
              .toString()
              .trim();
          final state = (addr['state'] ?? addr['region'] ?? '').toString().trim();
          final pincode = (addr['postcode'] ?? '').toString().trim();
          return {'city': city, 'state': state, 'pincode': pincode};
        }
      }
    } catch (e) {
      debugPrint('Reverse geocode error: $e');
    }
    return {'city': '', 'state': '', 'pincode': ''};
  }

  /// Safely checks whether live GPS service is enabled and location permission is granted.
  static Future<bool> isLiveLocationActive() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) return false;
      final permission = await Geolocator.checkPermission();
      return permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openAppSettingsSafe() async {
    try {
      if (!kIsWeb) await Geolocator.openAppSettings();
    } catch (_) {}
  }

  static Future<void> openLocationSettingsSafe() async {
    try {
      if (!kIsWeb) await Geolocator.openLocationSettings();
    } catch (_) {}
  }

  static double distanceKm(double lat1, double lng1, double lat2, double lng2) {
    return Geolocator.distanceBetween(lat1, lng1, lat2, lng2) / 1000.0;
  }
}
