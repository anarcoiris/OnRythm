import 'package:flutter/foundation.dart';
import '../../core/services/room_service.dart';
import '../../core/services/network_service.dart';
import '../../core/services/network_config_service.dart';
import '../../core/models/room.dart';
import '../../core/models/playback_config.dart';

class HomeViewModel extends ChangeNotifier {
  final RoomService _roomService;
  final NetworkService _networkService;
  final NetworkConfigService _networkConfigService;
  
  bool _isLoading = false;
  String? _error;
  Room? _createdRoom;

  HomeViewModel({
    required RoomService roomService,
    required NetworkService networkService,
    required NetworkConfigService networkConfigService,
  })  : _roomService = roomService,
        _networkService = networkService,
        _networkConfigService = networkConfigService {
    // Inicializar configuración de red
    _networkConfigService.initialize();
  }

  bool get isLoading => _isLoading;
  String? get error => _error;
  Room? get createdRoom => _createdRoom;

  /// Crea una nueva sala
  Future<Room?> createRoom({String? name, RoomPlaybackConfig? playbackConfig}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Obtener URL del servidor de señalización desde configuración
      final signalingUrl = _networkConfigService.getSignalingUrl();
      
      // Intentar conectar (con reconexión automática)
      try {
        await _networkService.connectToSignaling(signalingUrl, autoReconnect: true);
      } catch (e) {
        // Si falla la conexión, continuar en modo offline
        // La app puede funcionar sin servidor para desarrollo
        print('No se pudo conectar al servidor: $e. Continuando en modo offline.');
      }

      final room = await _roomService.createRoom(
        name: name,
        playbackConfig: playbackConfig,
      );
      _createdRoom = room;
      _isLoading = false;
      notifyListeners();
      return room;
    } catch (e) {
      _error = 'Error al crear sala: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// Se une a una sala existente
  Future<Room?> joinRoom(String roomCode, {String? participantName}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Validar código de sala
      if (roomCode.trim().isEmpty) {
        throw Exception('El código de sala no puede estar vacío');
      }

      // Obtener URL del servidor de señalización desde configuración
      final signalingUrl = _networkConfigService.getSignalingUrl();
      
      // Intentar conectar (con reconexión automática)
      // No fallar si no hay servidor (modo offline para desarrollo)
      try {
        await _networkService.connectToSignaling(signalingUrl, autoReconnect: true);
      } catch (e) {
        // Continuar sin servidor (modo offline para desarrollo)
        print('No se pudo conectar al servidor: $e. Continuando en modo offline.');
      }

      final room = await _roomService.joinRoom(roomCode, participantName: participantName);
      _isLoading = false;
      notifyListeners();
      return room;
    } catch (e) {
      _error = 'Error al unirse a la sala: ${e.toString()}';
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// Limpia el error
  void clearError() {
    _error = null;
    notifyListeners();
  }
}

