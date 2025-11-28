import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../core/models/room.dart';
import '../../core/models/participant.dart';
import '../../core/services/room_service.dart';
import '../../core/services/leader_service.dart';
import '../../core/services/foreground_service.dart';
import '../../core/services/user_service.dart';
import '../../engine/sync_engine.dart';
import '../../core/services/audio_service.dart';
import '../../core/utils/logger.dart';
import '../../core/models/playback_config.dart';

class RoomViewModel extends ChangeNotifier {
  final Room _room;
  final RoomService _roomService;
  final LeaderService _leaderService;
  final SyncEngine _syncEngine;
  final AudioService _audioService;
  final UserService _userService;
  RoomPlaybackConfig _roomConfig;
  ParticipantPreferences _personalPreferences;
  bool _hasBroadcastInitialConfig = false;

  List<Participant> _participants = [];
  bool _isPlaying = false;
  int _bpm = 120;
  String _meter = '4/4';
  double? _averageLatency;
  String? _error;
  double? _syncOffset;
  double? _syncPrecision;
  bool _isSynced = false;
  final Logger _logger = Logger('RoomViewModel');

  RoomViewModel({
    required Room room,
    required RoomService roomService,
    required LeaderService leaderService,
    required SyncEngine syncEngine,
    required AudioService audioService,
    required UserService userService,
  })  : _room = room,
        _roomService = roomService,
        _leaderService = leaderService,
        _syncEngine = syncEngine,
        _audioService = audioService,
        _userService = userService,
        _roomConfig = room.playbackConfig,
        _personalPreferences = ParticipantPreferences.empty() {
    _personalPreferences = room.participantPreferences[
          _roomService.currentParticipantId ?? ''
        ] ??
        ParticipantPreferences.empty();
    _syncEngine.scheduler.setTimingMode(_roomConfig.timingMode);
    _logger.info('Inicializando RoomViewModel para sala: ${room.code}');
    _logger.info('Room recibido - leaderId: ${room.leaderId}, adminId: ${room.adminId}');
    
    // Cargar participantes primero
    _loadParticipants();
    
    // Asegurar que el participante actual esté en la lista
    final currentParticipantId = _roomService.currentParticipantId ?? _userService.getUserId();
    if (currentParticipantId != null) {
      // Verificar si el participante actual ya está en la lista
      final isInList = _participants.any((p) => p.id == currentParticipantId);
      
      if (!isInList) {
        // Determinar si es leader o admin
        final isLeader = room.leaderId == currentParticipantId;
        final isAdmin = room.adminId == currentParticipantId;
        
        // Si el room tiene leaderId/adminId y coincide, o si está en participantIds, agregarlo
        // También agregarlo si no hay leaderId/adminId (caso de unirse a sala)
        if (isLeader || isAdmin || room.participantIds.contains(currentParticipantId) || 
            (room.leaderId == null && room.adminId == null)) {
          final userName = _userService.getUserName() ?? (isLeader || isAdmin ? 'Host' : 'Participant');
          final participant = Participant(
            id: currentParticipantId,
            name: userName,
            status: ParticipantStatus.connected,
            joinedAt: DateTime.now(),
            isLeader: isLeader,
            isAdmin: isAdmin,
          );
          _roomService.addParticipant(participant);
          _loadParticipants();
          _logger.info('Participante agregado a la lista: $userName (leader: $isLeader, admin: $isAdmin)');
        }
      }
    }
    
    // Configurar leader basado en los participantes y el room
    // Usar un pequeño delay para asegurar que todo esté inicializado
    Future.microtask(() {
      try {
        _checkAndSetLeader();
        notifyListeners();
      } catch (e) {
        _logger.warning('Error en _checkAndSetLeader: $e');
        _error = 'Error al configurar leader: $e';
        notifyListeners();
      }
    });
    // Inicializar servicios
    _initializeAudio();
    _setupSyncEngine();
    _applyAudioPreferences();
  }

