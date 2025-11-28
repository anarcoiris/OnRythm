import 'package:uuid/uuid.dart';
import '../models/room.dart';
import '../models/participant.dart';
import '../models/sync_message.dart';
import 'network_service.dart';
import 'user_service.dart';
import '../models/playback_config.dart';

class RoomService {
  final NetworkService _networkService;
  final UserService _userService;
  final Uuid _uuid = const Uuid();
  Room? _currentRoom;
  final List<Participant> _participants = [];
  String? _currentParticipantId;
  final Map<String, ParticipantPreferences> _participantPreferences = {};
  RoomPlaybackConfig _pendingPlaybackConfig = RoomPlaybackConfig.defaults();

  RoomService(this._networkService, this._userService);

  /// Crea una nueva sala
  Future<Room> createRoom({String? name, RoomPlaybackConfig? playbackConfig}) async {
    // Asegurar que UserService esté inicializado
    if (!_userService.isInitialized) {
      await _userService.initialize();
    }

    final roomId = await _networkService.createRoom();
    final code = _generateRoomCode();
    
    // Usar ID persistente del usuario
    _currentParticipantId = _userService.getUserId();
    
    // Usar nombre proporcionado, o el nombre guardado, o un valor por defecto
    final userName = name?.trim() ?? 
                     _userService.getUserName() ?? 
                     'Host';
    
    // Si se proporciona un nombre nuevo, guardarlo
    if (name != null && name.trim().isNotEmpty) {
      await _userService.setUserName(name.trim());
    }
    
    // El creador es admin y leader
    final creator = Participant(
      id: _currentParticipantId!,
      name: userName,
      status: ParticipantStatus.connected,
      joinedAt: DateTime.now(),
      isLeader: true,
      isAdmin: true, // El creador es siempre admin
    );
    
    _currentRoom = Room(
      id: roomId,
      code: code,
      name: name,
      createdAt: DateTime.now(),
      participantIds: [creator.id],
      leaderId: creator.id,
      adminId: creator.id, // El creador es el admin
      playbackConfig: playbackConfig ?? RoomPlaybackConfig.defaults(),
      participantPreferences: {
        creator.id: ParticipantPreferences.empty(),
      },
    );
    _participantPreferences
      ..clear()
      ..[creator.id] = ParticipantPreferences.empty();
    
    _participants.clear();
    _participants.add(creator);

    // Enviar mensaje de conexión al servidor (no crítico si falla)
    final connectMessage = SyncMessage(
      type: 'connect',
      payload: {
        'participant_id': _currentParticipantId,
        'room_id': roomId,
        'name': creator.name,
        'is_leader': true,
        'is_admin': true,
      },
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
    _networkService.trySendMessage(connectMessage);

    return _currentRoom!;
  }

  /// Se une a una sala existente
  Future<Room> joinRoom(String roomCode, {String? participantName}) async {
    // Asegurar que UserService esté inicializado
    if (!_userService.isInitialized) {
      await _userService.initialize();
    }

    final roomId = roomCode;
    
    // Primero intentar unirse (validar que existe)
    final joined = await _networkService.joinRoom(roomId);
    if (!joined) {
      throw Exception('Sala no encontrada');
    }
    
    // Usar ID persistente del usuario
    _currentParticipantId = _userService.getUserId();
    
    // Usar nombre proporcionado, o el nombre guardado, o un valor por defecto
    final userName = participantName?.trim() ?? 
                     _userService.getUserName() ?? 
                     'Participant';
    
    // Si se proporciona un nombre nuevo, guardarlo
    if (participantName != null && participantName.trim().isNotEmpty) {
      await _userService.setUserName(participantName.trim());
    }
    
    // Participante normal (no admin, no leader inicialmente)
    final participant = Participant(
      id: _currentParticipantId!,
      name: userName,
      status: ParticipantStatus.connected,
      joinedAt: DateTime.now(),
      isLeader: false,
      isAdmin: false, // Solo el creador es admin
    );

    // Enviar mensaje de conexión al servidor (no crítico si falla)
    final connectMessage = SyncMessage(
      type: 'connect',
      payload: {
        'participant_id': _currentParticipantId,
        'room_id': roomId,
        'name': participant.name,
        'is_leader': false,
        'is_admin': false,
      },
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
    _networkService.trySendMessage(connectMessage);

    // Inicializar con el participante actual
    _participants.clear();
    _participants.add(participant);
    
    _currentRoom = Room(
      id: roomId,
      code: roomCode,
      createdAt: DateTime.now(),
      participantIds: [participant.id],
      leaderId: null, // Se actualizará cuando recibamos la lista de participantes
      adminId: null, // Se actualizará cuando recibamos la lista de participantes
      playbackConfig: RoomPlaybackConfig.defaults(),
      participantPreferences: {
        participant.id: ParticipantPreferences.empty(),
      },
    );
    _participantPreferences
      ..clear()
      ..[participant.id] = ParticipantPreferences.empty();

    return _currentRoom!;
  }

  /// Agrega un participante (llamado cuando se recibe del servidor)
  void addParticipant(Participant participant) {
    if (_participants.any((p) => p.id == participant.id)) {
      return; // Ya existe
    }
    _participants.add(participant);
    
    // Actualizar room
    if (_currentRoom != null) {
      // Encontrar admin y leader
      final admin = _participants.firstWhere(
        (p) => p.isAdmin,
        orElse: () => _participants.isNotEmpty ? _participants.first : participant,
      );
      final leader = _participants.firstWhere(
        (p) => p.isLeader,
        orElse: () => _participants.isNotEmpty ? _participants.first : participant,
      );
      
      _currentRoom = Room(
        id: _currentRoom!.id,
        code: _currentRoom!.code,
        name: _currentRoom!.name,
        createdAt: _currentRoom!.createdAt,
        participantIds: _participants.map((p) => p.id).toList(),
        leaderId: leader.id,
        adminId: admin.id,
        playbackConfig: _currentRoom!.playbackConfig,
        participantPreferences: {
          ..._currentRoom!.participantPreferences,
          participant.id: _currentRoom!.participantPreferences[participant.id] ?? ParticipantPreferences.empty(),
        },
      );
    }
    _participantPreferences.putIfAbsent(
      participant.id,
      () => ParticipantPreferences.empty(),
    );
  }

  /// Actualiza la información de la sala desde el servidor
  void updateRoomFromServer(Room room) {
    _currentRoom = room;
    _participantPreferences
      ..clear()
      ..addAll(room.participantPreferences);
    _pendingPlaybackConfig = room.playbackConfig;
  }

  /// Genera un código de sala único
  String _generateRoomCode() {
    // Genera un código de 6 caracteres alfanuméricos
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = DateTime.now().millisecondsSinceEpoch;
    final code = StringBuffer();
    var value = random;
    for (int i = 0; i < 6; i++) {
      code.write(chars[value % chars.length]);
      value ~/= chars.length;
    }
    return code.toString();
  }

  /// Genera datos para QR code
  String generateQRCodeData() {
    if (_currentRoom == null) {
      throw Exception('No room created');
    }
    return _currentRoom!.code;
  }

  /// Obtiene la lista de participantes
  List<Participant> getParticipants() {
    return List.unmodifiable(_participants);
  }

  RoomPlaybackConfig get playbackConfig =>
      _currentRoom?.playbackConfig ?? _pendingPlaybackConfig;

  Map<String, ParticipantPreferences> get participantPreferences =>
      Map.unmodifiable(_participantPreferences.isNotEmpty
          ? _participantPreferences
          : _currentRoom?.participantPreferences ?? {});

  void setRoomPlaybackConfig(RoomPlaybackConfig config) {
    _pendingPlaybackConfig = config;
    if (_currentRoom != null) {
      _currentRoom = _currentRoom!.copyWith(playbackConfig: config);
    }
  }

  void updateParticipantPreferences(
      String participantId, ParticipantPreferences preferences) {
    _participantPreferences[participantId] = preferences;

    if (_currentRoom != null) {
      final updatedPrefs = Map<String, ParticipantPreferences>.from(
        _currentRoom!.participantPreferences,
      );
      updatedPrefs[participantId] = preferences;
      _currentRoom = _currentRoom!.copyWith(
        participantPreferences: updatedPrefs,
      );
    }
  }

  /// Actualiza el estado de un participante
  void updateParticipantStatus(String id, ParticipantStatus status) {
    final index = _participants.indexWhere((p) => p.id == id);
    if (index != -1) {
      _participants[index] = _participants[index].copyWith(status: status);
    }
  }

  /// Actualiza la latencia de un participante
  void updateParticipantLatency(String id, double latency) {
    final index = _participants.indexWhere((p) => p.id == id);
    if (index != -1) {
      _participants[index] = _participants[index].copyWith(latency: latency);
    }
  }

  /// Obtiene la sala actual
  Room? get currentRoom => _currentRoom;

  /// Obtiene el ID del participante actual
  String? get currentParticipantId => _currentParticipantId;

  /// Verifica si el participante actual es el leader
  bool get isCurrentParticipantLeader {
    if (_currentParticipantId == null) return false;
    final participant = _participants.firstWhere(
      (p) => p.id == _currentParticipantId,
      orElse: () => Participant(
        id: '',
        name: '',
        status: ParticipantStatus.disconnected,
        joinedAt: DateTime.now(),
      ),
    );
    return participant.isLeader;
  }

  /// Verifica si el participante actual es el admin
  bool get isCurrentParticipantAdmin {
    if (_currentParticipantId == null) return false;
    final participant = _participants.firstWhere(
      (p) => p.id == _currentParticipantId,
      orElse: () => Participant(
        id: '',
        name: '',
        status: ParticipantStatus.disconnected,
        joinedAt: DateTime.now(),
      ),
    );
    return participant.isAdmin;
  }

  /// Abandona la sala
  Future<void> leaveRoom() async {
    _currentRoom = null;
    _participants.clear();
    _currentParticipantId = null;
    await _networkService.disconnect();
  }
}

