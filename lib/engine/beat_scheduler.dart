import 'dart:async';
import '../core/models/beat_schedule.dart';
import '../core/utils/time_utils.dart';
import '../core/utils/drift_corrector.dart';
import '../core/utils/logger.dart';
import '../core/models/playback_config.dart';

class BeatEvent {
  final int beatIndex;
  final int timestamp;
  final bool isAccent;

  BeatEvent({
    required this.beatIndex,
    required this.timestamp,
    required this.isAccent,
  });
}

class BeatScheduler {
  final StreamController<BeatEvent> _beatController =
      StreamController<BeatEvent>.broadcast();
  BeatSchedule? _currentSchedule;
  Timer? _syncTimer;
  Timer? _precisionTimer;
  int _currentBeatIndex = 0;
  int _adjustedIntervalMs = 0;
  bool _isRunning = false;
  int? _lastBeatTime;
  final Logger _logger = Logger('BeatScheduler');
  final Stopwatch _highResStopwatch = Stopwatch();
  TimingMode _timingMode = TimingMode.legacyTimer;
  
  // Optimización: usar high-resolution timer cuando sea posible
  static const int _minIntervalMs = 10; // Intervalo mínimo para alta precisión

  /// Programa beats según un schedule
  void scheduleBeats(BeatSchedule schedule) {
    cancelAll();
    _currentSchedule = schedule;
    _currentBeatIndex = 0;
    _adjustedIntervalMs = schedule.intervalMs;
    _isRunning = false;

    // El schedule ya viene con tiempo local ajustado
    final localStartTime = schedule.startTimeMs;
    final now = TimeUtils.now();
    final delay = localStartTime - now;

    if (delay > 0) {
      _syncTimer = Timer(Duration(milliseconds: delay), () {
        _startBeatSequence();
      });
    } else {
      // Si el tiempo ya pasó, empezar inmediatamente
      _startBeatSequence();
    }
  }

  /// Inicia la secuencia de beats
  void _startBeatSequence() {
    if (_currentSchedule == null) return;

    _isRunning = true;
    _lastBeatTime = TimeUtils.now();
    if (_timingMode != TimingMode.legacyTimer && !_highResStopwatch.isRunning) {
      _highResStopwatch
        ..reset()
        ..start();
    } else if (_timingMode == TimingMode.legacyTimer &&
        _highResStopwatch.isRunning) {
      _highResStopwatch.stop();
    }
    _emitBeat(0);

    // Programar el siguiente beat
    _scheduleNextBeat();
  }

  /// Programa el siguiente beat con alta precisión
  void _scheduleNextBeat() {
    if (!_isRunning || _currentSchedule == null) return;

    _currentBeatIndex++;
    if (_currentBeatIndex >= _currentSchedule!.count) {
      _isRunning = false;
      _precisionTimer?.cancel();
      return;
    }

    _syncTimer?.cancel();
    _precisionTimer?.cancel();

    final expectedTime = _currentSchedule!.startTimeMs +
        (_currentBeatIndex * _adjustedIntervalMs);

    switch (_timingMode) {
      case TimingMode.legacyTimer:
        _scheduleWithSingleTimer(expectedTime);
        break;
      case TimingMode.stopwatchHighRes:
        _scheduleWithStopwatch(expectedTime);
        break;
      case TimingMode.batchedNative:
        _scheduleWithBatch(expectedTime);
        break;
    }
  }

  void _scheduleWithSingleTimer(int expectedTime) {
    final now = TimeUtils.now();
    final delay = expectedTime - now;
    final actualDelay = delay > 0 ? delay : 1;
    _syncTimer = Timer(Duration(milliseconds: actualDelay), () {
      _triggerBeat(expectedTime);
    });
  }

  void _scheduleWithStopwatch(int expectedTime) {
    if (!_highResStopwatch.isRunning) {
      _highResStopwatch
        ..reset()
        ..start();
    }
    final targetElapsed =
        expectedTime - (_currentSchedule?.startTimeMs ?? expectedTime);
    _precisionTimer = Timer.periodic(const Duration(milliseconds: 1), (timer) {
      if (_highResStopwatch.elapsedMilliseconds >= targetElapsed) {
        timer.cancel();
        _triggerBeat(expectedTime);
      }
    });
  }

