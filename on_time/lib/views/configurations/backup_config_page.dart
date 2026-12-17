import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:on_time/layout/themes.dart';
import 'package:on_time/layout/widgets/dialog.dart';
import 'package:on_time/services/backup_service.dart';
import 'package:on_time/utils/labels.dart';
import 'package:on_time/viewmodel/analysis_page_vm.dart';
import 'package:on_time/viewmodel/configurations/backup_page_vm.dart';
import 'package:on_time/viewmodel/configurations/configurations_config_page_vm.dart';
import 'package:on_time/viewmodel/configurations/define_hour_value_config_page_vm.dart';
import 'package:on_time/viewmodel/home_page_vm.dart';
import 'package:provider/provider.dart';

class BackupConfigPage extends StatelessWidget {
  const BackupConfigPage({super.key});

  Future<void> _import(BuildContext context) async {
    final vm = context.read<BackupPageVM>();
    // read before the awaits -> the user can leave the page meanwhile
    final home = context.read<HomePageVM>();
    final analysis = context.read<AnalysisPageVM>();
    final hourValue = context.read<DefineHourValueConfigPageVM>();
    final configurations = context.read<ConfigConfigurationsPageVM>();

    final data = await vm.pickBackup();
    if (data == null || !context.mounted) return;

    final confirmed = await DialogPopup.show(
      context,
      title: Labels.warning.tr(),
      message: _summary(context, data),
    );
    if (!confirmed || !await vm.restore(data)) return;

    // the view models keep the old data in memory
    await configurations.reload();
    await hourValue.reload();
    await home.resume();
    await analysis.getData();
  }

  String _summary(BuildContext context, BackupData data) {
    if (data.points.isEmpty) return Labels.backupConfirmEmpty.tr();

    final last = data.points
        .map((p) => p.date)
        .reduce((a, b) => a.isAfter(b) ? a : b);

    return Labels.backupConfirm.tr(
      args: [
        '${data.points.length}',
        DateFormat.yMd(context.locale.toString()).add_Hm().format(last),
      ],
    );
  }

  // half of the width each
  Widget _actionButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) {
    return Expanded(
      child: SizedBox(
        height: 120,
        child: ElevatedButton(
          onPressed: onPressed,
          style: ElevatedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 40),
              const SizedBox(height: 8),
              Text(label.tr(), style: const TextStyle(fontSize: 18)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BackupPageVM>();

    return Scaffold(
      appBar: AppBar(
        title: Text(Labels.backup.tr()),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        backgroundColor: context.colors.scaffoldBackground,
        foregroundColor: context.colors.titleText,
        elevation: 0,
      ),
      backgroundColor: context.colors.scaffoldBackground,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              Labels.backupExplanation.tr(),
              style: TextStyle(fontSize: 16, color: context.colors.titleText),
            ),
            const SizedBox(height: 32),
            // big and apart -> hard to tap one when aiming at the other
            Row(
              children: [
                _actionButton(
                  icon: Icons.upload_outlined,
                  label: Labels.backupExport,
                  onPressed: vm.isBusy ? null : vm.exportBackup,
                ),
                const SizedBox(width: 24),
                _actionButton(
                  icon: Icons.download_outlined,
                  label: Labels.backupImport,
                  onPressed: vm.isBusy ? null : () => _import(context),
                ),
              ],
            ),
            if (vm.isBusy) ...[
              const SizedBox(height: 24),
              const Center(child: CircularProgressIndicator()),
            ],
          ],
        ),
      ),
    );
  }
}
