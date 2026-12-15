import 'package:flutter/painting.dart';
import 'cl_cached_image_stub.dart'
    if (dart.library.io) 'cl_cached_image_io.dart'
    if (dart.library.js_interop) 'cl_cached_image_web.dart';

/// Returns a disk-cached [ImageProvider] on mobile/desktop (and browser-cached
/// [NetworkImage] on Web), optionally downsampled to [cacheWidth] physical px.
ImageProvider? clCachedImageProvider(String? url, {int? cacheWidth}) {
  if (url == null) return null;
  final trimmed = url.trim();
  if (trimmed.isEmpty) return null;
  final base = createPlatformCachedImageProvider(trimmed);
  if (cacheWidth != null && cacheWidth > 0) {
    return ResizeImage.resizeIfNeeded(cacheWidth, null, base);
  }
  return base;
}
