import 'dart:io';

import 'package:image/image.dart' as img;

void main() {
  Directory('assets/icons').createSync(recursive: true);
  for (final layer in [
    'app_icon',
    'app_icon_foreground',
    'app_icon_monochrome',
  ]) {
    final image = img.Image(width: 1024, height: 1024, numChannels: 4);
    final monochrome = layer == 'app_icon_monochrome';
    if (layer == 'app_icon') {
      img.fill(image, color: img.ColorRgba8(145, 71, 47, 255));
    }
    img.fillRect(
      image,
      x1: 327,
      y1: 369,
      x2: 618,
      y2: 660,
      radius: 60,
      color: monochrome
          ? img.ColorRgba8(255, 255, 255, 255)
          : img.ColorRgba8(248, 180, 134, 255),
    );
    img.fillRect(
      image,
      x1: 389,
      y1: 340,
      x2: 694,
      y2: 645,
      radius: 66,
      color: monochrome
          ? img.ColorRgba8(255, 255, 255, 255)
          : img.ColorRgba8(255, 243, 217, 255),
    );
    for (final (x, y) in [
      (471, 422),
      (612, 422),
      (542, 493),
      (471, 564),
      (612, 564),
    ]) {
      if (monochrome) {
        for (var dx = -23; dx <= 23; dx++) {
          for (var dy = -23; dy <= 23; dy++) {
            if (dx * dx + dy * dy <= 23 * 23) {
              image.setPixelRgba(x + dx, y + dy, 0, 0, 0, 0);
            }
          }
        }
      } else {
        img.fillCircle(
          image,
          x: x,
          y: y,
          radius: 23,
          color: img.ColorRgba8(118, 54, 36, 255),
          antialias: true,
        );
      }
    }
    File('assets/icons/$layer.png').writeAsBytesSync(img.encodePng(image));
  }
}
