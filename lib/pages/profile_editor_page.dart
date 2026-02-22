import 'dart:math';
import 'package:flutter/material.dart';
import '../models/profile.dart';

class ProfileEditorPage extends StatefulWidget {
  final Profile? profile;
  const ProfileEditorPage({super.key, this.profile});

  @override
  State<ProfileEditorPage> createState() => _ProfileEditorPageState();
}

class _ProfileEditorPageState extends State<ProfileEditorPage> {
  final nameCtrl = TextEditingController();
  final minutesCtrl = TextEditingController(text: '10');
  int colorValue = Colors.teal.value;
  int endVibrateCount = 2;
  bool midAlert = true;
  String? emoji;

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    if (p != null) {
      nameCtrl.text = p.name;
      minutesCtrl.text = p.minutes.toString();
      colorValue = p.colorValue;
      endVibrateCount = p.endVibrateCount;
      midAlert = p.midAlertEnabled;
      emoji = p.emoji;
    }
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    minutesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.profile == null ? 'プロファイル追加' : 'プロファイル編集')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: nameCtrl,
            decoration: const InputDecoration(labelText: '名前'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: minutesCtrl,
            decoration: const InputDecoration(labelText: '分'),
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('色:'),
              const SizedBox(width: 8),
              Wrap(
                spacing: 6,
                children: [
                  Colors.teal, Colors.indigo, Colors.orange, Colors.pink, Colors.green, Colors.blueGrey
                ].map((c) => GestureDetector(
                      onTap: () => setState(() => colorValue = c.value),
                      child: CircleAvatar(radius: 14, backgroundColor: c, child: colorValue == c.value ? const Icon(Icons.check, size: 16, color: Colors.white) : null),
                    )).toList(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text('終了バイブ回数'),
              const SizedBox(width: 8),
              DropdownButton<int>(
                value: endVibrateCount,
                items: const [1, 2, 3].map((e) => DropdownMenuItem(value: e, child: Text('$e'))).toList(),
                onChanged: (v) => setState(() => endVibrateCount = v ?? 2),
              ),
            ],
          ),
          SwitchListTile(
            title: const Text('残り1分で通知'),
            value: midAlert,
            onChanged: (v) => setState(() => midAlert = v),
          ),
          TextField(
            decoration: const InputDecoration(labelText: '絵文字(任意)'),
            onChanged: (v) => emoji = v,
            controller: TextEditingController(text: emoji ?? ''),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              final m = int.tryParse(minutesCtrl.text.trim()) ?? 10;
              if (name.isEmpty) return;
              if (widget.profile == null) {
                final id = 'p${DateTime.now().millisecondsSinceEpoch}';
                final p = Profile(
                  id: id,
                  name: name,
                  minutes: m,
                  colorValue: colorValue,
                  endVibrateCount: endVibrateCount,
                  midAlertEnabled: midAlert,
                  emoji: emoji?.trim().isEmpty ?? true ? null : emoji!.trim(),
                  sortOrder: 9999,
                );
                Navigator.pop(context, p);
              } else {
                Navigator.pop(
                  context,
                  widget.profile!.copyWith(
                    name: name,
                    minutes: m,
                    colorValue: colorValue,
                    endVibrateCount: endVibrateCount,
                    midAlertEnabled: midAlert,
                    emoji: emoji?.trim().isEmpty ?? true ? null : emoji!.trim(),
                  ),
                );
              }
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }
}

