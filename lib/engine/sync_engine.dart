import 'dart:async';
import '../core/services/clock_sync_service.dart';
import '../core/services/network_service.dart';
import '../core/services/leader_service.dart';
import '../core/models/sync_message.dart';
import '../core/models/beat_schedule.dart';
import '../core/utils/time_utils.dart';
import '../core/utils/logger.dart';
import '../core/models/playback_config.dart';
import 'beat_scheduler.dart';

enum SyncEventType {
  connected,
  disconnected,
  beatScheduled,
  tempoUpdated,
  leaderChanged,
  syncError,
  configUpdated,
  preferencesUpdated,
}

class SyncEvent {
  final SyncEventType type;
  final dynamic data;

  SyncEvent({required this.type, this.data});
}

class SyncEngine {
  final ClockSyncService _clockSync;
  final BeatScheduler _scheduler;
  final NetworkService _network;
  final LeaderService _leader;
  final StreamController<SyncEvent> _eventController =
      StreamController<SyncEvent>.broadcast();
  StreamSubscription? _messageSubscription;
  bool _initialized = false;
  final Logger _logger = Logger('SyncEngine');

  SyncEngine({
    required ClockSyncService clockSync,
    required BeatScheduler scheduler,
    required NetworkService network,
    required LeaderService leader,
  })  : _clockSync = clockSync,
        _scheduler = scheduler,
        _network = network,
        _leader = leader;

  /// Inicializa el motor de sincronización
  Future<void> initialize() async {
    if (_initialized) return;

    // Sincronizar reloj con internet (múltiples muestras para precisión)
    try {
      final result = await _clockSync.syncWithInternet(samples: 5);
      print('Sincronización inicial: offset=${result.offset}ms, RTT=${result.rtt}ms');
    } catch (e) {
      // Fallback a HTTP time
      final result = await _clockSync.syncWithHttpTime(samples: 3);
      print('Sincronización HTTP: offset=${result.offset}ms, RTT=${result.rtt}ms');
    }

    // Iniciar sincronización periódica para mantener precisión
    _clockSync.startPeriodicSync();

    // Escuchar mensajes de red
    _messageSubscription = _network.incomingMessages.listen(_handleMessage);

    _initialized = true;
    _eventController.add(SyncEvent(type: SyncEventType.connected));
  }

  /// Se une a una sala
  Future<void> joinRoom(String roomId) async {
    await _network.joinRoom(roomId);
  }

  /// Maneja mensajes entrantes
  void _handleMessage(SyncMessage message) {
    switch (message.type) {
      case 'schedule_beats':
        _handleScheduleBeats(message);
        break;
      case 'tempo_update':
        _handleTempoUpdate(message);
        break;
      case 'ping':
        _handlePing(message);
        break;
      case 'pong':
        _handlePong(message);
        break;
      case 'time_query':
        _handleTimeQuery(message);
        break;
      case 'time_response':
        _handleTimeResponse(message);
        break;
      case 'leader_handoff':
        _handleLeaderHandoff(message);
        break;
      case 'room_update':
        _handleRoomUpdate(message);
        break;
      case 'participant_joined':
        _handleParticipantJoined(message);
        break;
      case 'participant_left':
        _handleParticipantLeft(message);
        break;
      case 'participant_list':
        _handleParticipantList(message);
        break;
      case 'playback_config':
        _handlePlaybackConfig(message);
        break;
      case 'preferences_update':
        _handlePreferencesUpdate(message);
        break;
      default:
        // Mensaje desconocido
        break;
    }
  }

  /// Maneja schedule_beats
  void _handleScheduleBeats(SyncMessage message) {
    try {
      final schedule = BeatSchedule.fromJson(message.payload);
      final localStartTime = _clockSync.toLocalTime(schedule.startTimeMs);
      
      // Ajustar schedule con tiempo local
      final adjustedSchedule = BeatSchedule(
        id: schedule.id,
        bpm: schedule.bpm,
        meter: schedule.meter,
        startTimeMs: localStartTime,
        intervalMs: schedule.intervalMs,
        count: schedule.count,
        accentPattern: schedule.accentPattern,
      );

      _scheduler.scheduleBeats(adjustedSchedule);
      _eventController.add(
        SyncEvent(type: SyncEventType.beatScheduled, data: adjustedSchedule),
      );
    } catch (e, stackTrace) {
      _logger.error('Error al manejar schedule_beats', e, stackTrace);
      _eventController.add(
        SyncEvent(type: SyncEventType.syncError, data: e),
      );
    }
  }

