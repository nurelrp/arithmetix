import 'package:arithmetix/cloud.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('email link: plain addresses are ignored, broken links explain themselves', () async {
    expect(await sessionFromLink(''), isNull);
    expect(await sessionFromLink('/'), isNull);
    expect(await sessionFromLink('error=access_denied&error_code=otp_expired&error_description=Email+link+is+invalid+or+has+expired'), contains('устарела'));
    expect(await sessionFromLink('error=server_error'), contains('не сработала'));
  });
}
