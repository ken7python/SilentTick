import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/profile.dart';
import '../models/session_log.dart';

class StorageKeys {
  static const profiles = 'profiles_json';
  static const selectedProfileId = 'selected_profile_id';
  static const timerState = 'current_timer_json';
  static const logs = 'session_logs_json';
}

class Storage {
  final SharedPreferences _prefs;
  Storage(this._prefs);
  static Future<Storage> create() async => Storage(await SharedPreferences.getInstance());

  Future<void> saveProfiles(List<Profile> items) async {
    final list = items.map((e) => e.toJson()).toList();
    await _prefs.setString(StorageKeys.profiles, jsonEncode(list));
  }

  List<Profile> loadProfiles() {
    final s = _prefs.getString(StorageKeys.profiles);
    if (s == null) return [];
    final list = (jsonDecode(s) as List).cast<Map<String, dynamic>>();
    return list.map(Profile.fromJson).toList();
  }

  Future<void> saveSelectedProfileId(String? id) async {
    if (id == null) {
      await _prefs.remove(StorageKeys.selectedProfileId);
    } else {
      await _prefs.setString(StorageKeys.selectedProfileId, id);
    }
  }

  String? loadSelectedProfileId() => _prefs.getString(StorageKeys.selectedProfileId);

  Future<void> saveTimerState(Map<String, dynamic>? json) async {
    if (json == null) {
      await _prefs.remove(StorageKeys.timerState);
    } else {
      await _prefs.setString(StorageKeys.timerState, jsonEncode(json));
    }
  }

  Map<String, dynamic>? loadTimerState() {
    final s = _prefs.getString(StorageKeys.timerState);
    if (s == null) return null;
    return jsonDecode(s) as Map<String, dynamic>;
  }

  Future<void> saveLogs(List<SessionLog> items) async {
    final list = items.map((e) => e.toJson()).toList();
    await _prefs.setString(StorageKeys.logs, jsonEncode(list));
  }

  List<SessionLog> loadLogs() {
    final s = _prefs.getString(StorageKeys.logs);
    if (s == null) return [];
    final list = (jsonDecode(s) as List).cast<Map<String, dynamic>>();
    return list.map(SessionLog.fromJson).toList();
  }
}

