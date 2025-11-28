import 'package:flutter/foundation.dart';
import '../../core/services/clock_sync_service.dart';
import '../../engine/sync_engine.dart';

class CalibrationViewModel extends ChangeNotifier {
  final ClockSyncService _clockSync;
  final SyncEngine _syncEngine;
  
  bool _isCalibrating = false;
  double? _currentOffset;
  double? _currentRtt;
  double? _precision;
  String? _error;
  List<double> _calibrationHistory = [];

  CalibrationViewModel({
    required ClockSyncService clockSync,
    required SyncEngine syncEngine,
  })  : _clockSync = clockSync,
        _syncEngine = syncEngine;

  bool get isCalibrating => _isCalibrating;
  double? get currentOffset => _currentOffset;
  double? get currentRtt => _currentRtt;
  double? get precision => _precision;
  String? get error => _error;
  List<double> get calibrationHistory => List.unmodifiable(_calibrationHistory);

  /// Realiza calibración automática
  Future<void> calibrate() async {
    _isCalibrating = true;
    _error = null;
    notifyListeners();

    try {
      // Realizar múltiples sincronizaciones
      final results = <TimeSyncResult>[];
      
      for (int i = 0; i < 5; i++) {
        final result = await _clockSync.syncWithInternet(samples: 3);
        results.add(result);
        _calibrationHistory.add(result.offset);
        
        if (i < 4) {
          await Future.delayed(const Duration(milliseconds: 500));
        }
      }

      // Calcular estadísticas
      final offsets = results.map((r) => r.offset).toList();
      _currentOffset = offsets.reduce((a, b) => a + b) / offsets.length;
      _currentRtt = results.map((r) => r.rtt).reduce((a, b) => a + b) / results.length;
      
      // Calcular precisión (desviación estándar)
      final mean = _currentOffset!;
      final variance = offsets
          .map((o) => (o - mean) * (o - mean))
          .reduce((a, b) => a + b) / offsets.length;
      _precision = variance;

      _isCalibrating = false;
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      _isCalibrating = false;
      notifyListeners();
    }
  }

  /// Obtiene el estado de sincronización actual
  Map<String, dynamic> getSyncStatus() {
    return _syncEngine.getSyncStatus();
  }

  /// Ajusta manualmente el offset (útil para compensación de latencia de audio)
  void adjustOffset(double adjustment) {
    final currentOffset = _clockSync.getOffset();
    _clockSync.updateOffset(currentOffset + adjustment);
    _currentOffset = _clockSync.getOffset();
    notifyListeners();
  }

  /// Resetea la calibración
  void reset() {
    _clockSync.reset();
    _currentOffset = null;
    _currentRtt = null;
    _precision = null;
    _calibrationHistory.clear();
    notifyListeners();
  }
}


