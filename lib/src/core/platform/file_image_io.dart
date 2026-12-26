import 'dart:io' show File;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The image at [path] on disk.
ImageProvider fileImage(String path) => FileImage(File(path));

/// The SVG at [path] on disk.
BytesLoader svgFileLoader(String path) => SvgFileLoader(File(path));
