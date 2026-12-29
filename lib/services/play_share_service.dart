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

/// Opens the platform share sheet with a text message, such as a play link.
/// Returns false when the sheet was dismissed.
Future<bool> shareText(String text, Rect? origin) async {
  final result = await SharePlus.instance.share(
    ShareParams(text: text, sharePositionOrigin: origin),
  );
  return result.status != ShareResultStatus.dismissed;
}

/// Opens the platform share sheet with a backup file, so the user can save
/// it to their files or a cloud drive, or send it. Returns false when the
/// sheet was dismissed. Web browsers may download the file instead.
Future<bool> shareBackupFile(
  Uint8List file,
  String fileName,
  Rect? origin,
) async {
  final result = await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(file, mimeType: 'application/json')],
      fileNameOverrides: [fileName],
      sharePositionOrigin: origin,
    ),
  );
  return result.status != ShareResultStatus.dismissed;
}
