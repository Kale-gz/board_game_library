import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Lets the user choose a backup file from the device, a cloud drive or the
/// downloads folder. Returns its bytes, or null when the user cancels. Any
/// file can be chosen; its contents are checked when it is read.
Future<Uint8List?> pickBackupFile() async {
  final result = await FilePicker.pickFile();
  if (result == null) return null;
  return await result.readAsBytes();
}
