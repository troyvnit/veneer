import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The web has no files on disk: a picked photo's path is a `blob:` URL.
ImageProvider fileImage(String path) => NetworkImage(path);

/// As [fileImage], for an SVG.
BytesLoader svgFileLoader(String path) => SvgNetworkLoader(path);
