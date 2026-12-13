import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import '../domain/food_library.dart';

/// Results of an online food check.
enum OnlineResult { found, notFound, offline, badKey, limit, badPhoto }

String onlineProblem(OnlineResult r, {required String service}) => switch (r) {
  OnlineResult.offline => 'Couldn\'t reach $service. Check your internet and try again.',
  OnlineResult.badKey => '$service didn\'t accept the key. Check it in Settings > Online food checks.',
  OnlineResult.limit =>
    'The free limit for $service is used up for now. Try again later'
        '${service == 'USDA' ? ', or add your own free key in Settings > Online food checks.' : '.'}',
  OnlineResult.notFound => 'Nothing found.',
  OnlineResult.badPhoto => 'Couldn\'t prepare the photo safely, so nothing was sent. Try taking it again.',
  OnlineResult.found => '',
};

typedef OnlineFetch = Future<(int, String)> Function(
  String method,
  Uri uri, {
  Map<String, String> headers,
  String? body,
});

/// Plain HTTPS request used by the app's optional online features.
Future<(int, String)> httpFetch(String method, Uri uri, {Map<String, String> headers = const {}, String? body}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final req = await client.openUrl(method, uri);
    headers.forEach(req.headers.set);
    req.headers.set(HttpHeaders.userAgentHeader, 'AIExercise/1.0 (personal fitness app)');
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(body));
    }
    final res = await req.close().timeout(const Duration(seconds: 40));
    return (res.statusCode, await res.transform(utf8.decoder).join());
  } finally {
    client.close();
  }
}

/// Tests replace this.
@visibleForTesting
OnlineFetch onlineFetch = httpFetch;

// ---------------- USDA FoodData Central ----------------

/// Shared public key: a few searches an hour per phone. The person can add their own free key.
const usdaDemoKey = 'DEMO_KEY';

/// Searches USDA FoodData Central. Only the search words are sent. Values are per 100 g.
Future<(OnlineResult, List<LibraryFood>)> searchUsdaOnline(String query, {String key = ''}) async {
  final q = query.trim();
  if (q.isEmpty) return (OnlineResult.notFound, const <LibraryFood>[]);
  final uri = Uri.https('api.nal.usda.gov', '/fdc/v1/foods/search', {
    'api_key': key.trim().isEmpty ? usdaDemoKey : key.trim(),
    'query': q,
    'pageSize': '25',
    'dataType': 'Survey (FNDDS),Foundation,SR Legacy',
  });
  try {
    final (code, body) = await onlineFetch('GET', uri);
    if (code == 429) return (OnlineResult.limit, const <LibraryFood>[]);
    if (code == 401 || code == 403) return (OnlineResult.badKey, const <LibraryFood>[]);
    if (code != 200) return (OnlineResult.offline, const <LibraryFood>[]);
    final foods = foodsFromUsdaSearch(jsonDecode(body) as Map<String, dynamic>);
    return (foods.isEmpty ? OnlineResult.notFound : OnlineResult.found, foods);
  } on Exception {
    return (OnlineResult.offline, const <LibraryFood>[]);
  }
}

/// Reads a FoodData Central search response. Values per 100 g; a typical portion goes in [LibraryFood.altName].
List<LibraryFood> foodsFromUsdaSearch(Map<String, dynamic> json) {
  final out = <LibraryFood>[];
  for (final f in (json['foods'] as List? ?? const []).cast<Map<String, dynamic>>()) {
    final n = <int, double>{};
    for (final x in (f['foodNutrients'] as List? ?? const []).cast<Map<String, dynamic>>()) {
      final id = (x['nutrientId'] as num?)?.toInt();
      final v = (x['value'] as num?)?.toDouble();
      final unit = (x['unitName'] as String? ?? '').toUpperCase();
      if (id == null || v == null) continue;
      // Energy comes as 1008 (kcal); some foods list it as 2047/2048 (Atwater) instead.
      if ((id == 1008 || id == 2047 || id == 2048) && unit != 'KCAL') continue;
      n.putIfAbsent(id, () => v);
    }
    final kcal = n[1008] ?? n[2047] ?? n[2048];
    final name = (f['description'] as String? ?? '').trim();
    if (kcal == null || name.isEmpty) continue;
    final measures = (f['foodMeasures'] as List? ?? const []).cast<Map<String, dynamic>>().where((m) {
      final t = (m['disseminationText'] as String? ?? '').toLowerCase();
      return m['gramWeight'] is num && t.isNotEmpty && !t.contains('not specified');
    }).toList()..sort((a, b) => ((a['rank'] as num?) ?? 99).compareTo((b['rank'] as num?) ?? 99));
    final portion = measures.isEmpty
        ? ''
        : '${measures.first['disseminationText']} = ${(measures.first['gramWeight'] as num).round()} g';
    double r1(double? v) => ((v ?? 0) * 10).round() / 10;
    out.add(
      LibraryFood(
        _tidy(name),
        portion,
        '100 g',
        100,
        kcal.round(),
        r1(n[1003]),
        r1(n[1005]),
        r1(n[1004]),
        n[1079] == null ? null : r1(n[1079]),
        n[2000] == null ? null : r1(n[2000]),
        FoodSource.usdaOnline,
        micros: {
          for (final (key, id) in const [
            ('sodium', 1093),
            ('satFat', 1258),
            ('potassium', 1092),
            ('calcium', 1087),
            ('iron', 1089),
            ('magnesium', 1090),
            ('zinc', 1095),
            ('vitC', 1162),
            ('vitD', 1114),
            ('vitB12', 1178),
            ('folate', 1190),
            ('vitA', 1106),
          ])
            key: ?n[id],
        },
      ),
    );
  }
  return out;
}

