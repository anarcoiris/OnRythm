class BeatSchedule {
  final String id;
  final int bpm;
  final String meter; // "4/4", "3/4", etc.
  final int startTimeMs; // Timestamp absoluto
  final int intervalMs;
  final int count;
  final List<int> accentPattern; // [1,0,0,0] para 4/4

  BeatSchedule({
    required this.id,
    required this.bpm,
    required this.meter,
    required this.startTimeMs,
    required this.intervalMs,
    required this.count,
    required this.accentPattern,
  });

  factory BeatSchedule.fromJson(Map<String, dynamic> json) {
    return BeatSchedule(
      id: json['id'] as String,
      bpm: json['bpm'] as int,
      meter: json['meter'] as String,
      startTimeMs: json['start_time_ms'] as int,
      intervalMs: json['interval_ms'] as int,
      count: json['count'] as int,
      accentPattern: List<int>.from(json['accent_pattern'] as List),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'bpm': bpm,
      'meter': meter,
      'start_time_ms': startTimeMs,
      'interval_ms': intervalMs,
      'count': count,
      'accent_pattern': accentPattern,
    };
  }

  static int calculateIntervalMs(int bpm) {
    return (60000 / bpm).round();
  }

  static List<int> parseMeter(String meter) {
    final parts = meter.split('/');
    if (parts.length != 2) return [1, 0, 0, 0];
    final beats = int.tryParse(parts[0]) ?? 4;
    final pattern = <int>[];
    for (int i = 0; i < beats; i++) {
      pattern.add(i == 0 ? 1 : 0);
    }
    return pattern;
  }
}

