import 'dart:async';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import 'package:ntp/ntp.dart';
import '../models/time_sync.dart';
import '../utils/time_utils.dart';
import '../utils/logger.dart';

class ClockSyncService {
  double _offset = 0.0;
  final List<double> _offsetHistory = [];
  Timer? _syncTimer;
  static const int maxHistorySize = 20;
  static const String defaultTimeServer = 'https://worldtimeapi.org/api/timezone/UTC';
  static const int syncIntervalSeconds = 30; // Sincronizar cada 30 segundos
  bool _isSyncing = false;
  final Logger _logger = Logger('ClockSyncService');

  /// Sincroniza con tiempo de internet usando NTP (múltiples mediciones)
  Future<TimeSyncResult> syncWithInternet({int samples = 3}) async {
    if (_isSyncing) {
      return TimeSyncResult(
        offset: _offset,
        rtt: 0.0,
        serverTimeMs: TimeUtils.now(),
        localTimeMs: TimeUtils.now(),
      );
    }

    _isSyncing = true;
    final List<TimeSyncResult> results = [];

    try {
      // Realizar múltiples mediciones para mayor precisión
      for (int i = 0; i < samples; i++) {
        try {
          final ntp = await NTP.now();
          final localTime = DateTime.now();
          final serverTimeMs = ntp.millisecondsSinceEpoch;
          final localTimeMs = localTime.millisecondsSinceEpoch;
          final rtt = 0.0; // NTP library doesn't expose delay in this version

          // Calcular offset considerando RTT: offset = serverTime - localTime - RTT/2
          final offset = (serverTimeMs - localTimeMs - (rtt / 2)).toDouble();
          
          results.add(TimeSyncResult(
            offset: offset,
            rtt: rtt,
            serverTimeMs: serverTimeMs,
            localTimeMs: localTimeMs,
          ));
          
          // Pequeña pausa entre mediciones
          if (i < samples - 1) {
            await Future.delayed(const Duration(milliseconds: 100));
          }
        } catch (e) {
          // Continuar con siguiente muestra
        }
      }

      if (results.isEmpty) {
        // Fallback a HTTP time si todas las muestras NTP fallan
        _isSyncing = false;
        return await syncWithHttpTime();
      }

      // Calcular promedio de offsets, dando más peso a mediciones con menor RTT
      double totalWeightedOffset = 0.0;
      double totalWeight = 0.0;
      double avgRtt = 0.0;

      for (final result in results) {
        // Peso inversamente proporcional al RTT (menor RTT = mayor peso)
        final weight = 1.0 / (result.rtt + 1.0);
        totalWeightedOffset += result.offset * weight;
        totalWeight += weight;
        avgRtt += result.rtt;
      }

      final finalOffset = totalWeightedOffset / totalWeight;
      avgRtt = avgRtt / results.length;

      updateOffset(finalOffset);

      _isSyncing = false;
      return TimeSyncResult(
        offset: finalOffset,
        rtt: avgRtt,
        serverTimeMs: TimeUtils.now() + finalOffset.toInt(),
        localTimeMs: TimeUtils.now(),
      );
    } catch (e) {
      _isSyncing = false;
      // Fallback a HTTP time
      return await syncWithHttpTime();
    }
  }