  /// Verifica y configura el leader basado en los participantes
  void _checkAndSetLeader() {
    final currentParticipantId = _roomService.currentParticipantId ?? _userService.getUserId();
    if (currentParticipantId == null) {
      _logger.warning('No hay currentParticipantId para verificar leader');
      return;
    }

    _logger.info('Verificando leader - currentParticipantId: $currentParticipantId');
    _logger.info('Room leaderId: ${_room.leaderId}, adminId: ${_room.adminId}');
    _logger.info('Participantes: ${_participants.length}');

    // Primero verificar desde el room (más confiable)
    if (_room.leaderId != null && _room.leaderId == currentParticipantId) {
      _logger.info('Configurando como leader desde room (leaderId)');
      _leaderService.setAsLeader(currentParticipantId);
      notifyListeners();
      return;
    }
    
    if (_room.adminId != null && _room.adminId == currentParticipantId) {
      _logger.info('Configurando como leader desde room (adminId)');
      _leaderService.setAsLeader(currentParticipantId);
      notifyListeners();
      return;
    }

    // Si no está en el room, buscar en la lista de participantes
    if (_participants.isNotEmpty) {
      try {
        final currentParticipant = _participants.firstWhere(
          (p) => p.id == currentParticipantId,
        );

        _logger.info('Participante encontrado - isLeader: ${currentParticipant.isLeader}, isAdmin: ${currentParticipant.isAdmin}');

        // Si el participante actual es leader o admin, configurar LeaderService
        if (currentParticipant.isLeader || currentParticipant.isAdmin) {
          _logger.info('Configurando como leader desde participantes');
          _leaderService.setAsLeader(currentParticipantId);
          notifyListeners();
        } else {
          _logger.info('Participante no es leader ni admin (modo participante normal)');
          // Asegurar que no está configurado como leader
          if (_leaderService.isLeader && _leaderService.currentLeaderId != currentParticipantId) {
            // Ya hay otro leader, está bien
          } else if (_leaderService.isLeader) {
            // Este participante estaba como leader pero no debería serlo
            _leaderService.reset();
          }
        }
      } catch (e) {
        _logger.warning('Participante no encontrado en lista: $e');
        // Si no está en la lista, no es leader
        if (_leaderService.isLeader) {
          _leaderService.reset();
        }
      }
    } else {
      _logger.warning('Lista de participantes vacía');
      // Si no hay participantes y no hay leaderId/adminId en el room, no configurar leader
      if (_room.leaderId == null && _room.adminId == null) {
        _logger.info('Room sin leader definido, esperando información del servidor');
      }
    if (_leaderService.isLeader && !_hasBroadcastInitialConfig) {
      _syncEngine.broadcastPlaybackConfig(_roomConfig);
      _hasBroadcastInitialConfig = true;
    } else if (!_leaderService.isLeader) {
      _hasBroadcastInitialConfig = false;
    }
    }
  }

  /// Inicializa el servicio de audio
  Future<void> _initializeAudio() async {
    try {
      await _audioService.initialize();
    } catch (e) {
      // Error al inicializar audio, pero no crashear la app
      _error = 'Error al inicializar audio: $e';
      notifyListeners();
    }
  }

  Room get room => _room;
  List<Participant> get participants => _participants;
  bool get isPlaying => _isPlaying;
  int get bpm => _bpm;
  String get meter => _meter;
  double? get averageLatency => _averageLatency;
  String? get error => _error;
  bool get isLeader => _leaderService.isLeader;
  double? get syncOffset => _syncOffset;
  double? get syncPrecision => _syncPrecision;
  bool get isSynced => _isSynced;
  RoomPlaybackConfig get playbackConfig => _roomConfig;
  ParticipantPreferences get personalPreferences => _personalPreferences;
  double get currentVolume => _audioService.volume;

  SoundProfile get effectiveAccentSound =>
      _personalPreferences.accentOverride ?? _roomConfig.accentSound;

  SoundProfile get effectivePulseSound =>
      _personalPreferences.pulseOverride ?? _roomConfig.pulseSound;

  void _loadParticipants() {
    _participants = _roomService.getParticipants();
    _logger.info('Participantes cargados: ${_participants.length}');
    
    // Si la lista está vacía, intentar agregar el participante actual
    if (_participants.isEmpty) {
      final currentParticipantId = _roomService.currentParticipantId ?? _userService.getUserId();
      if (currentParticipantId != null) {
        final isLeader = _room.leaderId != null && _room.leaderId == currentParticipantId;
        final isAdmin = _room.adminId != null && _room.adminId == currentParticipantId;
        
        // Agregar participante si:
        // 1. Es leader o admin según el room
        // 2. Está en la lista de participantIds del room
        // 3. El room no tiene leaderId/adminId (caso de unirse a sala nueva)
        if (isLeader || isAdmin || _room.participantIds.contains(currentParticipantId) ||
            (_room.leaderId == null && _room.adminId == null)) {
          final userName = _userService.getUserName() ?? (isLeader || isAdmin ? 'Host' : 'Participant');
          final participant = Participant(
            id: currentParticipantId,
            name: userName,
            status: ParticipantStatus.connected,
            joinedAt: DateTime.now(),
            isLeader: isLeader,
            isAdmin: isAdmin,
          );
          _roomService.addParticipant(participant);
          _participants = _roomService.getParticipants();
          _logger.info('Participante agregado después de verificar: $userName (leader: $isLeader, admin: $isAdmin)');
        }
      }
    }
    
    for (final p in _participants) {
      _logger.info('  - ${p.name} (${p.id}): leader=${p.isLeader}, admin=${p.isAdmin}');
    }
    notifyListeners();
  }

