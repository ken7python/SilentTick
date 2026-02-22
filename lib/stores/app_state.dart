import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/profile.dart';
import '../models/session_log.dart';
import '../repositories/storage.dart';
import '../services/notification_service.dart';
import '../services/vibration_service.dart';

final storageProvider = Provider<Storage>((ref) => throw UnimplementedError());
final notificationServiceProvider = Provider<NotificationService>((ref) => throw UnimplementedError());

final appStateProvider = ChangeNotifierProvider<AppState>((ref) {
  final s = ref.watch(storageProvider);
  final n = ref.watch(notificationServiceProvider);
  final app = AppState(s, n);
  unawaited(app.load());
  return app;
});

enum TimerStatus { idle, running, paused, finished }

class TimerSnapshot {
  final TimerStatus status;
  final DateTime? startAt;
  final DateTime? endAt;
  final int plannedMinutes;
  final String? profileId;
  final int pausedRemainingSeconds;
  final bool wasExtended;

  const TimerSnapshot({
    required this.status,
    required this.startAt,
    required this.endAt,
    required this.plannedMinutes,
    required this.profileId,
    required this.pausedRemainingSeconds,
    required this.wasExtended,
  });

  Map<String, dynamic> toJson() => {
        'status': status.name,
        'startAt': startAt?.toIso8601String(),
        'endAt': endAt?.toIso8601String(),
        'plannedMinutes': plannedMinutes,
        'profileId': profileId,
        'pausedRemainingSeconds': pausedRemainingSeconds,
        'wasExtended': wasExtended,
      };

  factory TimerSnapshot.fromJson(Map<String, dynamic> j) => TimerSnapshot(
        status: TimerStatus.values.firstWhere((e) => e.name == (j['status'] as String)),
        startAt: (j['startAt'] as String?) != null ? DateTime.parse(j['startAt'] as String) : null,
        endAt: (j['endAt'] as String?) != null ? DateTime.parse(j['endAt'] as String) : null,
        plannedMinutes: j['plannedMinutes'] as int? ?? 0,
        profileId: j['profileId'] as String?,
        pausedRemainingSeconds: j['pausedRemainingSeconds'] as int? ?? 0,
        wasExtended: j['wasExtended'] as bool? ?? false,
      );
}

class AppState extends ChangeNotifier {
  final Storage storage;
  final NotificationService notifications;
  final VibrationService vibration = VibrationService();
  AppState(this.storage, this.notifications);

  List<Profile> profiles = [];
  String? selectedProfileId;
  List<SessionLog> logs = [];

  TimerStatus status = TimerStatus.idle;
  DateTime? startAt;
  DateTime? endAt;
  int plannedMinutes = 0;
  String? runningProfileId;
  int pausedRemainingSeconds = 0;
  bool wasExtended = false;
  bool _midImmediateShown = false;

  Timer? _ticker;

  Future<void> load() async {
    profiles = storage.loadProfiles();
    if (profiles.isEmpty) {
      // Seed defaults for first-run convenience
      profiles = [
        Profile(id: 'p1', name: '読書', minutes: 10, colorValue: Colors.teal.value, endVibrateCount: 2, midAlertEnabled: true, emoji: '📚', sortOrder: 0),
        Profile(id: 'p2', name: '英語', minutes: 15, colorValue: Colors.indigo.value, endVibrateCount: 2, midAlertEnabled: true, emoji: '🗣️', sortOrder: 1),
      ];
      await storage.saveProfiles(profiles);
    }
    selectedProfileId = storage.loadSelectedProfileId() ?? (profiles.isNotEmpty ? profiles.first.id : null);
    logs = storage.loadLogs();

    final t = storage.loadTimerState();
    if (t != null) {
      final snap = TimerSnapshot.fromJson(t);
      status = snap.status;
      startAt = snap.startAt;
      endAt = snap.endAt;
      plannedMinutes = snap.plannedMinutes;
      runningProfileId = snap.profileId;
      pausedRemainingSeconds = snap.pausedRemainingSeconds;
      wasExtended = snap.wasExtended;
    }
    _ensureTicker();
    notifyListeners();
  }

  Future<void> _persist() async {
    await storage.saveProfiles(profiles);
    await storage.saveSelectedProfileId(selectedProfileId);
    await storage.saveLogs(logs);
    await storage.saveTimerState(_timerSnapshot()?.toJson());
  }

  TimerSnapshot? _timerSnapshot() {
    if (status == TimerStatus.idle) return null;
    return TimerSnapshot(
      status: status,
      startAt: startAt,
      endAt: endAt,
      plannedMinutes: plannedMinutes,
      profileId: runningProfileId,
      pausedRemainingSeconds: pausedRemainingSeconds,
      wasExtended: wasExtended,
    );
  }

