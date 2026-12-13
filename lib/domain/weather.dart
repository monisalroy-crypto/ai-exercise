import 'conditions.dart';

/// Today's weather and air for one place, from Open-Meteo (CC BY 4.0).
class WeatherToday {
  const WeatherToday({
    required this.fetched,
    this.place = '',
    this.tempC,
    this.feelsMaxC,
    this.uvMax,
    this.usAqi,
    this.grassPollen,
    this.birchPollen,
  });

  final DateTime fetched;
  final String place;
  final double? tempC;

  /// Highest "feels like" temperature today.
  final double? feelsMaxC;
  final double? uvMax;
  final int? usAqi;

  /// Grains per cubic metre (Europe only, in season).
  final double? grassPollen;
  final double? birchPollen;

  Map<String, dynamic> toJson() => {
    'fetched': fetched.toIso8601String(),
    'place': place,
    'temp': tempC,
    'feelsMax': feelsMaxC,
    'uvMax': uvMax,
    'aqi': usAqi,
    'grass': grassPollen,
    'birch': birchPollen,
  };

  static WeatherToday? fromJson(Map<dynamic, dynamic>? j) {
    final f = DateTime.tryParse('${j?['fetched'] ?? ''}');
    if (j == null || f == null) return null;
    double? d(String k) => (j[k] as num?)?.toDouble();
    return WeatherToday(
      fetched: f,
      place: '${j['place'] ?? ''}',
      tempC: d('temp'),
      feelsMaxC: d('feelsMax'),
      uvMax: d('uvMax'),
      usAqi: (j['aqi'] as num?)?.round(),
      grassPollen: d('grass'),
      birchPollen: d('birch'),
    );
  }

  /// Reads Open-Meteo's forecast and air quality answers (either may be null if that call failed).
  static WeatherToday fromOpenMeteo({
    required DateTime fetched,
    required String place,
    Map<String, dynamic>? forecast,
    Map<String, dynamic>? air,
  }) {
    double? first(Map<String, dynamic>? m, String group, String k) {
      final g = m?[group];
      if (g is! Map) return null;
      final v = g[k];
      if (v is List) return (v.firstOrNull as num?)?.toDouble();
      return (v as num?)?.toDouble();
    }

    return WeatherToday(
      fetched: fetched,
      place: place,
      tempC: first(forecast, 'current', 'temperature_2m'),
      feelsMaxC: first(forecast, 'daily', 'apparent_temperature_max'),
      uvMax: first(forecast, 'daily', 'uv_index_max'),
      usAqi: first(air, 'current', 'us_aqi')?.round(),
      grassPollen: first(air, 'current', 'grass_pollen'),
      birchPollen: first(air, 'current', 'birch_pollen'),
    );
  }
}

/// Where to ask for the weather. Coordinates are rounded to about 10 km before they are saved or sent.
class WeatherPrefs {
  const WeatherPrefs({this.on = false, this.lat, this.lon, this.place = ''});
  final bool on;
  final double? lat;
  final double? lon;
  final String place;

  bool get hasPlace => lat != null && lon != null;

  Map<String, dynamic> toJson() => {'on': on, 'lat': lat, 'lon': lon, 'place': place};

  factory WeatherPrefs.fromJson(Map<dynamic, dynamic>? j) => WeatherPrefs(
    on: j?['on'] == true,
    lat: (j?['lat'] as num?)?.toDouble(),
    lon: (j?['lon'] as num?)?.toDouble(),
    place: '${j?['place'] ?? ''}',
  );
}

/// Rounds a coordinate to 1 decimal place (about 11 km), so no exact location is kept or sent.
double roundCoord(double v) => (v * 10).round() / 10;

/// Weather and air tips start at this age (like GPS distance).
const weatherMinAge = 13;

Uri forecastUri(double lat, double lon) => Uri.https('api.open-meteo.com', '/v1/forecast', {
  'latitude': '${roundCoord(lat)}',
  'longitude': '${roundCoord(lon)}',
  'current': 'temperature_2m',
  'daily': 'apparent_temperature_max,uv_index_max',
  'timezone': 'auto',
  'forecast_days': '1',
});

Uri airUri(double lat, double lon) => Uri.https('air-quality-api.open-meteo.com', '/v1/air-quality', {
  'latitude': '${roundCoord(lat)}',
  'longitude': '${roundCoord(lon)}',
  'current': 'us_aqi,grass_pollen,birch_pollen',
  'timezone': 'auto',
});

Uri geocodeUri(String name) =>
    Uri.https('geocoding-api.open-meteo.com', '/v1/search', {'name': name, 'count': '1', 'format': 'json'});

/// One tip about today's weather or air.
class WeatherTip {
  const WeatherTip(this.text, {this.serious = false, this.indoors = false});
  final String text;

  /// Shown with the warning colour and an icon.
  final bool serious;

  /// Suggests an indoor session.
  final bool indoors;
}

/// Conditions that make heat, smoke and dirty air riskier.
const _airSensitive = {'asthma', 'lung_condition', 'heart', 'high_bp'};

/// Tips for today. Heat: NHS advice to avoid the hottest part of the day (11am to 3pm). Air: US EPA AQI
/// categories (101 to 150 unhealthy for sensitive groups, 151 and above unhealthy for everyone). UV: WHO index
/// (6 and above is high).
List<WeatherTip> weatherTips(WeatherToday w, {required int age, required Set<String> conditionIds}) {
  final sensitive = age < 18 || age >= 65 || conditionIds.any(_airSensitive.contains);
  final out = <WeatherTip>[];
  final feels = w.feelsMaxC;
  if (feels != null && feels >= 32) {
    out.add(
      WeatherTip(
        'Hot today (feels like ${feels.round()}°C). Exercise early or late, or indoors, and avoid 11am to 3pm. '
        'Go lighter and drink water before, during and after. Stop if you feel dizzy, sick or confused.',
        serious: true,
        indoors: true,
      ),
    );
  } else if (feels != null && feels >= 27) {
    out.add(WeatherTip('Warm today (feels like ${feels.round()}°C). Drink more, find shade and go a bit easier.'));
  }
  final aqi = w.usAqi;
  if (aqi != null && aqi >= 151) {
    out.add(
      WeatherTip('Air quality is unhealthy today (index $aqi). Exercise indoors today.', serious: true, indoors: true),
    );
  } else if (aqi != null && aqi >= 101) {
    out.add(
      WeatherTip(
        sensitive
            ? 'Air quality is poor for people like you today (index $aqi). Choose an indoor session or an easy pace.'
            : 'Air quality is poor for sensitive people today (index $aqi). Take it easier if you train outside.',
        serious: sensitive,
        indoors: sensitive,
      ),
    );
  }
  final uv = w.uvMax;
  if (uv != null && uv >= 6) {
    out.add(WeatherTip('Strong sun (UV ${uv.round()}). Use sun cream, a hat and shade for outdoor exercise.'));
  }
  final pollen = [w.grassPollen ?? 0, w.birchPollen ?? 0].reduce((a, b) => a > b ? a : b);
  if (pollen >= 50 && conditionIds.contains('asthma')) {
    out.add(
      WeatherTip(
        'Lots of pollen in the air (${pollen.round()} grains per cubic metre). If pollen sets off your asthma, '
        'exercise indoors and keep your inhaler with you.',
        indoors: true,
      ),
    );
  }
  return out;
}

/// Labels for the conditions that change the advice, for the settings screen.
String airSensitiveLabel() => [for (final id in _airSensitive) conditionById(id)?.label].nonNulls.join(', ');
