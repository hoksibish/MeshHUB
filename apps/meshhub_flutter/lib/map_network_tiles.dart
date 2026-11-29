import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';

import 'map_image_stream.dart';

import 'package:http/http.dart' as http;

/// Preserve flutter_map's HTTP caching/cancellation while keeping URLs, map
/// coordinates and optional provider tokens out of error logs.
class MapNetworkTiles extends TileProvider {
  MapNetworkTiles({
    required this.onUnavailable,
    required bool custom,
    http.Client? httpClient,
  }) {
    _delegate = NetworkTileProvider(
      headers: headers,
      httpClient: httpClient,
      cachingProvider: custom ? const DisabledMapCachingProvider() : null,
      attemptDecodeOfHttpErrorResponses: false,
    );
  }
  final VoidCallback onUnavailable;
  late final NetworkTileProvider _delegate;
  @override
  bool get supportsCancelLoading => true;
  @override
  ImageProvider getImageWithCancelLoadingSupport(
    TileCoordinates coordinates,
    TileLayer options,
    Future<void> cancelLoading,
  ) => _QuietTile(
    _delegate.getImageWithCancelLoadingSupport(
      coordinates,
      options,
      cancelLoading,
    ),
    onUnavailable,
  );
  @override
  void dispose() {
    _delegate.dispose();
  }
}

class _QuietTile extends ImageProvider<_QuietTile> {
  const _QuietTile(this.inner, this.onUnavailable);
  final ImageProvider inner;
  final VoidCallback onUnavailable;
  @override
  Future<_QuietTile> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);
  @override
  ImageStreamCompleter loadImage(_QuietTile key, ImageDecoderCallback decode) {
    final result = Completer<ImageInfo>();
    final stream = inner.resolve(ImageConfiguration.empty);
    late ImageStreamListener listener;
    listener = ImageStreamListener(
      (image, _) {
        if (!result.isCompleted) result.complete(image.clone());
        stream.removeListener(listener);
      },
      onError: (Object error, StackTrace? stack) {
        stream.removeListener(listener);
        onUnavailable();
        scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
        if (!result.isCompleted) {
          result.complete(() async {
            final codec = await ui.instantiateImageCodec(
              TileProvider.transparentImage,
            );
            try {
              return ImageInfo(image: (await codec.getNextFrame()).image);
            } finally {
              codec.dispose();
            }
          }());
        }
      },
    );
    stream.addListener(listener);
    return MapImageStream(result.future);
  }

  @override
  bool operator ==(Object other) => other is _QuietTile && inner == other.inner;
  @override
  int get hashCode => inner.hashCode;
  @override
  String toString() => 'MeshHub online map tile';
}
