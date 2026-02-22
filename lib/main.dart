import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'pages/timer_page.dart';
import 'pages/profiles_page.dart';
import 'pages/history_page.dart';
import 'repositories/storage.dart';
import 'services/notification_service.dart';
import 'stores/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  final storage = await Storage.create();
  final notificationService = NotificationService();
  await notificationService.init();
  runApp(ProviderScope(
    overrides: [
      storageProvider.overrideWithValue(storage),
      notificationServiceProvider.overrideWithValue(notificationService),
    ],
    child: const SilentTickApp(),
  ));
}

class SilentTickApp extends ConsumerWidget {
  const SilentTickApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Reason: Riverpod is chosen because it is simple to read/update
    // app-wide state from any page without BuildContext scoping issues,
    // and it restores state easily. It also keeps dependencies minimal.
    final app = ref.watch(appStateProvider);
    return MaterialApp(
      title: 'SilentTick',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const _RootNav(),
    );
  }
}

class _RootNav extends ConsumerStatefulWidget {
  const _RootNav();
  @override
  ConsumerState<_RootNav> createState() => _RootNavState();
}

class _RootNavState extends ConsumerState<_RootNav> {
  int idx = 0;
  final pages = const [TimerPage(), ProfilesPage(), HistoryPage()];
  bool _askedExactAlarm = false;

  @override
  void initState() {
    super.initState();
    // Defer to next frame to ensure context is ready
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final notifications = ref.read(notificationServiceProvider);
      // Ensure notification permission
      await notifications.ensurePermissions();
      // If exact alarms not allowed, show a prompt and guide to settings
      if (!_askedExactAlarm && !(await notifications.canScheduleExactAlarms())) {
        _askedExactAlarm = true;
        final ok = await showDialog<bool>(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('正確なアラームの許可が必要です'),
                content: const Text('SilentTickのバックグラウンド実行と時間通りの通知のために、"アラームとリマインダー" の許可が必要です。設定画面で許可してください。'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('後で')),
                  FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('設定を開く')),
                ],
              ),
            ) ??
            false;
        if (ok) {
          await notifications.openExactAlarmSettings();
        }
      }
    });
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: pages[idx]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.timer), label: 'タイマー'),
          NavigationDestination(icon: Icon(Icons.list_alt), label: 'プロファイル'),
          NavigationDestination(icon: Icon(Icons.history), label: '履歴'),
        ],
        onDestinationSelected: (i) => setState(() => idx = i),
      ),
    );
  }
}
