import 'dart:async';
import 'package:vibration/vibration.dart';

class VibrationService {
  Future<void> vibrateShortBursts(int count) async {
    if (count <= 0) return;
    final hasVibrator = await Vibration.hasVibrator() ?? false;
    if (!hasVibrator) return;
    final supportsCustom = await Vibration.hasCustomVibrationsSupport() ?? false;
    if (supportsCustom) {
      // Pattern: idle 0, vibrate 200ms, gap 400ms, repeated count times
      final pattern = <int>[];
      for (var i = 0; i < count; i++) {
        pattern.addAll([0, 200, 400]);
      }
      await Vibration.vibrate(pattern: pattern);
    } else {
      for (var i = 0; i < count; i++) {
        await Vibration.vibrate(duration: 200);
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
    }
  }
}