  void _setupSyncEngine() {
    // Inicializar sync engine con manejo de errores
    _syncEngine.initialize().then((_) {
      _updateSyncStatus();
      // Actualizar estado de sincronización periódicamente
      Timer.periodic(const Duration(seconds: 5), (_) {
        _updateSyncStatus();
      });
    }).catchError((e) {
      _logger.warning('Error al inicializar sync engine: $e');
      _error = 'Error al inicializar sincronización: $e';
      notifyListeners();
    });

    // Escuchar mensajes de red para actualizar participantes
    _syncEngine.scheduler; // Acceder al network service a través del sync engine
    _setupNetworkListener();

    _syncEngine.syncEvents.listen((event) {
      switch (event.type) {
        case SyncEventType.connected:
          // Manejar participantes que se unen
          if (event.data is Map) {
            final data = event.data as Map<String, dynamic>;
            if (data.containsKey('participants')) {
              // Lista completa de participantes
              final participants = data['participants'] as List;
              for (final pData in participants) {
                final pMap = pData as Map<String, dynamic>;
                final participant = Participant(
                  id: pMap['id'] as String,
                  name: pMap['name'] as String? ?? 'Participant',
                  status: ParticipantStatus.connected,
                  joinedAt: DateTime.now(),
                  isLeader: pMap['is_leader'] as bool? ?? false,
                  isAdmin: pMap['is_admin'] as bool? ?? false,
                );
                _roomService.addParticipant(participant);
              }
            } else if (data.containsKey('participant_id')) {
              // Un participante se unió
              final participant = Participant(
                id: data['participant_id'] as String,
                name: data['name'] as String? ?? 'Participant',
                status: ParticipantStatus.connected,
                joinedAt: DateTime.now(),
                isLeader: data['is_leader'] as bool? ?? false,
                isAdmin: data['is_admin'] as bool? ?? false,
              );
              _roomService.addParticipant(participant);
            }
          }
          _loadParticipants();
          _checkAndSetLeader(); // Verificar leader después de actualizar participantes
          _updateSyncStatus();
          notifyListeners();
          break;
        case SyncEventType.disconnected:
          _isPlaying = false;
          if (event.data is Map) {
            final data = event.data as Map<String, dynamic>;
            final participantId = data['participant_id'] as String?;
            if (participantId != null) {
              _roomService.updateParticipantStatus(
                participantId,
                ParticipantStatus.disconnected,
              );
              _loadParticipants();
            }
          }
          notifyListeners();
          break;
        case SyncEventType.beatScheduled:
          // Beat programado
          break;
        case SyncEventType.tempoUpdated:
          _bpm = event.data as int;
          notifyListeners();
          break;
        case SyncEventType.leaderChanged:
          final newLeaderId = event.data as String?;
          if (newLeaderId != null) {
            final currentParticipantId = _roomService.currentParticipantId;
            // Si el nuevo leader es el participante actual, configurarlo como leader
            if (newLeaderId == currentParticipantId) {
              _leaderService.setAsLeader(newLeaderId);
            } else {
            _leaderService.setLeader(newLeaderId);
            }
            // Actualizar participantes
            for (final p in _participants) {
              if (p.id == newLeaderId) {
                _roomService.updateParticipantStatus(
                  p.id,
                  ParticipantStatus.connected,
                );
              }
            }
          }
          _loadParticipants();
          _checkAndSetLeader(); // Verificar leader después de cambio
          notifyListeners();
          break;
        case SyncEventType.configUpdated:
          final config = event.data as RoomPlaybackConfig;
          _roomConfig = config;
          _roomService.setRoomPlaybackConfig(config);
          _syncEngine.scheduler.setTimingMode(config.timingMode);
          _applyAudioPreferences();
          notifyListeners();
          break;
        case SyncEventType.preferencesUpdated:
          if (event.data is Map) {
            final data = event.data as Map<String, dynamic>;
            final participantId = data['participant_id'] as String?;
            final prefs = data['preferences'] as ParticipantPreferences?;
            if (participantId != null && prefs != null) {
              _roomService.updateParticipantPreferences(
                participantId,
                prefs,
              );
              if (participantId == _roomService.currentParticipantId) {
                _personalPreferences = prefs;
                _applyAudioPreferences();
              }
            }
          }
          notifyListeners();
          break;
        case SyncEventType.syncError:
          _error = event.data.toString();
          notifyListeners();
          break;
      }
    });

    // Escuchar beats y reproducir audio
    _syncEngine.scheduler.beatEvents.listen((beatEvent) {
      _audioService.playClick(beatEvent.beatIndex, beatEvent.isAccent);
    });
  }

