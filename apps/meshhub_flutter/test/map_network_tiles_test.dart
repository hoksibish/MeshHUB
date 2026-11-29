import 'dart:async';

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:meshhub_flutter/map_network_tiles.dart';

Future<void> resolveTile(ImageProvider image) async {
  final completed = Completer<void>();
  final stream = image.resolve(ImageConfiguration.empty);
  late ImageStreamListener listener;
  listener = ImageStreamListener(
    (_, _) {
      stream.removeListener(listener);
      completed.complete();
    },
    onError: (Object error, StackTrace? stack) {
      completed.completeError(error);
    },
  );
  stream.addListener(listener);
  await completed.future.timeout(const Duration(seconds: 5));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('network errors are redacted, tile images decode and failed tiles can retry', () async {
    var errors = 0, requests = 0, success = false;
    final client = MockClient((request) async {
      requests++;
      expect(request.headers['user-agent'], contains('MeshHUB-test'));
      return success
          ? http.Response.bytes(
              TileProvider.transparentImage,
              200,
              headers: {'content-type': 'image/png'},
            )
          : http.Response('Unavailable', 404);
    });
    final logs = <String>[];
    final originalPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message != null) logs.add(message);
    };
    final provider = MapNetworkTiles(
      custom: true,
      httpClient: client,
      onUnavailable: () => errors++,
    );
    try {
      final options = TileLayer(
        urlTemplate: 'https://example.org/{z}/{x}/{y}.png?key=synthetic-secret',
        tileProvider: provider,
        userAgentPackageName: 'MeshHUB-test',
      );
      final image = provider.getImageWithCancelLoadingSupport(
        const TileCoordinates(1, 2, 3),
        options,
        Completer<void>().future,
      );
      expect(image.toString(), isNot(contains('synthetic-secret')));
      await resolveTile(image);
      expect(errors, 1);
      expect(logs.join(), isNot(contains('synthetic-secret')));
      expect(logs.join(), isNot(contains('example.org')));
      success = true;
      await resolveTile(
        provider.getImageWithCancelLoadingSupport(
          const TileCoordinates(1, 2, 3),
          options,
          Completer<void>().future,
        ),
      );
      expect(requests, 2);
      expect(errors, 1);
    } finally {
      provider.dispose();
      client.close();
      debugPrint = originalPrint;
    }
  });
}
