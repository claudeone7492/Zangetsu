import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/update/update_service.dart';

void main() {
  test('uses the app name and credits the maintainer once', () {
    final notes = UpdateService.brandNotes(
      'Bossblingzs 2.3.16\n\n'
      '- Fix profile visibility\n\n'
      'Co-authored-by: openhands <openhands@all-hands.dev>',
    );

    expect(notes, startsWith('Zangetsu 2.3.16'));
    expect(notes, contains('Updated by Bossblingzs'));
    expect(notes, isNot(contains('Co-authored-by')));
    expect('Updated by Bossblingzs'.allMatches(notes), hasLength(1));
  });

  test('does not add a second credit when one is already present', () {
    final notes = UpdateService.brandNotes(
      'Zangetsu 2.3.17\n\nUpdated by Bossblingzs',
    );

    expect(notes, 'Zangetsu 2.3.17\n\nUpdated by Bossblingzs');
  });
}
