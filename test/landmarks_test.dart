import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every named country has its landmark art', () {
    final rows =
        jsonDecode(File('assets/maps/landmarks.json').readAsStringSync())
            as List;
    expect(rows, hasLength(69));
    for (final row in rows.cast<Map<String, dynamic>>()) {
      expect(
        File('assets/landmarks/${row['asset']}.svg').existsSync(),
        isTrue,
        reason: row['country'] as String,
      );
    }
  });
}
