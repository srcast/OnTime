import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:on_time/services/backup_service.dart';
import 'package:share_plus/share_plus.dart';

// where the backup file goes and comes from -> the dialogs of each platform
class BackupFiles {
  const BackupFiles();

  // false -> the user gave up
  Future<bool> save(Uint8List bytes) async {
    final isDesktop =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.windows ||
            defaultTargetPlatform == TargetPlatform.linux ||
            defaultTargetPlatform == TargetPlatform.macOS);

    if (isDesktop) {
      final path = await FilePicker.saveFile(fileName: BackupService.fileName);
      if (path == null) return false;

      await File(path).writeAsBytes(bytes, flush: true);
      return true;
    }

    // phone and web -> share sheet (Files, Drive...). Browsers without it download
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/octet-stream')],
        fileNameOverrides: [BackupService.fileName],
      ),
    );

    return result.status != ShareResultStatus.dismissed;
  }

  // null -> the user gave up
  Future<Uint8List?> pick() async {
    // any type: iPhone and Android don't know the .sqlite extension
    final result = await FilePicker.pickFiles(withData: true);

    return result?.files.single.bytes;
  }
}
