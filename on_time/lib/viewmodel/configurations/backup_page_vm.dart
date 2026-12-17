import 'package:flutter/foundation.dart';
import 'package:on_time/helpers/app_feedback.dart';
import 'package:on_time/services/backup_files.dart';
import 'package:on_time/services/backup_service.dart';
import 'package:on_time/utils/labels.dart';

class BackupPageVM extends ChangeNotifier {
  BackupPageVM(this._backupService, [this._files = const BackupFiles()]);

  final BackupService _backupService;
  final BackupFiles _files;
  bool _isBusy = false;

  bool get isBusy => _isBusy;

  Future<void> exportBackup() => _run('exportBackup', () async {
    final saved = await _files.save(await _backupService.export());
    if (saved) AppFeedback.showSuccess(Labels.backupExported);
  }, Labels.backupExportError);

  // chosen and validated file, nothing changes yet. null -> gave up or invalid
  Future<BackupData?> pickBackup() async {
    BackupData? data;
    await _run('pickBackup', () async {
      final bytes = await _files.pick();
      if (bytes != null) data = await _backupService.read(bytes);
    }, Labels.backupInvalidFile);

    return data;
  }

  // true -> the data was replaced
  Future<bool> restore(BackupData data) async {
    var restored = false;
    await _run('restore', () async {
      await _backupService.restore(data);
      restored = true;
      AppFeedback.showSuccess(Labels.backupImported);
    }, Labels.saveErrorMsg);

    return restored;
  }

  // one action at a time, errors shown to the user
  Future<void> _run(
    String action,
    Future<void> Function() body,
    String errorLabel,
  ) async {
    if (_isBusy) return;
    _isBusy = true;
    notifyListeners();

    try {
      await body();
    } catch (e, s) {
      AppFeedback.showError('BackupPageVM.$action', e, s, label: errorLabel);
    }

    _isBusy = false;
    notifyListeners();
  }
}