  /// Maneja tempo_update
  void _handleTempoUpdate(SyncMessage message) {
    final bpm = message.payload['bpm'] as int;
    final updatedAtMs = message.payload['updated_at_ms'] as int;
    
    // Actualizar tempo del schedule actual si existe
    if (_scheduler.currentSchedule != null) {
      final schedule = _scheduler.currentSchedule!;
      final newIntervalMs = BeatSchedule.calculateIntervalMs(bpm);
      
      final newSchedule = BeatSchedule(
        id: schedule.id,
        bpm: bpm,
        meter: schedule.meter,
        startTimeMs: schedule.startTimeMs,
        intervalMs: newIntervalMs,
        count: schedule.count,
        accentPattern: schedule.accentPattern,
      );

      _scheduler.scheduleBeats(newSchedule);
      _eventController.add(
        SyncEvent(type: SyncEventType.tempoUpdated, data: bpm),
      );
    }
  }

  /// Maneja ping
  void _handlePing(SyncMessage message) {
    if (!_leader.isLeader) return;

    final t1 = message.payload['t1'] as int;
    final t2 = TimeUtils.now();
    final t3 = _clockSync.toServerTime(t2);

    // Responder con pong
    final pong = SyncMessage.pong(t1, t3);
    _network.sendMessage(pong);
  }

  /// Maneja pong
  void _handlePong(SyncMessage message) {
    final t1 = message.payload['t1'] as int;
    final t2 = message.payload['t2'] as int;
    final t4 = TimeUtils.now();

    // Calcular offset (simplificado)
    final offset = ((t2 - t1) + (t2 - t4)) / 2.0;
    _clockSync.updateOffset(offset.toDouble());
  }

  /// Maneja time_query
  void _handleTimeQuery(SyncMessage message) {
    if (!_leader.isLeader) return;

    final serverTime = _clockSync.toServerTime(TimeUtils.now());
    final response = SyncMessage.timeResponse(serverTime);
    _network.sendMessage(response);
  }

  /// Maneja time_response
  void _handleTimeResponse(SyncMessage message) {
    final serverTimeMs = message.payload['server_time_ms'] as int;
    final localTimeMs = TimeUtils.now();
    final offset = (serverTimeMs - localTimeMs).toDouble();
    _clockSync.updateOffset(offset);
  }

  /// Maneja leader_handoff
  void _handleLeaderHandoff(SyncMessage message) {
    final newLeaderId = message.payload['new_leader_id'] as String;
    _leader.setLeader(newLeaderId);
    _eventController.add(
      SyncEvent(type: SyncEventType.leaderChanged, data: newLeaderId),
    );
  }

  /// Maneja room_update
  void _handleRoomUpdate(SyncMessage message) {
    // Actualizar información de la sala
    // Implementación específica según necesidades
  }

  /// Maneja participant_joined
  void _handleParticipantJoined(SyncMessage message) {
    final participantId = message.payload['participant_id'] as String?;
    final name = message.payload['name'] as String?;
    final isLeader = message.payload['is_leader'] as bool? ?? false;
    final isAdmin = message.payload['is_admin'] as bool? ?? false;
    
    if (participantId != null) {
      _eventController.add(
        SyncEvent(
          type: SyncEventType.connected,
          data: {
            'participant_id': participantId,
            'name': name,
            'is_leader': isLeader,
            'is_admin': isAdmin,
          },
        ),
      );
    }
  }

  /// Maneja participant_left
  void _handleParticipantLeft(SyncMessage message) {
    final participantId = message.payload['participant_id'] as String?;
    if (participantId != null) {
      _eventController.add(
        SyncEvent(
          type: SyncEventType.disconnected,
          data: {'participant_id': participantId},
        ),
      );
    }
  }

  /// Maneja participant_list
  void _handleParticipantList(SyncMessage message) {
    final participants = message.payload['participants'] as List<dynamic>?;
    if (participants != null) {
      _eventController.add(
        SyncEvent(
          type: SyncEventType.connected,
          data: {'participants': participants},
        ),
      );
    }
  }

  void _handlePlaybackConfig(SyncMessage message) {
    final config = RoomPlaybackConfig.fromJson(message.payload);
    _scheduler.setTimingMode(config.timingMode);
    _eventController.add(
      SyncEvent(
        type: SyncEventType.configUpdated,
        data: config,
      ),
    );
  }

  void _handlePreferencesUpdate(SyncMessage message) {
    final participantId = message.payload['participant_id'] as String?;
    final preferences = message.payload['preferences'] as Map<String, dynamic>?;
    if (participantId == null || preferences == null) return;
    final parsed =
        ParticipantPreferences.fromJson(Map<String, dynamic>.from(preferences));
    _eventController.add(
      SyncEvent(
        type: SyncEventType.preferencesUpdated,
        data: {
          'participant_id': participantId,
          'preferences': parsed,
        },
      ),
    );
  }

