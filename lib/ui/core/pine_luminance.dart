import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// 读取背景图的平均亮度，用来决定这一页该用深色字还是白色字。
/// 结果按路径缓存，同一张图只算一次（解码到 40px 宽再采样，开销很小）。
class PineLuminance {
  PineLuminance._();

  static const _cache = <String, double>{};

  /// 亮度阈值：高于它算"亮背景"，用深色字；低于它用白色字。
  static const threshold = 0.56;

  static double? cached(String key) => _cache[key];

  static Future<double?> of(String key, {required bool isFile}) async {
    if (key.isEmpty) return null;
    final hit = _cache[key];
    if (hit != null) return hit;
    try {
      final bytes = isFile
          ? await File(key).readAsBytes()
          : (await rootBundle.load(key)).buffer.asUint8List();
      final value = await _average(bytes);
      if (value != null) _cache[key] = value;
      return value;
    } catch (_) {
      return null;
    }
  }

  static Future<double?> _average(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 40);
    final frame = await codec.getNextFrame();
    final image = frame.image;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    if (data == null) return null;
    final pixels = data.buffer.asUint8List();
    var sum = 0.0;
    var count = 0;
    for (var i = 0; i + 3 < pixels.length; i += 4) {
      final a = pixels[i + 3] / 255.0;
      if (a < 0.4) continue;
      sum += (0.2126 * pixels[i] + 0.7152 * pixels[i + 1] + 0.0722 * pixels[i + 2]) * a;
      count++;
    }
    if (count == 0) return null;
    return sum / count / 255.0;
  }
}