  void _ensureTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  int get plannedSeconds => plannedMinutes * 60;

  int get remainingSeconds {
    switch (status) {
      case TimerStatus.running:
        if (endAt == null) return 0;
        final now = DateTime.now();
        return max(0, endAt!.difference(now).inSeconds);
      case TimerStatus.paused:
        return max(0, pausedRemainingSeconds);
      case TimerStatus.finished:
        return 0;
      case TimerStatus.idle:
        return 0;
    }
  }

  double get progress {
    final spent = plannedSeconds - remainingSeconds;
    if (plannedSeconds <= 0) return 0;
    return spent / plannedSeconds;
  }

  Profile? get selectedProfile => profiles.where((p) => p.id == selectedProfileId).cast<Profile?>().firstOrNull;
  Profile? profileById(String? id) => profiles.where((p) => p.id == id).cast<Profile?>().firstOrNull;

  Future<void> selectProfile(String id) async {
    selectedProfileId = id;
    await _persist();
    notifyListeners();
  }

  Future<void> startWithSelected() async {
    final prof = selectedProfile;
    if (prof == null) return;
    final now = DateTime.now();
    status = TimerStatus.running;
    startAt = now;
    endAt = now.add(Duration(minutes: prof.minutes));
    plannedMinutes = prof.minutes;
    runningProfileId = prof.id;
    pausedRemainingSeconds = 0;
    wasExtended = false;
    _midImmediateShown = false;
    // Schedule notifications
    await _scheduleNotificationsFor(prof);
    // Start ongoing persistent notification
    await _updateOngoing();
    await _persist();
    notifyListeners();
  }

  Future<void> pause() async {
    if (status != TimerStatus.running) return;
    pausedRemainingSeconds = remainingSeconds;
    status = TimerStatus.paused;
    endAt = null;
    await _cancelScheduled();
    await _persist();
    notifyListeners();
  }

  Future<void> resume() async {
    if (status != TimerStatus.paused) return;
    final now = DateTime.now();
    endAt = now.add(Duration(seconds: pausedRemainingSeconds));
    status = TimerStatus.running;
    _midImmediateShown = false;
    final prof = profileById(runningProfileId);
    if (prof != null) {
      await _scheduleNotificationsFor(prof);
    }
    await _updateOngoing();
    await _persist();
    notifyListeners();
  }

  Future<void> extend(Duration delta) async {
    if (status != TimerStatus.running) return;
    endAt = endAt?.add(delta);
    wasExtended = true;
    _midImmediateShown = false;
    final prof = profileById(runningProfileId);
    if (prof != null) {
      await _scheduleNotificationsFor(prof); // reschedule
    }
    await _updateOngoing();
    await _persist();
    notifyListeners();
  }

  Future<void> stopAndRecord() async {
    if (status == TimerStatus.idle) return;
    final now = DateTime.now();
    final start = startAt ?? now;
    final actual = max(0, now.difference(start).inSeconds);
    logs.insert(
      0,
      SessionLog(
        startAt: start,
        endAt: now,
        profileId: runningProfileId ?? '',
        plannedMinutes: plannedMinutes,
        actualSeconds: actual,
        wasExtended: wasExtended,
      ),
    );
    // Reset timer
    status = TimerStatus.idle;
    startAt = null;
    endAt = null;
    runningProfileId = null;
    pausedRemainingSeconds = 0;
    wasExtended = false;
    _midImmediateShown = false;
    await _cancelScheduled();
    await notifications.cancelOngoingTimer();
    await _persist();
    notifyListeners();
  }

  // History CRUD
  Future<void> deleteLog(SessionLog log) async {
    logs.removeWhere((e) =>
        e.startAt == log.startAt &&
        e.endAt == log.endAt &&
        e.profileId == log.profileId &&
        e.plannedMinutes == log.plannedMinutes &&
        e.actualSeconds == log.actualSeconds &&
        e.wasExtended == log.wasExtended);
    await _persist();
    notifyListeners();
  }

  Future<void> clearLogs() async {
    logs.clear();
    await _persist();
    notifyListeners();
  }

  Future<void> _cancelScheduled() async {
    await notifications.cancel(100); // end
    await notifications.cancel(99); // mid
  }

  Future<void> _updateOngoing() async {
    if (status != TimerStatus.running) {
      await notifications.cancelOngoingTimer();
      return;
    }
    final p = profileById(runningProfileId);
    if (p == null || endAt == null) return;
    final remain = remainingSeconds;
    final body = _fmtRemain(remain);
    final progress = (plannedSeconds > 0) ? (plannedSeconds - remain).clamp(0, plannedSeconds) : null;
    await notifications.showOrUpdateOngoingTimer(
      title: 'SilentTick: ${p.name}',
      body: '残り $body',
      progress: progress,
      max: plannedSeconds > 0 ? plannedSeconds : null,
      endAt: endAt,
    );
  }

