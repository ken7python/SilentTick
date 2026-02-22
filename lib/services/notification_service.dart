import 'dart:io' show Platform;
import 'dart:typed_data';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter/services.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:permission_handler/permission_handler.dart';
import 'package:android_intent_plus/android_intent.dart';

// All notifications are silent (no sound). On Android, we use vibration
// pattern to implement required short bursts if needed. On iOS, there is no
// custom vibration for silent local notifications; see OS notes elsewhere.

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static const MethodChannel _exactAlarmChannel = MethodChannel('silent_tick/exact_alarm');

  static const _channelVersion = 'v2';
  static const _defaultChannelId = 'silent_tick_v2';
  static const _defaultChannelName = 'SilentTick';
  static const _channelDesc = 'Silent tick notifications (no sound)';
  static const _ongoingChannelId = 'silent_tick_ongoing_v2';
  static const _ongoingChannelName = 'SilentTick Ongoing';
  static const int _ongoingNotificationId = 97;

  Future<void> init() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings(
      requestSoundPermission: false,
      requestAlertPermission: true,
      requestBadgePermission: false,
    );
    await _plugin.initialize(const InitializationSettings(android: android, iOS: ios));

    // Create a default channel (no sound). Specific vibration patterns
    // will be provided by creating additional channels on-demand.
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(const AndroidNotificationChannel(
      _defaultChannelId,
      _defaultChannelName,
      description: _channelDesc,
      importance: Importance.max,
      playSound: false,
      enableVibration: true,
      showBadge: false,
    ));

    // Ongoing channel (no vibration, lower importance to avoid heads-up)
    await androidPlugin?.createNotificationChannel(const AndroidNotificationChannel(
      _ongoingChannelId,
      _ongoingChannelName,
      description: 'Timer progress (persistent). This keeps the timer visible while running.',
      importance: Importance.defaultImportance,
      playSound: false,
      enableVibration: false,
      showBadge: false,
    ));

    // Permissions
    await ensurePermissions();
  }

  Future<void> ensurePermissions() async {
    if (Platform.isAndroid) {
      // Android 13+ runtime permission for notifications
      final status = await Permission.notification.status;
      if (!status.isGranted) {
        final res = await Permission.notification.request();
        if (!res.isGranted) {
          // Fallback: open app notification settings
          await openNotificationSettings();
        }
      }
      // Ask via plugin as well (some OEMs behave better with this API)
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      // Exact alarm permission will be prompted via UI when needed.
    } else {
      await _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, sound: false, badge: false);
    }
  }

  Future<void> openNotificationSettings() async {
    // Simpler and more reliable across devices: open the app settings page
    // where the user can enable notifications.
    await openAppSettings();
  }

  Future<bool> canScheduleExactAlarms() async {
    if (!Platform.isAndroid) return true;
    try {
      final res = await _exactAlarmChannel.invokeMethod<bool>('canScheduleExactAlarms');
      return res ?? true;
    } catch (_) {
      return true; // Fail-open if API not available
    }
  }

  Future<void> openExactAlarmSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _exactAlarmChannel.invokeMethod('openExactAlarmSettings');
    } catch (_) {
      // Fallback: open app settings
      await openAppSettings();
    }
  }

  Future<void> _ensureAndroidChannel({required String id, required String name, Int64List? vibrationPattern}) async {
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    // On Android O+, channel properties are final after creation.
    // We create per-pattern channels to preserve vibration sequences.
    await androidPlugin?.createNotificationChannel(AndroidNotificationChannel(
      id,
      name,
      description: _channelDesc,
      importance: Importance.max,
      playSound: false,
      enableVibration: vibrationPattern != null,
      vibrationPattern: vibrationPattern,
      showBadge: false,
    ));
  }

  NotificationDetails _detailsFor({required String channelId, required String channelName, Int64List? vibrationPattern, AndroidNotificationCategory category = AndroidNotificationCategory.reminder}) {
    final style = const BigTextStyleInformation('');
    final android = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: _channelDesc,
      importance: Importance.max,
      priority: Priority.max,
      playSound: false,
      enableVibration: vibrationPattern != null,
      vibrationPattern: vibrationPattern,
      category: category,
      visibility: NotificationVisibility.public,
      ticker: 'SilentTick',
      autoCancel: true,
      onlyAlertOnce: false,
      ongoing: false,
      showWhen: true,
      fullScreenIntent: category == AndroidNotificationCategory.alarm,
      styleInformation: style,
      actions: const [],
    );
    const ios = DarwinNotificationDetails(presentSound: false);
    return NotificationDetails(android: android, iOS: ios);
  }

  Future<void> showOrUpdateOngoingTimer({
    required String title,
    required String body,
    int? progress,
    int? max,
    DateTime? endAt,
  }) async {
    final android = AndroidNotificationDetails(
      _ongoingChannelId,
      _ongoingChannelName,
      channelDescription: 'Timer progress (persistent). This keeps the timer visible while running.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      playSound: false,
      enableVibration: false,
      ongoing: true,
      onlyAlertOnce: true,
      showWhen: true,
      usesChronometer: endAt != null,
      when: endAt?.millisecondsSinceEpoch,
      // Some Android versions support countdown if set by the channel/device;
      // the plugin exposes chronometerCountDown on newer versions, but keep
      // it optional for compatibility.
      styleInformation: const DefaultStyleInformation(true, true),
      showProgress: max != null && progress != null,
      maxProgress: max ?? 0,
      progress: progress ?? 0,
      indeterminate: false,
      category: AndroidNotificationCategory.progress,
      visibility: NotificationVisibility.public,
    );
    final details = NotificationDetails(android: android, iOS: const DarwinNotificationDetails());
    await _plugin.show(_ongoingNotificationId, title, body, details,
        payload: 'ongoing');
  }

  Future<void> cancelOngoingTimer() async {
    await _plugin.cancel(_ongoingNotificationId);
  }

  Future<void> showImmediate({required int id, required String title, required String body, Int64List? vibrationPattern}) async {
    final channelId = vibrationPattern == null
        ? _defaultChannelId
        : 'silent_tick_${_channelVersion}_${vibrationPattern.join('_')}';
    final channelName = vibrationPattern == null ? _defaultChannelName : 'SilentTick Vib';
    await _ensureAndroidChannel(id: channelId, name: channelName, vibrationPattern: vibrationPattern);
    final cat = id == 100 ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.reminder;
    await _plugin.show(id, title, body, _detailsFor(channelId: channelId, channelName: channelName, vibrationPattern: vibrationPattern, category: cat));
  }

  Future<void> scheduleAt({
    required int id,
    required String title,
    required String body,
    required DateTime when,
    Int64List? vibrationPattern,
  }) async {
    final channelId = vibrationPattern == null
        ? _defaultChannelId
        : 'silent_tick_${_channelVersion}_${vibrationPattern.join('_')}';
    final channelName = vibrationPattern == null ? _defaultChannelName : 'SilentTick Vib';
    await _ensureAndroidChannel(id: channelId, name: channelName, vibrationPattern: vibrationPattern);
    final cat = id == 100 ? AndroidNotificationCategory.alarm : AndroidNotificationCategory.reminder;
    await _plugin.zonedSchedule(
      id,
      title,
      body,
      tz.TZDateTime.from(when, tz.local),
      _detailsFor(channelId: channelId, channelName: channelName, vibrationPattern: vibrationPattern, category: cat),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      matchDateTimeComponents: null,
    );
  }

  Future<void> cancel(int id) => _plugin.cancel(id);
  Future<void> cancelAll() => _plugin.cancelAll();
}
