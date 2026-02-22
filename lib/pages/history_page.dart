import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/session_log.dart';
import '../stores/app_state.dart';

class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appStateProvider);
    final today = DateUtils.dateOnly(DateTime.now());
    final todays = app.logs.where((e) => DateUtils.isSameDay(e.startAt, today)).toList();
    final byProfile = <String, int>{};
    for (final l in todays) {
      byProfile.update(l.profileId, (v) => v + l.actualSeconds, ifAbsent: () => l.actualSeconds);
    }

    final last10 = app.logs.take(10).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('履歴'),
        actions: [
          if (app.logs.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: '履歴を全削除',
              onPressed: () async {
                final ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('履歴の全削除'),
                        content: const Text('すべての履歴を削除しますか？この操作は元に戻せません。'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('キャンセル')),
                          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('削除')),
                        ],
                      ),
                    ) ??
                    false;
                if (ok) await ref.read(appStateProvider).clearLogs();
              },
            ),
        ],
      ),
      body: ListView(
        children: [
          const ListTile(title: Text('今日の合計（プロファイル別）')),
          if (byProfile.isEmpty)
            const ListTile(title: Text('記録がありません'))
          else
            ...byProfile.entries.map((e) {
              final name = app.profileById(e.key)?.name ?? e.key;
              return ListTile(
                title: Text(name),
                trailing: Text(_fmtSeconds(e.value)),
              );
            }),
          const Divider(),
          const ListTile(title: Text('直近10セッション')),
          ...last10.map((l) {
            return _LogTile(
              log: l,
              name: app.profileById(l.profileId)?.name ?? l.profileId,
              onDelete: () async {
                final ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('削除確認'),
                        content: const Text('この履歴を削除しますか？'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('キャンセル')),
                          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('削除')),
                        ],
                      ),
                    ) ??
                    false;
                if (ok) await ref.read(appStateProvider).deleteLog(l);
              },
            );
          }),
        ],
      ),
    );
  }

  String _fmtSeconds(int s) {
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    if (h > 0) return '${h}h ${m}m ${sec}s';
    if (m > 0) return '${m}m ${sec}s';
    return '${sec}s';
  }
}

class _LogTile extends StatelessWidget {
  final SessionLog log;
  final String name;
  final VoidCallback? onDelete;
  const _LogTile({required this.log, required this.name, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final start = DateFormat('MM/dd HH:mm').format(log.startAt);
    final over = log.actualSeconds - log.plannedMinutes * 60;
    final overTxt = over > 0 ? '+${(over / 60).floor()}分' : '';
    return ListTile(
      title: Text('$start $name'),
      subtitle: Text('予定: ${log.plannedMinutes}分 / 実績: ${(log.actualSeconds / 60).floor()}分 ${overTxt}'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (log.wasExtended) const Icon(Icons.add_alarm),
          if (onDelete != null)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: onDelete,
              tooltip: '削除',
            ),
        ],
      ),
    );
  }
}