  String _fmtRemain(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final sec = (s % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  Future<void> _scheduleNotificationsFor(Profile p) async {
    await _cancelScheduled();
    final end = endAt;
    if (end == null) return;
    // End vibration pattern: 200ms pulses * count, 400ms gaps
    final vib = Int64List((p.endVibrateCount * 2) + 1);
    int idx = 0;
    vib[idx++] = 0; // start immediately
    for (int i = 0; i < p.endVibrateCount; i++) {
      vib[idx++] = 200;
      vib[idx++] = 400;
    }
    await notifications.scheduleAt(
      id: 100,
      title: 'SilentTick: ${p.name} ${p.minutes}分 終了',
      body: 'タイマーが終了しました',
      when: end,
      vibrationPattern: vib,
    );

    if (p.midAlertEnabled) {
      final mid = end.subtract(const Duration(minutes: 1));
      if (mid.isAfter(DateTime.now())) {
        await notifications.scheduleAt(
          id: 99,
          title: 'SilentTick: 残り1分 (${p.name})',
          body: '延長するか準備しましょう',
          when: mid,
          vibrationPattern: Int64List.fromList([0, 200]),
        );
      }
    }
  }

  void _onTick() async {
    // Keep ongoing notification in sync with remaining time
    await _updateOngoing();
    if (status == TimerStatus.running && !_midImmediateShown && remainingSeconds == 60) {
      final p = profileById(runningProfileId);
      if (p != null && p.midAlertEnabled) {
        await notifications.showImmediate(
          id: 98,
          title: 'SilentTick: 残り1分 (${p.name})',
          body: '延長するか準備しましょう',
          vibrationPattern: Int64List.fromList([0, 200]),
        );
        _midImmediateShown = true;
      }
    }
    if (status == TimerStatus.running && remainingSeconds <= 0) {
      status = TimerStatus.finished;
      // Foreground vibration when finishing while app active
      final p = profileById(runningProfileId);
      if (p != null) {
        await vibration.vibrateShortBursts(p.endVibrateCount);
        // Also show a finish notification card in foreground
        final vib = Int64List((p.endVibrateCount * 2) + 1);
        int idx = 0;
        vib[idx++] = 0;
        for (int i = 0; i < p.endVibrateCount; i++) {
          vib[idx++] = 200;
          vib[idx++] = 400;
        }
        // Cancel any scheduled end notification to avoid duplicates
        await notifications.cancel(100);
        await notifications.showImmediate(
          id: 100,
          title: 'SilentTick: ${p.name} ${p.minutes}分 終了',
          body: 'タイマーが終了しました',
          vibrationPattern: vib,
        );
      }
      await notifications.cancelOngoingTimer();
      // Only cancel mid alert if any; keep the just-shown finish notification
      await notifications.cancel(99);
      await _persist();
      notifyListeners();
    } else {
      // Just update listeners each tick
      notifyListeners();
    }
  }

  // Profiles CRUD
  Future<void> addProfile(Profile p) async {
    profiles.add(p);
    _sortProfiles();
    await _persist();
    notifyListeners();
  }

  Future<void> updateProfile(Profile p) async {
    final i = profiles.indexWhere((e) => e.id == p.id);
    if (i >= 0) profiles[i] = p;
    _sortProfiles();
    await _persist();
    notifyListeners();
  }

  Future<void> deleteProfile(String id) async {
    profiles.removeWhere((e) => e.id == id);
    if (selectedProfileId == id) {
      selectedProfileId = profiles.isNotEmpty ? profiles.first.id : null;
    }
    await _persist();
    notifyListeners();
  }

  void moveProfileUp(String id) {
    final i = profiles.indexWhere((e) => e.id == id);
    if (i > 0) {
      final tmp = profiles[i - 1];
      profiles[i - 1] = profiles[i];
      profiles[i] = tmp;
      for (int j = 0; j < profiles.length; j++) {
        profiles[j] = profiles[j].copyWith(sortOrder: j);
      }
      unawaited(_persist());
      notifyListeners();
    }
  }

  void moveProfileDown(String id) {
    final i = profiles.indexWhere((e) => e.id == id);
    if (i >= 0 && i < profiles.length - 1) {
      final tmp = profiles[i + 1];
      profiles[i + 1] = profiles[i];
      profiles[i] = tmp;
      for (int j = 0; j < profiles.length; j++) {
        profiles[j] = profiles[j].copyWith(sortOrder: j);
      }
      unawaited(_persist());
      notifyListeners();
    }
  }

  void _sortProfiles() {
    profiles.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
  }
}

extension FirstOrNull<E> on Iterable<E> {
  E? get firstOrNull => isEmpty ? null : first;
}
