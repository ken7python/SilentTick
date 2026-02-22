import 'dart:ui';

class Profile {
  final String id;
  final String name;
  final int minutes;
  final int colorValue;
  final int endVibrateCount; // 1-3
  final bool midAlertEnabled;
  final String? emoji;
  final int sortOrder;

  const Profile({
    required this.id,
    required this.name,
    required this.minutes,
    required this.colorValue,
    required this.endVibrateCount,
    required this.midAlertEnabled,
    required this.emoji,
    required this.sortOrder,
  });

  Profile copyWith({
    String? id,
    String? name,
    int? minutes,
    int? colorValue,
    int? endVibrateCount,
    bool? midAlertEnabled,
    String? emoji,
    int? sortOrder,
  }) {
    return Profile(
      id: id ?? this.id,
      name: name ?? this.name,
      minutes: minutes ?? this.minutes,
      colorValue: colorValue ?? this.colorValue,
      endVibrateCount: endVibrateCount ?? this.endVibrateCount,
      midAlertEnabled: midAlertEnabled ?? this.midAlertEnabled,
      emoji: emoji ?? this.emoji,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Color get color => Color(colorValue);

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        name: j['name'] as String,
        minutes: j['minutes'] as int,
        colorValue: j['color'] as int,
        endVibrateCount: j['endVibrateCount'] as int? ?? 1,
        midAlertEnabled: j['midAlertEnabled'] as bool? ?? false,
        emoji: j['emoji'] as String?,
        sortOrder: j['sortOrder'] as int? ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'minutes': minutes,
        'color': colorValue,
        'endVibrateCount': endVibrateCount,
        'midAlertEnabled': midAlertEnabled,
        'emoji': emoji,
        'sortOrder': sortOrder,
      };
}