  void updatePersonalPreferences(ParticipantPreferences preferences) {
    if (!_roomConfig.allowPersonalPreferences && !isLeader) {
      _error = 'El leader ha deshabilitado las preferencias personales.';
      notifyListeners();
      return;
    }
    _personalPreferences = preferences;
    final participantId = _roomService.currentParticipantId;
    if (participantId != null) {
      _roomService.updateParticipantPreferences(participantId, preferences);
      _syncEngine.sendPreferencesUpdate(participantId, preferences);
    }
    _applyAudioPreferences();
    notifyListeners();
  }

  void updateRoomPlaybackConfig(RoomPlaybackConfig config) {
    if (!isLeader) return;
    _roomConfig = config;
    _roomService.setRoomPlaybackConfig(config);
    _syncEngine.scheduler.setTimingMode(config.timingMode);
    _syncEngine.broadcastPlaybackConfig(config);
    _hasBroadcastInitialConfig = true;
    _applyAudioPreferences();
    notifyListeners();
  }

  void _applyAudioPreferences() {
    _audioService.configureSoundProfiles(
      accent: effectiveAccentSound,
      pulse: effectivePulseSound,
    );
    final masterVolume = _personalPreferences.masterVolume ?? 1.0;
    _audioService.setVolume(masterVolume.clamp(0.0, 1.2));
    final mode =
        _personalPreferences.audioModeOverride ?? _roomConfig.audioMode;
    unawaited(_audioService.setAudioMode(mode));
  }

  void _setupNetworkListener() {
    // Los mensajes de red se manejan a través del SyncEngine
    // El leader ya está configurado en el constructor
  }

  void _updateSyncStatus() {
    final status = _syncEngine.getSyncStatus();
    _isSynced = status['is_synced'] as bool;
    _syncOffset = (status['offset'] as double?) ?? 0.0;
    _syncPrecision = status['precision'] as double?;
    notifyListeners();
  }

  void startMetronome() {
    // Verificar leader antes de iniciar
    _checkAndSetLeader();
    
    _logger.info('Intentando iniciar metrónomo - isLeader: $isLeader');
    
    if (!isLeader) {
      final currentId = _roomService.currentParticipantId;
      final leaderId = _room.leaderId ?? _room.adminId;
      _error = 'Solo el leader puede iniciar el metrónomo. Tu ID: $currentId, Leader ID: $leaderId';
      _logger.warning(_error!);
      notifyListeners();
      return;
    }

    // Iniciar foreground service solo cuando se reproduce (Android)
    ForegroundService.start();

    // Inicializar sync engine si no está inicializado
    _syncEngine.initialize().then((_) {
      try {
      // Usar tiempo de internet coordinado (el método ya calcula el tiempo absoluto)
      _syncEngine.startMetronome(_bpm, _meter, countInMs: 3000);
      _isPlaying = true;
        _error = null;
        notifyListeners();
      } catch (e) {
        _error = 'Error al iniciar metrónomo: $e';
        _isPlaying = false;
        notifyListeners();
      }
    }).catchError((e) {
      _error = 'Error al inicializar sync engine: $e';
      _isPlaying = false;
      notifyListeners();
    });
  }

  void stopMetronome() {
    _syncEngine.stopMetronome();
    _isPlaying = false;
    
    // Detener foreground service cuando se detiene (Android)
    ForegroundService.stop();
    
    notifyListeners();
  }

  void updateBpm(int newBpm) {
    if (newBpm < 30 || newBpm > 300) return;
    _bpm = newBpm;
    if (isLeader && _isPlaying) {
      _syncEngine.updateTempo(newBpm);
    }
    notifyListeners();
  }

  void updateMeter(String newMeter) {
    _meter = newMeter;
    notifyListeners();
  }

  void updateVolume(double volume) {
    _audioService.setVolume(volume);
  }

  Future<void> leaveRoom() async {
    try {
      // Detener metrónomo si está reproduciendo
      if (_isPlaying) {
        stopMetronome();
      }
      
      // Resetear leader service
      _leaderService.reset();
      _hasBroadcastInitialConfig = false;
      
      // Dispose de servicios
    _syncEngine.dispose();
    await _audioService.dispose();
    await _roomService.leaveRoom();
    } catch (e) {
      // Error al salir, pero continuar
    }
  }

  @override
  void dispose() {
    leaveRoom();
    super.dispose();
  }
}

