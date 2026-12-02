import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Every colour must come from AppColors. This test fails if any file in lib/,
// other than app_colors.dart itself, uses Colors.xxx or Color(0x...) directly.
void main() {
  test('only app_colors.dart defines colours', () {
    final directColor = RegExp(r'\bColors\.|\bColor\(0x');
    final offenders = <String>[];

    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      if (entity.path.endsWith('app_colors.dart')) continue;

      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (directColor.hasMatch(lines[i])) {
          offenders.add('${entity.path}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }

    expect(offenders, isEmpty, reason: 'Use AppColors instead');
  });
}
