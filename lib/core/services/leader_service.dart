import '../models/participant.dart';
import '../models/sync_message.dart';
import 'network_service.dart';

class LeaderService {
  final NetworkService _networkService;
  String? _currentLeaderId;
  bool _isLeader = false;
  final List<String> _participantIds = [];

  LeaderService(this._networkService);

  /// Verifica si el dispositivo actual es el leader
  bool get isLeader => _isLeader;

  /// Obtiene el ID del leader actual
  String? get currentLeaderId => _currentLeaderId;

  /// Establece un leader (externo)
  void setLeader(String participantId) {
    _currentLeaderId = participantId;
    // Nota: _isLeader se establecerá basado en si el participantId coincide con el participante actual
    // Esto se debe verificar externamente comparando con el ID del usuario actual
  }
  
  /// Verifica si un ID de participante es el leader actual
  bool isParticipantIdLeader(String participantId) {
    return _currentLeaderId == participantId;
  }

  /// Establece este dispositivo como leader
  void setAsLeader(String participantId) {
    _currentLeaderId = participantId;
    _isLeader = true;
  }

  /// Transfiere el liderazgo a otro participante
  void transferLeadership(String newLeaderId) {
    if (!_isLeader) {
      throw Exception('Only the current leader can transfer leadership');
    }

    _currentLeaderId = newLeaderId;
    _isLeader = false;

    // Enviar mensaje de handoff
    final message = SyncMessage.leaderHandoff(newLeaderId);
    _networkService.sendMessage(message);
  }

  /// Elige un nuevo leader cuando el actual se desconecta
  void electNewLeader() {
    if (_participantIds.isEmpty) {
      _currentLeaderId = null;
      _isLeader = false;
      return;
    }

    // Elegir el primer participante disponible (orden de llegada)
    final newLeaderId = _participantIds.first;
    _currentLeaderId = newLeaderId;
    _isLeader = false; // Se establecerá basado en si es el participante actual

    // Enviar mensaje de handoff si somos el que elige
    final message = SyncMessage.leaderHandoff(newLeaderId);
    _networkService.sendMessage(message);
  }

  /// Maneja la desconexión del leader
  void handleLeaderDisconnect() {
    if (_currentLeaderId != null && _isLeader) {
      // Si somos el leader y nos desconectamos, no podemos hacer nada
      return;
    }

    // Si el leader se desconecta, elegir uno nuevo
    if (_currentLeaderId != null) {
      _participantIds.remove(_currentLeaderId);
      electNewLeader();
    }
  }

  /// Actualiza la lista de participantes
  void updateParticipantList(List<String> participantIds) {
    _participantIds.clear();
    _participantIds.addAll(participantIds);
  }

  /// Verifica si un participante es el leader
  bool isParticipantLeader(String participantId) {
    return _currentLeaderId == participantId;
  }

  /// Resetea el estado del leader
  void reset() {
    _currentLeaderId = null;
    _isLeader = false;
    _participantIds.clear();
  }
}

