import 'package:flutter/painting.dart';

ImageProvider createPlatformCachedImageProvider(String url) =>
    NetworkImage(url);
