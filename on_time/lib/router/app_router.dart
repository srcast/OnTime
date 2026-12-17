import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:on_time/views/configurations/backup_config_page.dart';
import 'package:on_time/views/configurations/configurations_config_page.dart';
import 'package:on_time/views/configurations/define_hour_value_config_page.dart';
import 'package:on_time/views/configurations/info_config_page.dart';

import '../layout/layout_scaffold.dart';
import '../../views/analysis_page.dart';
import '../../views/configurations_page.dart';
import '../../views/home_page.dart';
import 'routes.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

class AppRouter {
  static final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: Routes.homePage,
    routes: [
      StatefulShellRoute.indexedStack(
        builder:
            (context, state, navigationShell) =>
                LayoutScaffold(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.homePage,
                builder: (context, state) => const HomePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.analysisPage,
                builder: (context, state) => const AnalysisPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.configurationsPage,
                builder: (context, state) => const ConfigurationsPage(),
                routes: [
                  GoRoute(
                    path: Routes.configDefineHourValuePage,
                    builder:
                        (context, state) => const DefineHourValueConfigPage(),
                  ),
                  GoRoute(
                    path: Routes.configConfigurationsPage,
                    builder:
                        (context, state) => const ConfigsConfigurationsPage(),
                  ),
                  GoRoute(
                    path: Routes.configBackupPage,
                    builder: (context, state) => const BackupConfigPage(),
                  ),
                  GoRoute(
                    path: Routes.configInfoPage,
                    builder: (context, state) => const InfoConfigPage(),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
