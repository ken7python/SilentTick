class SessionLog {
  final DateTime startAt;
  final DateTime endAt;
  final String profileId;
  final int plannedMinutes;
  final int actualSeconds;
  final bool wasExtended;

  const SessionLog({
    required this.startAt,
    required this.endAt,
    required this.profileId,
    required this.plannedMinutes,
    required this.actualSeconds,
    required this.wasExtended,
  });

  factory SessionLog.fromJson(Map<String, dynamic> j) => SessionLog(
        startAt: DateTime.parse(j['startAt'] as String),
        endAt: DateTime.parse(j['endAt'] as String),
        profileId: j['profileId'] as String,
        plannedMinutes: j['plannedMinutes'] as int,
        actualSeconds: j['actualSeconds'] as int,
        wasExtended: j['wasExtended'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'startAt': startAt.toIso8601String(),
        'endAt': endAt.toIso8601String(),
        'profileId': profileId,
        'plannedMinutes': plannedMinutes,
        'actualSeconds': actualSeconds,
        'wasExtended': wasExtended,
      };
}

