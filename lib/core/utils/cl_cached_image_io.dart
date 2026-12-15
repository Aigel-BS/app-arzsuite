import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

ImageProvider createPlatformCachedImageProvider(String url) =>
    _ClDiskCachedImageProvider(url);

@immutable
class _ClDiskCachedImageProvider
    extends ImageProvider<_ClDiskCachedImageProvider> {
  final String url;

  const _ClDiskCachedImageProvider(this.url);

  static Directory? _cacheDir;
  static Future<Directory>? _cacheDirFuture;
  static final HttpClient _httpClient = HttpClient()
    ..maxConnectionsPerHost = 10
    ..idleTimeout = const Duration(seconds: 20);
  static final Map<String, Future<Uint8List>> _inFlight = {};

  static Future<Directory> _resolveCacheDir() {
    if (_cacheDir != null) return SynchronousFuture(_cacheDir!);
    return _cacheDirFuture ??= () async {
      final dir = Directory('${Directory.systemTemp.path}/cl_img_cache_v1');
      if (!dir.existsSync()) {
        await dir.create(recursive: true);
      }
      _cacheDir = dir;
      return dir;
    }();
  }

  static String _hashUrl(String input) {
    // 64-bit FNV-1a hash (fast, deterministic, collision-resistant filename)
    int h1 = 0x811c9dc5;
    int h2 = 0xcbf29ce4;
    final units = input.codeUnits;
    for (int i = 0; i < units.length; i++) {
      final c = units[i];
      h1 ^= c;
      h1 = (h1 * 0x01000193) & 0xFFFFFFFF;
      h2 ^= (c + i);
      h2 = (h2 * 0x01000193) & 0xFFFFFFFF;
    }
    return '${h1.toRadixString(16).padLeft(8, '0')}${h2.toRadixString(16).padLeft(8, '0')}_${units.length}';
  }

  static Future<Uint8List> _fetchOrReadBytes(String url) async {
    final dir = await _resolveCacheDir();
    final file = File('${dir.path}/${_hashUrl(url)}.bin');
    if (file.existsSync()) {
      try {
        final len = file.lengthSync();
        if (len > 64) {
          return await file.readAsBytes();
        }
      } catch (_) {}
    }

    final existing = _inFlight[url];
    if (existing != null) return existing;

    final future = () async {
      try {
        final uri = Uri.parse(url);
        final request = await _httpClient.getUrl(uri);
        final response = await request.close();
        if (response.statusCode != HttpStatus.ok) {
          await response.drain<void>();
          throw NetworkImageLoadException(
            statusCode: response.statusCode,
            uri: uri,
          );
        }
        final bytes = await consolidateHttpClientResponseBytes(response);
        if (bytes.isEmpty) {
          throw StateError('Empty image response for $url');
        }
        try {
          final tmp = File('${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp');
          await tmp.writeAsBytes(bytes, flush: false);
          await tmp.rename(file.path);
        } catch (_) {}
        return bytes;
      } finally {
        _inFlight.remove(url);
      }
    }();

    _inFlight[url] = future;
    return future;
  }

  @override
  Future<_ClDiskCachedImageProvider> obtainKey(
      ImageConfiguration configuration) {
    return SynchronousFuture<_ClDiskCachedImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
      _ClDiskCachedImageProvider key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, decode),
      scale: 1.0,
      debugLabel: key.url,
      informationCollector: () => <DiagnosticsNode>[
        DiagnosticsProperty<ImageProvider>('Image provider', this),
        DiagnosticsProperty<String>('URL', key.url),
      ],
    );
  }

  Future<ui.Codec> _loadAsync(
      _ClDiskCachedImageProvider key, ImageDecoderCallback decode) async {
    final bytes = await _fetchOrReadBytes(key.url);
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return decode(buffer);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is _ClDiskCachedImageProvider && other.url == url;
  }

  @override
  int get hashCode => url.hashCode;

  @override
  String toString() => '_ClDiskCachedImageProvider("$url")';
}
