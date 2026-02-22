import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/profile.dart';
import '../stores/app_state.dart';

class TimerPage extends ConsumerWidget {
  const TimerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appStateProvider);
    final profs = app.profiles;
    final selectedId = app.selectedProfileId;
    final selected = app.selectedProfile;

    final timeText = _formatHMS(app.remainingSeconds);
    final progress = app.progress.clamp(0.0, 1.0);
    final bg = app.status == TimerStatus.finished
        ? Colors.red.withOpacity(0.08)
        : Theme.of(context).colorScheme.surface;

    return Scaffold(
      appBar: AppBar(title: const Text('SilentTick')),
      backgroundColor: bg,
      body: Column(
        children: [
          const SizedBox(height: 12),
          _ProfileSelector(
            profiles: profs,
            selectedId: selectedId,
            onSelect: (id) => ref.read(appStateProvider).selectProfile(id),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 240,
                    height: 240,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 220,
                          height: 220,
                          child: CircularProgressIndicator(
                            value: app.status == TimerStatus.idle ? 0 : progress,
                            strokeWidth: 14,
                            backgroundColor: Colors.grey.withOpacity(0.15),
                            valueColor: AlwaysStoppedAnimation<Color>(selected?.color ?? Colors.teal),
                          ),
                        ),
                        Text(
                          timeText,
                          style: const TextStyle(fontSize: 48, fontFeatures: [FontFeature.tabularFigures()]),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (selected != null) Text('${selected.emoji ?? ''} ${selected.name}（${selected.minutes}分）'),
                  const SizedBox(height: 20),
                  _MainButtons(),
                  const SizedBox(height: 8),
                  _ExtendButtons(),
                  const SizedBox(height: 8),
                  if (app.status == TimerStatus.finished) _FinishedCard(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatHMS(int secs) {
    final h = secs ~/ 3600;
    final m = (secs % 3600) ~/ 60;
    final s = secs % 60;
    if (h > 0) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    } else {
      return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
  }
}

class _ProfileSelector extends StatelessWidget {
  final List<Profile> profiles;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  const _ProfileSelector({required this.profiles, required this.selectedId, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemBuilder: (_, i) {
          final p = profiles[i];
          final isSel = p.id == selectedId;
          return ChoiceChip(
            selected: isSel,
            label: Text('${p.emoji ?? ''} ${p.name}'),
            onSelected: (_) => onSelect(p.id),
            selectedColor: p.color.withOpacity(0.2),
          );
        },
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemCount: profiles.length,
      ),
    );
  }
}

class _MainButtons extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appStateProvider);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (app.status == TimerStatus.idle) ...[
          FilledButton.icon(
            onPressed: app.selectedProfileId == null ? null : () => ref.read(appStateProvider).startWithSelected(),
            icon: const Icon(Icons.play_arrow),
            label: const Text('開始'),
          ),
        ] else if (app.status == TimerStatus.running) ...[
          FilledButton.icon(
            onPressed: () => ref.read(appStateProvider).pause(),
            icon: const Icon(Icons.pause),
            label: const Text('一時停止'),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            onPressed: () => ref.read(appStateProvider).stopAndRecord(),
            icon: const Icon(Icons.stop),
            label: const Text('終了'),
          ),
        ] else if (app.status == TimerStatus.paused) ...[
          FilledButton.icon(
            onPressed: () => ref.read(appStateProvider).resume(),
            icon: const Icon(Icons.play_arrow),
            label: const Text('再開'),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            onPressed: () => ref.read(appStateProvider).stopAndRecord(),
            icon: const Icon(Icons.stop),
            label: const Text('終了'),
          ),
        ] else if (app.status == TimerStatus.finished) ...[
          FilledButton.icon(
            onPressed: () => ref.read(appStateProvider).extend(const Duration(minutes: 5)),
            icon: const Icon(Icons.add_alarm),
            label: const Text('+5分延長'),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            onPressed: () => ref.read(appStateProvider).stopAndRecord(),
            icon: const Icon(Icons.check),
            label: const Text('終了して記録'),
          ),
        ],
      ],
    );
  }
}

class _ExtendButtons extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appStateProvider);
    final enabled = app.status == TimerStatus.running;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        OutlinedButton(
          onPressed: enabled ? () => ref.read(appStateProvider).extend(const Duration(minutes: 1)) : null,
          child: const Text('+1分'),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          onPressed: enabled ? () => ref.read(appStateProvider).extend(const Duration(minutes: 5)) : null,
          child: const Text('+5分'),
        ),
      ],
    );
  }
}

class _FinishedCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appStateProvider);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      color: Colors.red.withOpacity(0.06),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            const Text('タイマーが終了しました', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton(
                  onPressed: () => ref.read(appStateProvider).extend(const Duration(minutes: 5)),
                  child: const Text('+5分延長'),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: () => ref.read(appStateProvider).stopAndRecord(),
                  child: const Text('終了して記録'),
                ),
              ],
            )
          ],
        ),
      ),
    );
  }
}

