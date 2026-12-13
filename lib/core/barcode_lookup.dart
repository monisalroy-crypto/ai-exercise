import 'dart:convert';
import 'dart:io';

import '../domain/food_library.dart';

enum LookupResult { found, notFound, offline }

/// Looks a barcode up in Open Food Facts, a free open database. Only the
/// barcode number is sent; nothing about the person.
Future<(LookupResult, LibraryFood?)> lookUpBarcode(String code) async {
  if (!RegExp(r'^\d{6,14}$').hasMatch(code)) return (LookupResult.notFound, null);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final uri = Uri.https('world.openfoodfacts.org', '/api/v2/product/$code.json', {
      'fields': 'product_name,brands,nutriments,serving_quantity,serving_size,allergens_tags,traces_tags',
    });
    final req = await client.getUrl(uri);
    req.headers.set(HttpHeaders.userAgentHeader, 'AIExercise/1.0 (personal fitness app)');
    final res = await req.close().timeout(const Duration(seconds: 10));
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode == 404) return (LookupResult.notFound, null);
    if (res.statusCode != 200) return (LookupResult.offline, null);
    final food = foodFromOpenFoodFacts(jsonDecode(body) as Map<String, dynamic>);
    return food == null ? (LookupResult.notFound, null) : (LookupResult.found, food);
  } on Exception {
    return (LookupResult.offline, null);
  } finally {
    client.close();
  }
}
