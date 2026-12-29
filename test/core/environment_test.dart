import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/environment.dart';

void main() {
  test('cloud sync defaults to the production VPS', () {
    expect(Environment.vpsSyncUrl, 'https://sync.zangetsu.online');
  });

  test('both clients point at the one shared project', () {
    expect(
      Environment.supabaseUrl,
      Environment.subscriptionUrl,
      reason: 'auth, party and the paywall are tenants of the same project',
    );
    expect(Environment.supabaseUrl, contains('supabase.co'));
  });

  test('no build ships the dead project', () {
    for (final url in [Environment.supabaseUrl, Environment.subscriptionUrl]) {
      expect(url, isNot(contains('eogwzrlfoercfwcfwlmv')));
    }
    expect(
      Environment.supabaseAnonKey,
      isNot(contains('eogwzrlfoercfwcfwlmv')),
      reason: 'the anon JWT carries the project ref in its claims',
    );
  });
}