String _tidy(String s) => s.length > 1 && s == s.toUpperCase() ? s[0] + s.substring(1).toLowerCase() : s;

// ---------------- Google Gemini (photo) ----------------

String? _geminiModel;

/// Picks a current Gemini "flash" model from the list the key can use, so the app doesn't break when Google retires
/// an old model name.
@visibleForTesting
String? pickGeminiModel(Map<String, dynamic> json) {
  final names = <String>[];
  for (final m in (json['models'] as List? ?? const []).cast<Map<String, dynamic>>()) {
    final name = m['name'] as String? ?? '';
    final methods = (m['supportedGenerationMethods'] as List? ?? const []).cast<String>();
    final lower = name.toLowerCase();
    if (!methods.contains('generateContent') || !lower.contains('flash')) continue;
    if (RegExp('lite|image|tts|audio|live|exp|thinking|learnlm|embedding|robotics|computer').hasMatch(lower)) {
      continue;
    }
    names.add(name);
  }
  if (names.isEmpty) return null;
  double version(String n) => double.tryParse(RegExp(r'(\d+(\.\d+)?)').firstMatch(n)?.group(1) ?? '') ?? 0;
  int stable(String n) => n.contains('preview') ? 0 : (n.endsWith('-latest') ? 1 : 2);
  names.sort((a, b) {
    final v = version(b).compareTo(version(a));
    if (v != 0) return v;
    final s = stable(b).compareTo(stable(a));
    return s != 0 ? s : a.length.compareTo(b.length);
  });
  return names.first;
}

const _geminiPrompt = '''
You estimate nutrition from a photo of food for a fitness diary.
List each separate food you can see (at most 4). For each, estimate the portion in grams and the nutrition for
that portion. Reply only with JSON in this shape:
{"foods":[{"name":"...","portion_g":0,"kcal":0,"protein_g":0,"carbs_g":0,"fat_g":0,"fibre_g":0,"sugar_g":0}]}
Use common English food names. If there is no food in the photo, reply {"foods":[]}.
''';

/// Shrinks the photo to at most 1024 px wide or high and re-encodes it, to send less data.
/// Hidden photo data (EXIF: GPS location, phone model, time) is removed. Returns null if the photo
/// can't be read, so the original (with its hidden data) is never sent.
Uint8List? shrinkPhotoForUpload(Uint8List photo) {
  final d = img.decodeImage(photo);
  if (d == null) return null;
  final up = img.bakeOrientation(d);
  final big = up.width > up.height ? up.width : up.height;
  final out = big > 1024
      ? img.copyResize(up, width: up.width >= up.height ? 1024 : null, height: up.height > up.width ? 1024 : null)
      : img.Image.from(up);
  out.exif = img.ExifData();
  return Uint8List.fromList(img.encodeJpg(out, quality: 85));
}

/// Countries where Google allows only paid Gemini keys in apps (EEA, Switzerland, UK), from the
/// Gemini API Additional Terms. Checked against the phone's region setting.
const geminiPaidOnlyRegions = {
  'AT', 'BE', 'BG', 'HR', 'CY', 'CZ', 'DK', 'EE', 'FI', 'FR', 'DE', 'GR', 'HU', 'IE', 'IT', 'LV', 'LT', 'LU', //
  'MT', 'NL', 'PL', 'PT', 'RO', 'SK', 'SI', 'ES', 'SE', 'IS', 'LI', 'NO', 'CH', 'GB',
};