  void _scheduleWithBatch(int expectedTime) {
    final interval = (_adjustedIntervalMs ~/ 2).clamp(1, _adjustedIntervalMs);
    _precisionTimer = Timer.periodic(
      Duration(milliseconds: interval),
      (timer) {
        if (TimeUtils.now() >= expectedTime) {
          timer.cancel();
          _triggerBeat(expectedTime);
        }
      },
    );
  }

  void _triggerBeat(int expectedTime) {
    final actualTime = TimeUtils.now();
    final drift = actualTime - expectedTime;
    if (drift.abs() > 5) {
      _logger.debug('Drift detectado: ${drift}ms en beat $_currentBeatIndex');
      applyDriftCorrection(drift.toDouble());
    }
    _lastBeatTime = actualTime;
    _emitBeat(_currentBeatIndex);
    _scheduleNextBeat();
  }

  /// Emite un beat
  void _emitBeat(int beatIndex) {
    if (_currentSchedule == null) return;

    final isAccent = beatIndex < _currentSchedule!.accentPattern.length
        ? _currentSchedule!.accentPattern[beatIndex] == 1
        : false;

    _beatController.add(BeatEvent(
      beatIndex: beatIndex,
      timestamp: TimeUtils.now(),
      isAccent: isAccent,
    ));
  }

  /// Aplica corrección de drift
  void applyDriftCorrection(double driftMs) {
    if (_currentSchedule == null || !_isRunning) return;

    final correctionType = DriftCorrector.getCorrectionType(driftMs);

    switch (correctionType) {
      case CorrectionType.hard:
        // Corrección dura: re-programar todos los beats
        _rescheduleAllBeats();
        break;
      case CorrectionType.soft:
        // Corrección suave: ajustar tempo ligeramente
        final adjustment = DriftCorrector.calculateTempoAdjustment(
          driftMs,
          _adjustedIntervalMs,
        );
        _adjustedIntervalMs = DriftCorrector.adjustInterval(
          _adjustedIntervalMs,
          adjustment,
        );
        break;
      case CorrectionType.none:
        // No se necesita corrección
        break;
    }
  }

  /// Re-programa todos los beats (corrección dura)
  void _rescheduleAllBeats() {
    if (_currentSchedule == null) return;

    final schedule = _currentSchedule!;
    final now = TimeUtils.now();
    final elapsed = _lastBeatTime != null ? now - _lastBeatTime! : 0;
    final nextBeatTime = schedule.startTimeMs +
        (_currentBeatIndex * schedule.intervalMs) +
        elapsed;

    scheduleBeats(BeatSchedule(
      id: schedule.id,
      bpm: schedule.bpm,
      meter: schedule.meter,
      startTimeMs: nextBeatTime,
      intervalMs: schedule.intervalMs,
      count: schedule.count - _currentBeatIndex,
      accentPattern: schedule.accentPattern,
    ));
  }

  /// Cancela todos los beats programados
  void cancelAll() {
    _syncTimer?.cancel();
    _syncTimer = null;
    _precisionTimer?.cancel();
    _precisionTimer = null;
    _isRunning = false;
    _currentBeatIndex = 0;
    _currentSchedule = null;
    _adjustedIntervalMs = 0;
    _lastBeatTime = null;
    if (_highResStopwatch.isRunning) {
      _highResStopwatch.stop();
    }
  }

  /// Stream de eventos de beat
  Stream<BeatEvent> get beatEvents => _beatController.stream;

  /// Verifica si está ejecutándose
  bool get isRunning => _isRunning;

  /// Obtiene el índice del beat actual
  int get currentBeatIndex => _currentBeatIndex;

  /// Obtiene el schedule actual
  BeatSchedule? get currentSchedule => _currentSchedule;

  /// Dispose
  void dispose() {
    cancelAll();
    _beatController.close();
  }

  void setTimingMode(TimingMode mode) {
    _timingMode = mode;
  }
}

