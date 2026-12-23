import 'package:cg_net_mobile/pages/auth/set_username_password/set_username_password_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('usernameValidationErrorKey', () {
    test('allows spaces in usernames', () {
      expect(usernameValidationErrorKey('John Doe'), isNull);
    });

    test('requires a non-empty username', () {
      expect(
        usernameValidationErrorKey('   '),
        'set_credentials.username_required',
      );
    });

    test('allows a one-character username', () {
      expect(usernameValidationErrorKey('A'), isNull);
      expect(usernameValidationErrorKey('A B'), isNull);
    });

    test('rejects usernames longer than 30 characters', () {
      expect(
        usernameValidationErrorKey('a' * 31),
        'set_credentials.username_max',
      );
    });

    test('allows usernames up to 30 characters', () {
      expect(usernameValidationErrorKey('a' * 30), isNull);
    });

    test('rejects unsupported characters', () {
      expect(
        usernameValidationErrorKey('John-Doe'),
        'set_credentials.username_chars',
      );
      expect(
        usernameValidationErrorKey('မောင်@net'),
        'set_credentials.username_chars',
      );
    });
  });
}