  /// Sincroniza con tiempo de internet usando HTTP time (múltiples servidores)
  Future<TimeSyncResult> syncWithHttpTime({String? serverUrl, int samples = 3}) async {
    final List<String> timeServers = [
      serverUrl ?? defaultTimeServer,
      'https://timeapi.io/api/Time/current/zone?timeZone=UTC',
      'http://worldclockapi.com/api/json/utc/now',
    ];

    final List<TimeSyncResult> results = [];

    for (final url in timeServers.take(samples)) {
      try {
        final startTime = DateTime.now();
        final response = await http.get(Uri.parse(url));
        final endTime = DateTime.now();
        final rtt = endTime.difference(startTime).inMilliseconds.toDouble();
        
        if (response.statusCode == 200) {
          final json = response.body;
          int? serverTimeMs;
          
          // Intentar diferentes formatos de respuesta
          // Formato worldtimeapi.org
          var unixtimeMatch = RegExp(r'"unixtime":(\d+)').firstMatch(json);
          if (unixtimeMatch != null) {
            final serverTimeSeconds = int.parse(unixtimeMatch.group(1)!);
            serverTimeMs = serverTimeSeconds * 1000;
          } else {
            // Formato timeapi.io
            unixtimeMatch = RegExp(r'"dateTime":"([^"]+)"').firstMatch(json);
            if (unixtimeMatch != null) {
              try {
                final dateTime = DateTime.parse(unixtimeMatch.group(1)!);
                serverTimeMs = dateTime.millisecondsSinceEpoch;
              } catch (e) {
                // Error parsing
              }
            }
          }

          if (serverTimeMs != null) {
            final localTimeMs = startTime.millisecondsSinceEpoch;
            // Usar el tiempo medio entre start y end para mayor precisión
            final midTime = startTime.millisecondsSinceEpoch + (rtt / 2).round();
            final offset = (serverTimeMs - midTime).toDouble();

            results.add(TimeSyncResult(
              offset: offset,
              rtt: rtt,
              serverTimeMs: serverTimeMs,
              localTimeMs: localTimeMs,
            ));
          }
        }
      } catch (e) {
        _logger.debug('Error con servidor de tiempo $url', e);
        // Continuar con siguiente servidor
      }
    }

    if (results.isEmpty) {
      // Fallback: usar tiempo local con offset 0
      final localTimeMs = DateTime.now().millisecondsSinceEpoch;
      return TimeSyncResult(
        offset: 0.0,
        rtt: 0.0,
        serverTimeMs: localTimeMs,
        localTimeMs: localTimeMs,
      );
    }

    // Calcular promedio ponderado por RTT
    double totalWeightedOffset = 0.0;
    double totalWeight = 0.0;
    double avgRtt = 0.0;

    for (final result in results) {
      final weight = 1.0 / (result.rtt + 1.0);
      totalWeightedOffset += result.offset * weight;
      totalWeight += weight;
      avgRtt += result.rtt;
    }

    final finalOffset = totalWeightedOffset / totalWeight;
    avgRtt = avgRtt / results.length;

    updateOffset(finalOffset);

    return TimeSyncResult(
      offset: finalOffset,
      rtt: avgRtt,
      serverTimeMs: TimeUtils.now() + finalOffset.toInt(),
      localTimeMs: TimeUtils.now(),
    );
  }

  /// Sincroniza con el leader usando ping-pong
  Future<PingPongResult> syncWithLeader(
    String leaderId,
    Future<PingPongResult> Function(int t1) sendPing,
  ) async {
    final t1 = TimeUtils.now();
    final result = await sendPing(t1);
    updateOffset(result.estimatedOffset);
    return result;
  }

  /// Obtiene el offset actual
  double getOffset() {
    return _offset;
  }

  /// Convierte tiempo del servidor a tiempo local
  int toLocalTime(int serverTimeMs) {
    return TimeUtils.toLocalTime(serverTimeMs, _offset);
  }

  /// Convierte tiempo local a tiempo del servidor
  int toServerTime(int localTimeMs) {
    return TimeUtils.toServerTime(localTimeMs, _offset);
  }

  /// Actualiza el offset con un nuevo valor
  void updateOffset(double newOffset) {
    _offsetHistory.add(newOffset);
    if (_offsetHistory.length > maxHistorySize) {
      _offsetHistory.removeAt(0);
    }
    
    // Calcular promedio móvil para suavizar variaciones
    if (_offsetHistory.length > 1) {
      final sum = _offsetHistory.reduce((a, b) => a + b);
      _offset = sum / _offsetHistory.length;
    } else {
      _offset = newOffset;
    }
  }

  /// Inicia sincronización periódica automática
  void startPeriodicSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(
      const Duration(seconds: syncIntervalSeconds),
      (_) => syncWithInternet(),
    );
  }

  /// Detiene la sincronización periódica
  void stopPeriodicSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  /// Obtiene el tiempo actual sincronizado (tiempo de internet)
  int getSyncedTime() {
    return TimeUtils.now() + _offset.toInt();
  }

  /// Verifica si está sincronizado (offset reciente y pequeño)
  bool get isSynced {
    if (_offsetHistory.isEmpty) return false;
    final recentOffset = _offsetHistory.last;
    return recentOffset.abs() < 1000; // Offset menor a 1 segundo
  }

  /// Obtiene la precisión estimada (desviación estándar de offsets)
  double getEstimatedPrecision() {
    if (_offsetHistory.length < 2) return double.infinity;
    
    final mean = _offsetHistory.reduce((a, b) => a + b) / _offsetHistory.length;
    final variance = _offsetHistory
        .map((o) => (o - mean) * (o - mean))
        .reduce((a, b) => a + b) / _offsetHistory.length;
    return math.sqrt(variance); // Desviación estándar, no varianza
  }

  /// Resetea el offset
  void reset() {
    stopPeriodicSync();
    _offset = 0.0;
    _offsetHistory.clear();
  }

  /// Dispose
  void dispose() {
    stopPeriodicSync();
  }
}

