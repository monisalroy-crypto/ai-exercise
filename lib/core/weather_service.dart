import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/weather.dart';
import 'online_food.dart' show OnlineFetch, httpFetch;

/// Opt-in weather and air quality from Open-Meteo (free for non-commercial use, no key, CC BY 4.0).
/// Only a rounded location (about 11 km) is sent.
class WeatherService {
  /// Tests replace this.
  @visibleForTesting
  static OnlineFetch fetcher = httpFetch;

  static Future<Map<String, dynamic>?> _get(Uri uri) async {
    try {
      final (code, body) = await fetcher('GET', uri);
      if (code != 200) return null;
      final j = jsonDecode(body);
      return j is Map<String, dynamic> ? j : null;
    } catch (e) {
      debugPrint('Weather fetch failed: $e');
      return null;
    }
  }

  /// Today's weather and air, or null if both calls failed.
  static Future<WeatherToday?> fetch(WeatherPrefs p) async {
    if (!p.hasPlace) return null;
    final results = await Future.wait([_get(forecastUri(p.lat!, p.lon!)), _get(airUri(p.lat!, p.lon!))]);
    if (results.every((r) => r == null)) return null;
    return WeatherToday.fromOpenMeteo(fetched: DateTime.now(), place: p.place, forecast: results[0], air: results[1]);
  }

  /// A town or city name to a rounded location, or null if not found.
  static Future<(double, double, String)?> findPlace(String name) async {
    final j = await _get(geocodeUri(name.trim()));
    final r = (j?['results'] as List?)?.firstOrNull;
    if (r is! Map) return null;
    final lat = (r['latitude'] as num?)?.toDouble();
    final lon = (r['longitude'] as num?)?.toDouble();
    if (lat == null || lon == null) return null;
    final label = [r['name'], r['country']].whereType<String>().join(', ');
    return (roundCoord(lat), roundCoord(lon), label);
  }

  /// The phone's rough location, rounded, or a problem in plain words.
  static Future<((double, double)?, String?)> roughLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return (null, 'Location is switched off on this phone.');
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        return (null, 'No location permission. Type your town instead.');
      }
      final pos =
          await Geolocator.getLastKnownPosition() ??
          await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.low));
      return ((roundCoord(pos.latitude), roundCoord(pos.longitude)), null);
    } catch (e) {
      return (null, 'Couldn\'t get your location. Type your town instead.');
    }
  }
}
