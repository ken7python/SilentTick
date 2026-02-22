import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/profile.dart';
import '../stores/app_state.dart';
import 'profile_editor_page.dart';

class ProfilesPage extends ConsumerWidget {
  const ProfilesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appStateProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('プロファイル')),
      body: ListView.builder(
        itemCount: app.profiles.length,
        itemBuilder: (_, i) {
          final p = app.profiles[i];
          final isSel = app.selectedProfileId == p.id;
          return ListTile(
            leading: CircleAvatar(backgroundColor: p.color, child: Text(p.emoji != null && p.emoji!.isNotEmpty ? p.emoji! : p.name.substring(0, 1))),
            title: Text('${p.name}（${p.minutes}分）'),
            subtitle: Text('終了バイブ: ${p.endVibrateCount}  回 / 残1分通知: ${p.midAlertEnabled ? 'ON' : 'OFF'}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(onPressed: () => ref.read(appStateProvider).moveProfileUp(p.id), icon: const Icon(Icons.arrow_upward)),
                IconButton(onPressed: () => ref.read(appStateProvider).moveProfileDown(p.id), icon: const Icon(Icons.arrow_downward)),
                IconButton(
                  onPressed: () async {
                    final updated = await Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileEditorPage(profile: p)));
                    if (updated is Profile) {
                      await ref.read(appStateProvider).updateProfile(updated);
                    }
                  },
                  icon: const Icon(Icons.edit),
                ),
                IconButton(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('削除確認'),
                            content: Text('「${p.name}」を削除しますか？'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('キャンセル')),
                              FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('削除')),
                            ],
                          ),
                        ) ??
                        false;
                    if (ok) await ref.read(appStateProvider).deleteProfile(p.id);
                  },
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            selected: isSel,
            onTap: () => ref.read(appStateProvider).selectProfile(p.id),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final created = await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileEditorPage()));
          if (created is Profile) {
            await ref.read(appStateProvider).addProfile(created);
          }
        },
        label: const Text('追加'),
        icon: const Icon(Icons.add),
      ),
    );
  }
}
