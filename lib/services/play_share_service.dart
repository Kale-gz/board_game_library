import 'dart:typed_data';
import 'dart:ui';

import 'package:share_plus/share_plus.dart';

/// Opens the platform share sheet with a generated PNG image. Returns false
/// when the user dismissed the sheet without choosing where to share it.
///
/// [origin] anchors the share popover on iPad. Web browsers without the Web
/// Share API download the image instead.
Future<bool> sharePngImage(Uint8List png, String fileName, Rect? origin) async {
  final result = await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(png, mimeType: 'image/png')],
      fileNameOverrides: [fileName],
      sharePositionOrigin: origin,
    ),
  );
  return result.status != ShareResultStatus.dismissed;
}
