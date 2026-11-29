import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';

import 'map_image_stream.dart';

import 'offline_mbtiles.dart';

class MbTilesTileProvider extends TileProvider {
  MbTilesTileProvider(this.archive, {required this.onUnavailable});
  final OfflineMbTiles archive;
  final VoidCallback onUnavailable;

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      _ArchiveImage(
        archive,
        coordinates.z,
        coordinates.x,
        coordinates.y,
        onUnavailable,
      );
}

class _ArchiveImage extends ImageProvider<_ArchiveImage> {
  const _ArchiveImage(this.archive, this.z, this.x, this.y, this.onUnavailable);
  final OfflineMbTiles archive;
  final int z, x, y;
  final VoidCallback onUnavailable;

  @override
  Future<_ArchiveImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _ArchiveImage key,
    ImageDecoderCallback decode,
  ) => MapImageStream(_load());

  Future<ImageInfo> _load() async {
    try {
      final bytes = await archive.readTile(z, x, y);
      if (bytes == null) {
        onUnavailable();
        scheduleMicrotask(
          () => PaintingBinding.instance.imageCache.evict(this),
        );
      }
      final buffer = await ui.ImmutableBuffer.fromUint8List(
        bytes ?? TileProvider.transparentImage,
      );
      ui.ImageDescriptor? descriptor;
      ui.Codec? codec;
      try {
        descriptor = await ui.ImageDescriptor.encoded(buffer);
        if (descriptor.width > 1024 || descriptor.height > 1024) {
          throw const FormatException('Oversized map tile.');
        }
        codec = await descriptor.instantiateCodec();
        return ImageInfo(image: (await codec.getNextFrame()).image);
      } finally {
        codec?.dispose();
        descriptor?.dispose();
        buffer.dispose();
      }
    } catch (_) {
      onUnavailable();
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(this));
      // Missing/corrupt tiles remain visibly blank, without network fallback
      // or logging a package path, viewport coordinate or radio identity.
      final codec = await ui.instantiateImageCodec(
        TileProvider.transparentImage,
      );
      try {
        return ImageInfo(image: (await codec.getNextFrame()).image);
      } finally {
        codec.dispose();
      }
    }
  }

  @override
  bool operator ==(Object other) =>
      other is _ArchiveImage &&
      identical(archive, other.archive) &&
      z == other.z &&
      x == other.x &&
      y == other.y;
  @override
  int get hashCode => Object.hash(archive, z, x, y);
  @override
  String toString() => 'MeshHub offline map tile';
}
