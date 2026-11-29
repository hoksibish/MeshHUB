import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// A map read/decode may finish after a layer is removed and its pending cache
/// entry evicted. Keep the completer alive until setImage finishes, then release
/// it, so a fast screen/source switch cannot deliver into a disposed stream.
class MapImageStream extends ImageStreamCompleter {
  MapImageStream(Future<ImageInfo> image) {
    final lease = keepAlive();
    image.then<void>(
      (value) {
        setImage(value);
        lease.dispose();
      },
      onError: (Object error, StackTrace stack) {
        reportError(
          context: ErrorDescription('Loading a MeshHub map tile'),
          exception: StateError('Map tile unavailable'),
          stack: StackTrace.empty,
          silent: true,
        );
        lease.dispose();
      },
    );
  }
}
