import 'package:flutter_test/flutter_test.dart';
import 'package:meshhub_flutter/map_sources.dart';

void main() {
  test('global navigation accepts both hemispheres and rejects invalid/polar coordinates', () {
    expect(parseMapCoordinate('-33.86, 151.21')?.latitude, -33.86);
    expect(parseMapCoordinate('0, -78.5')?.longitude, -78.5);
    expect(parseMapCoordinate('51.5, 0')?.latitude, 51.5);
    for (final input in [
      'NaN, 1',
      '1, Infinity',
      '90, 1',
      '1, 181',
      '1',
      '1,2,3',
    ]) {
      expect(parseMapCoordinate(input), isNull);
    }
  });
  test(
    'runtime source validation allows XYZ HTTPS and explicit local servers',
    () {
      final source = MapSource.custom(
        url: 'https://maps.example/{z}/{x}/{y}.png?token=session-only',
        attribution: 'Map owner',
        maxZoom: 18,
      );
      expect(source.label, 'Custom source');
      expect(source.maxZoom, 18);
      expect(
        MapSource.custom(
          url: 'http://localhost:8080/{z}/{x}/{y}.png',
          attribution: 'Local',
          maxZoom: 17,
        ).id,
        'custom',
      );
      for (final url in [
        'file:///tmp/{z}/{x}/{y}',
        'https://example/{z}/{x}',
        'https://example/{s}/{z}/{x}/{y}',
        'http://example/{z}/{x}/{y}',
        'https://user:pass@example/{z}/{x}/{y}',
      ]) {
        expect(
          () => MapSource.custom(url: url, attribution: 'Source', maxZoom: 19),
          throwsFormatException,
        );
      }
      expect(
        () => MapSource.custom(url: source.url, attribution: '', maxZoom: 19),
        throwsFormatException,
      );
      expect(
        () => MapSource.custom(
          url: source.url,
          attribution: 'Source',
          maxZoom: 23,
        ),
        throwsFormatException,
      );
    },
  );
}
