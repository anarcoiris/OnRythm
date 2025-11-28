import 'package:flutter_test/flutter_test.dart';
import 'package:metronome/engine/beat_scheduler.dart';
import 'package:metronome/core/models/beat_schedule.dart';

void main() {
  group('BeatScheduler', () {
    late BeatScheduler scheduler;

    setUp(() {
      scheduler = BeatScheduler();
    });

    tearDown(() {
      scheduler.dispose();
    });

    test('inicializa sin schedule', () {
      expect(scheduler.isRunning, isFalse);
      expect(scheduler.currentSchedule, isNull);
    });

    test('programa beats correctamente', () {
      final schedule = BeatSchedule(
        id: 'test',
        bpm: 120,
        meter: '4/4',
        startTimeMs: DateTime.now().millisecondsSinceEpoch + 1000,
        intervalMs: 500,
        count: 4,
        accentPattern: [1, 0, 0, 0],
      );

      scheduler.scheduleBeats(schedule);
      expect(scheduler.currentSchedule, isNotNull);
      expect(scheduler.currentSchedule!.bpm, equals(120));
    });

    test('cancela todos los beats', () {
      final schedule = BeatSchedule(
        id: 'test',
        bpm: 120,
        meter: '4/4',
        startTimeMs: DateTime.now().millisecondsSinceEpoch + 1000,
        intervalMs: 500,
        count: 4,
        accentPattern: [1, 0, 0, 0],
      );

      scheduler.scheduleBeats(schedule);
      expect(scheduler.currentSchedule, isNotNull);
      
      scheduler.cancelAll();
      expect(scheduler.currentSchedule, isNull);
      expect(scheduler.isRunning, isFalse);
    });
  });
}

