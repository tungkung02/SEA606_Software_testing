import 'package:flutter_test/flutter_test.dart';
import 'package:study_tracker/utils/app_utils.dart';

void main() {
  group('AppUtils.formatError', () {
    test('strips "Exception: " prefix', () {
      expect(
        AppUtils.formatError(Exception('something went wrong')),
        'something went wrong',
      );
    });

    test('returns string unchanged when prefix is absent', () {
      expect(AppUtils.formatError('plain error'), 'plain error');
    });
  });
}
