// The Flutter app carries the same version as the web app (js/version.js), as the release rules ask.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pubspec version matches js/version.js', () {
    final web = RegExp(r"'(\d+)\.(\d+)\.(\d+)'").firstMatch(File('../js/version.js').readAsStringSync())!;
    final app = RegExp(r'^version: (\d+)\.(\d+)\.(\d+)\+(\d+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!;
    expect('${app[1]}.${app[2]}.${app[3]}', '${web[1]}.${web[2]}.${web[3]}', reason: 'bump mobile/pubspec.yaml with js/version.js');
    expect(
      int.parse(app[4]!),
      int.parse(web[1]!) * 1000000 + int.parse(web[2]!) * 1000 + int.parse(web[3]!),
      reason: 'build number = MAJOR*1000000 + MINOR*1000 + PATCH',
    );
    final shown = RegExp(r"appVersion = '([\d.]+)'").firstMatch(File('lib/ui/version.dart').readAsStringSync())!;
    expect(shown[1], '${web[1]}.${web[2]}.${web[3]}', reason: 'bump lib/ui/version.dart (shown on Me)');
  });
}
