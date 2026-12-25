@Tags(['live'])
library;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:watch_app/core/debrid/all_debrid_client.dart';
import 'package:watch_app/core/debrid/premiumize_client.dart';

/// No account keys are available here, so the strongest honest check is that
/// both APIs answer a deliberate bad key with their *auth* error rather than a
/// 404: that proves base URL, path, and credential plumbing are right.
///
/// Run with `flutter test test/live --run-skipped`.
void main() {
  const bogus = '0000000000000000000000000000000000000000';

  test('AllDebrid answers a bad key with AUTH, not 404', () async {
    final res = await http.get(
      Uri.parse(
        '${AllDebridClient.kBase}/v4/user?agent=watch_app&apikey=$bogus',
      ),
    );
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    final error = body['error'];

    expect(body['status'], 'error');
    expect(error, isA<Map>());
    expect('${(error as Map)['code']}', contains('AUTH'));
  });

  test('Premiumize answers a bad key with status error', () async {
    final res = await http.get(
      Uri.parse('${PremiumizeClient.kBase}/account/info?apikey=$bogus'),
    );
    final body = jsonDecode(res.body) as Map<String, dynamic>;

    expect(body['status'], 'error');
    expect('${body['message'] ?? ''}', isNotEmpty);
  });

  test('both clients turn a bad key into validateToken() → false', () async {
    expect(await AllDebridClient().validateToken(bogus), isFalse);
    expect(await PremiumizeClient().validateToken(bogus), isFalse);
  });
}