/// Whether the free Gemini service may be used here. In the EEA, Switzerland and the UK only a key
/// with billing turned on (paid) is allowed.
bool geminiRegionAllowed(String? countryCode, {required bool paidKey}) =>
    paidKey || !geminiPaidOnlyRegions.contains((countryCode ?? '').toUpperCase());

/// Google's own wording, shown before anyone turns the photo option on.
const geminiFreeTierWarning =
    'Google\'s free plan: Google may use the photos you send to improve its products, and '
    '"human reviewers may read" them. Send only food, with no people, faces or papers in the picture.';

/// Sends the photo to Google Gemini with the person's own key and returns its estimate of each food.
/// Each result is one portion as Gemini judged it.
Future<(OnlineResult, List<LibraryFood>)> askGeminiAboutPhoto(Uint8List photo, {required String key}) async {
  final k = key.trim();
  if (k.isEmpty) return (OnlineResult.badKey, const <LibraryFood>[]);
  final headers = {'x-goog-api-key': k};
  try {
    if (_geminiModel == null) {
      final (code, body) = await onlineFetch(
        'GET',
        Uri.https('generativelanguage.googleapis.com', '/v1beta/models', {'pageSize': '200'}),
        headers: headers,
      );
      if (code == 400 || code == 401 || code == 403) return (OnlineResult.badKey, const <LibraryFood>[]);
      if (code == 429) return (OnlineResult.limit, const <LibraryFood>[]);
      if (code != 200) return (OnlineResult.offline, const <LibraryFood>[]);
      _geminiModel = pickGeminiModel(jsonDecode(body) as Map<String, dynamic>) ?? 'models/gemini-2.5-flash';
    }
    final small = await compute(shrinkPhotoForUpload, photo);
    if (small == null) return (OnlineResult.badPhoto, const <LibraryFood>[]);
    final request = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': _geminiPrompt},
            {
              'inline_data': {'mime_type': 'image/jpeg', 'data': base64Encode(small)},
            },
          ],
        },
      ],
      'generationConfig': {'responseMimeType': 'application/json', 'temperature': 0.2},
    });
    final (code, body) = await onlineFetch(
      'POST',
      Uri.https('generativelanguage.googleapis.com', '/v1beta/$_geminiModel:generateContent'),
      headers: headers,
      body: request,
    );
    if (code == 429) return (OnlineResult.limit, const <LibraryFood>[]);
    if (code == 400 && body.contains('API_KEY')) return (OnlineResult.badKey, const <LibraryFood>[]);
    if (code == 401 || code == 403) return (OnlineResult.badKey, const <LibraryFood>[]);
    if (code == 404) _geminiModel = null; // model retired: pick again next time
    if (code != 200) return (OnlineResult.offline, const <LibraryFood>[]);
    final foods = foodsFromGemini(jsonDecode(body) as Map<String, dynamic>);
    return (foods.isEmpty ? OnlineResult.notFound : OnlineResult.found, foods);
  } on Exception {
    return (OnlineResult.offline, const <LibraryFood>[]);
  }
}

/// Reads Gemini's generateContent response (JSON text inside the first candidate).
List<LibraryFood> foodsFromGemini(Map<String, dynamic> json) {
  try {
    final parts = (((json['candidates'] as List).first as Map)['content'] as Map)['parts'] as List;
    var text = parts.map((p) => (p as Map)['text'] ?? '').join().trim();
    text = text.replaceAll(RegExp(r'^```(json)?|```$'), '').trim();
    final data = jsonDecode(text);
    final list = (data is Map ? data['foods'] : data) as List? ?? const [];
    double n(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
    double r1(Object? v) => (n(v) * 10).round() / 10;
    return [
      for (final f in list.whereType<Map>().take(4))
        if ((f['name'] as String? ?? '').trim().isNotEmpty && n(f['kcal']) >= 0 && n(f['kcal']) < 5000)
          LibraryFood(
            (f['name'] as String).trim(),
            '',
            'portion in the photo (about ${n(f['portion_g']).round()} g)',
            n(f['portion_g']),
            n(f['kcal']).round(),
            r1(f['protein_g']),
            r1(f['carbs_g']),
            r1(f['fat_g']),
            r1(f['fibre_g']),
            r1(f['sugar_g']),
            FoodSource.gemini,
          ),
    ];
  } catch (_) {
    return const [];
  }
}