  /// Programa beats (solo leader)
  void scheduleBeats(BeatSchedule schedule) {
    if (!_leader.isLeader) {
      throw Exception('Only leader can schedule beats');
    }

    // Usar tiempo de internet sincronizado (absoluto)
    // El schedule ya viene con tiempo local, lo convertimos a tiempo de internet
    final internetTime = _clockSync.getSyncedTime();
    final serverStartTime = schedule.startTimeMs > internetTime
        ? schedule.startTimeMs
        : internetTime + 3000; // Si es pasado, programar 3 segundos en el futuro

    final serverSchedule = BeatSchedule(
      id: schedule.id,
      bpm: schedule.bpm,
      meter: schedule.meter,
      startTimeMs: serverStartTime, // Tiempo absoluto de internet
      intervalMs: schedule.intervalMs,
      count: schedule.count,
      accentPattern: schedule.accentPattern,
    );

    // Programar localmente usando tiempo local ajustado
    final localStartTime = _clockSync.toLocalTime(serverStartTime);
    final localSchedule = BeatSchedule(
      id: schedule.id,
      bpm: schedule.bpm,
      meter: schedule.meter,
      startTimeMs: localStartTime,
      intervalMs: schedule.intervalMs,
      count: schedule.count,
      accentPattern: schedule.accentPattern,
    );
    _scheduler.scheduleBeats(localSchedule);

    // Enviar a otros participantes con tiempo absoluto de internet
    final message = SyncMessage.scheduleBeats(serverSchedule.toJson());
    _network.sendMessage(message);
  }

  /// Inicia el metrónomo (solo leader)
  /// Usa tiempo de internet absoluto para máxima precisión
  void startMetronome(int bpm, String meter, {int count = 256, int countInMs = 3000}) {
    if (!_leader.isLeader) {
      throw Exception('Only leader can start metronome');
    }

    // Obtener tiempo de internet sincronizado actual
    final nowInternet = _clockSync.getSyncedTime();
    // Programar inicio en el futuro (count-in)
    final startTimeInternet = nowInternet + countInMs;

    final intervalMs = BeatSchedule.calculateIntervalMs(bpm);
    final accentPattern = BeatSchedule.parseMeter(meter);
    final schedule = BeatSchedule(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      bpm: bpm,
      meter: meter,
      startTimeMs: startTimeInternet, // Tiempo absoluto de internet
      intervalMs: intervalMs,
      count: count,
      accentPattern: accentPattern,
    );

    scheduleBeats(schedule);
  }

  /// Detiene el metrónomo
  void stopMetronome() {
    _scheduler.cancelAll();
  }

  /// Actualiza el tempo (solo leader)
  void updateTempo(int bpm) {
    if (!_leader.isLeader) {
      throw Exception('Only leader can update tempo');
    }

    final message = SyncMessage.tempoUpdate(bpm, TimeUtils.now());
    _network.sendMessage(message);
    _handleTempoUpdate(message);
  }

  /// Stream de eventos de sincronización
  Stream<SyncEvent> get syncEvents => _eventController.stream;

  /// Obtiene el scheduler
  BeatScheduler get scheduler => _scheduler;

  /// Obtiene el estado de sincronización
  Map<String, dynamic> getSyncStatus() {
    return {
      'is_synced': _clockSync.isSynced,
      'offset': _clockSync.getOffset(),
      'precision': _clockSync.getEstimatedPrecision(),
      'synced_time': _clockSync.getSyncedTime(),
      'local_time': TimeUtils.now(),
    };
  }

  /// Dispose
  void dispose() {
    _clockSync.stopPeriodicSync();
    _messageSubscription?.cancel();
    _scheduler.dispose();
    _eventController.close();
    _initialized = false;
  }

  void broadcastPlaybackConfig(RoomPlaybackConfig config) {
    final message = SyncMessage.playbackConfigUpdate(config.toJson());
    _network.sendMessage(message);
    _scheduler.setTimingMode(config.timingMode);
    _eventController.add(
      SyncEvent(type: SyncEventType.configUpdated, data: config),
    );
  }

  void sendPreferencesUpdate(
    String participantId,
    ParticipantPreferences preferences,
  ) {
    final message = SyncMessage.preferencesUpdate(
      participantId,
      preferences.toJson(),
    );
    _network.sendMessage(message);
    _eventController.add(
      SyncEvent(
        type: SyncEventType.preferencesUpdated,
        data: {
          'participant_id': participantId,
          'preferences': preferences,
        },
      ),
    );
  }
}

