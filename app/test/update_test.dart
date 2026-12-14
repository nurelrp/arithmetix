import 'package:arithmetix/update.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('version comparison', () {
    expect(isNewer('v1.2.2', '1.2.1'), isTrue);
    expect(isNewer('v1.10.0', '1.9.9'), isTrue);
    expect(isNewer('v2.0', '1.99.99'), isTrue);
    expect(isNewer('v1.2.1', '1.2.1'), isFalse);
    expect(isNewer('v1.2.0', '1.2.1'), isFalse);
    expect(isNewer('nonsense', '1.2.1'), isFalse);
  });
}
