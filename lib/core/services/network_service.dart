import 'dart:async';
import 'dart:math' as math;
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as webrtc;
import '../models/sync_message.dart';
import '../utils/message_parser.dart';
import '../utils/logger.dart';

/// Estados de conexión
enum ConnectionState {
  disconnected,
  connecting,
  connected,
  reconnecting,
  error,
}

class NetworkService {
  WebSocketChannel? _wsChannel;
  webrtc.RTCPeerConnection? _peerConnection;
  webrtc.RTCDataChannel? _dataChannel;
  final StreamController<SyncMessage> _messageController =
      StreamController<SyncMessage>.broadcast();
  final StreamController<ConnectionState> _connectionStateController =
      StreamController<ConnectionState>.broadcast();
  
  bool _isConnected = false;
  ConnectionState _connectionState = ConnectionState.disconnected;
  String? _signalingUrl;
  String? _roomId;
  
  // Reconexión automática
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 10;
  static const Duration _initialReconnectDelay = Duration(seconds: 1);
  bool _shouldReconnect = false;
  
  // Logging
  final Logger _logger = Logger('NetworkService');

  void _log(String message, [Object? error, StackTrace? stackTrace]) {
    if (error != null) {
      _logger.error(message, error, stackTrace);
    } else {
      _logger.info(message);
    }
  }

  /// Conecta al servidor de señalización
  Future<void> connectToSignaling(String url, {bool autoReconnect = true}) async {
    _signalingUrl = url;
    _shouldReconnect = autoReconnect;
    await _connect();
  }

  /// Conexión interna
  Future<void> _connect() async {
    if (_signalingUrl == null) {
      throw Exception('No signaling URL provided');
    }

    _updateConnectionState(ConnectionState.connecting);
    _log('Conectando a $_signalingUrl...');

    try {
      // Cerrar conexión anterior si existe
      await _disconnectInternal();

      _wsChannel = WebSocketChannel.connect(
        Uri.parse(_signalingUrl!),
      );

      _wsChannel!.stream.listen(
        (data) {
          try {
            final message = MessageParser.parse(data as String);
            _messageController.add(message);
            _log('Mensaje recibido: ${message.type}');
          } catch (e) {
            _log('Error parsing message', e);
          }
        },
        onError: (error) {
          _log('Error en stream WebSocket', error);
          _handleDisconnection();
        },
        onDone: () {
          _log('Conexión WebSocket cerrada');
          _handleDisconnection();
        },
        cancelOnError: false,
      );

      // Esperar un momento para verificar que la conexión es estable
      await Future.delayed(const Duration(milliseconds: 500));
      
      _isConnected = true;
      _reconnectAttempts = 0;
      _updateConnectionState(ConnectionState.connected);
      _log('Conectado exitosamente');
      
      // Cancelar cualquier timer de reconexión
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
    } catch (e) {
      _log('Error al conectar', e);
      _isConnected = false;
      _updateConnectionState(ConnectionState.error);
      
      if (_shouldReconnect && _reconnectAttempts < _maxReconnectAttempts) {
        _scheduleReconnect();
      } else {
      rethrow;
    }
  }
  }

  /// Maneja la desconexión
  void _handleDisconnection() {
    _isConnected = false;
    
    if (_shouldReconnect && _reconnectAttempts < _maxReconnectAttempts) {
      _updateConnectionState(ConnectionState.reconnecting);
      _scheduleReconnect();
    } else {
      _updateConnectionState(ConnectionState.disconnected);
    }
  }

  /// Programa reconexión con backoff exponencial
  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    
    final calculatedMs = (_initialReconnectDelay.inMilliseconds * 
                         math.pow(2, _reconnectAttempts)).round();
    final minMs = _initialReconnectDelay.inMilliseconds;
    const maxMs = 30000; // 30 segundos máximo
    
    final delayMs = math.min(math.max(calculatedMs, minMs), maxMs);
    final delay = Duration(milliseconds: delayMs);

    _reconnectAttempts++;
    _log('Reintentando conexión en ${delay.inSeconds}s (intento $_reconnectAttempts/$_maxReconnectAttempts)');

    _reconnectTimer = Timer(delay, () {
      if (_shouldReconnect && !_isConnected) {
        _connect();
      }
    });
  }

  /// Actualiza el estado de conexión
  void _updateConnectionState(ConnectionState state) {
    if (_connectionState != state) {
      _connectionState = state;
      _connectionStateController.add(state);
    }
  }

  /// Stream de estados de conexión
  Stream<ConnectionState> get connectionState => _connectionStateController.stream;

  /// Obtiene el estado actual de conexión
  ConnectionState get connectionStateValue => _connectionState;

  /// Crea una sala
  Future<String> createRoom() async {
    if (!_isConnected || _wsChannel == null) {
      // Si no hay servidor, crear sala local (modo offline)
      _roomId = DateTime.now().millisecondsSinceEpoch.toString();
      _log('Creando sala local (modo offline): $_roomId');
      return _roomId!;
    }

    final completer = Completer<String>();
    final subscription = _messageController.stream.listen((message) {
      if (message.type == 'room_created') {
        _roomId = message.payload['room_id'] as String?;
        if (_roomId != null && !completer.isCompleted) {
          completer.complete(_roomId);
        }
      }
    });

    final message = SyncMessage(
      type: 'create_room',
      payload: {},
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );

    _wsChannel!.sink.add(MessageParser.serialize(message));

    // Timeout después de 5 segundos
    Future.delayed(const Duration(seconds: 5), () {
      if (!completer.isCompleted) {
        subscription.cancel();
        // Fallback: generar ID local
        _roomId = DateTime.now().millisecondsSinceEpoch.toString();
        completer.complete(_roomId);
      }
    });

    return completer.future;
  }

  /// Se une a una sala
  Future<bool> joinRoom(String roomId) async {
    _roomId = roomId;

    if (!_isConnected || _wsChannel == null) {
      // Modo offline: permitir unirse sin servidor (para desarrollo)
      _log('Uniéndose a sala local (modo offline): $roomId');
      return true;
    }

    final completer = Completer<bool>();
    final subscription = _messageController.stream.listen((message) {
      if (message.type == 'room_joined') {
        if (!completer.isCompleted) {
          completer.complete(true);
        }
      } else if (message.type == 'room_not_found') {
        if (!completer.isCompleted) {
          completer.complete(false);
        }
      }
    });

    final message = SyncMessage(
      type: 'join_room',
      payload: {'room_id': roomId},
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );

    _wsChannel!.sink.add(MessageParser.serialize(message));

    // Timeout después de 3 segundos
    Future.delayed(const Duration(seconds: 3), () {
      if (!completer.isCompleted) {
        subscription.cancel();
        // En desarrollo, permitir unirse sin servidor
        completer.complete(true);
      }
    });

    return completer.future;
  }

  /// Envía un mensaje
  /// Lanza excepción si no está conectado
  void sendMessage(SyncMessage message) {
    if (!_isConnected || _wsChannel == null) {
      throw Exception('Not connected. Estado: $_connectionState');
    }

    try {
      if (_dataChannel != null && 
          _dataChannel!.state == webrtc.RTCDataChannelState.RTCDataChannelOpen) {
      // Usar WebRTC DataChannel si está disponible
      _dataChannel!.send(webrtc.RTCDataChannelMessage(MessageParser.serialize(message)));
        _log('Mensaje enviado vía WebRTC: ${message.type}');
    } else if (_wsChannel != null) {
      // Fallback a WebSocket
      _wsChannel!.sink.add(MessageParser.serialize(message));
        _log('Mensaje enviado vía WebSocket: ${message.type}');
    } else {
      throw Exception('No connection available');
      }
    } catch (e) {
      _log('Error al enviar mensaje', e);
      _handleDisconnection();
      rethrow;
    }
  }

  /// Envía un mensaje de forma segura (no lanza excepción)
  /// Retorna true si se envió exitosamente
  bool trySendMessage(SyncMessage message) {
    try {
      sendMessage(message);
      return true;
    } catch (e) {
      _log('No se pudo enviar mensaje', e);
      return false;
    }
  }

  /// Stream de mensajes entrantes
  Stream<SyncMessage> get incomingMessages => _messageController.stream;

  /// Verifica si está conectado
  bool get isConnected => _isConnected && _connectionState == ConnectionState.connected;

  /// Verifica si está conectando o reconectando
  bool get isConnecting => _connectionState == ConnectionState.connecting || 
                          _connectionState == ConnectionState.reconnecting;

  /// Obtiene el ID de la sala actual
  String? get roomId => _roomId;

  /// Configura WebRTC (preparación para futuro)
  Future<void> _setupWebRTC() async {
    try {
      _peerConnection = await webrtc.createPeerConnection({
        'iceServers': [
          {'urls': 'stun:stun.l.google.com:19302'},
        ],
      });

      _peerConnection!.onDataChannel = (event) {
        _dataChannel = event;
        _handleDataChannel(event);
      };

      _peerConnection!.onIceCandidate = (webrtc.RTCIceCandidate candidate) {
        if (_wsChannel != null) {
          final message = SyncMessage(
            type: 'ice_candidate',
            payload: {
              'candidate': candidate.candidate,
              'sdpMid': candidate.sdpMid,
              'sdpMLineIndex': candidate.sdpMLineIndex,
            },
            timestamp: DateTime.now().millisecondsSinceEpoch,
          );
          _wsChannel!.sink.add(MessageParser.serialize(message));
        }
      };
    } catch (e) {
      // Error setting up WebRTC
    }
  }

  /// Maneja eventos del DataChannel
  void _handleDataChannel(event) {
    final channel = event;
    channel.onMessage = (webrtc.RTCDataChannelMessage message) {
      try {
        final syncMessage = MessageParser.parse(message.text);
        _messageController.add(syncMessage);
      } catch (e) {
        // Error parsing message
      }
    };
  }

  /// Desconecta (sin reconexión automática)
  Future<void> disconnect() async {
    _shouldReconnect = false;
    await _disconnectInternal();
  }

  /// Desconexión interna
  Future<void> _disconnectInternal() async {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    
    try {
    _dataChannel?.close();
    _peerConnection?.close();
    _wsChannel?.sink.close();
    } catch (e) {
      _log('Error al cerrar conexiones', e);
    }
    
    _isConnected = false;
    _roomId = null;
    _updateConnectionState(ConnectionState.disconnected);
    _log('Desconectado');
  }

  /// Reconecta manualmente
  Future<void> reconnect() async {
    if (_signalingUrl == null) {
      throw Exception('No signaling URL to reconnect to');
    }
    
    _reconnectAttempts = 0;
    _shouldReconnect = true;
    await _connect();
  }

  /// Dispose
  Future<void> dispose() async {
    _shouldReconnect = false;
    await _disconnectInternal();
    _messageController.close();
    _connectionStateController.close();
  }
}
