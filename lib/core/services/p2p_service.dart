import 'dart:async';
import 'dart:io';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../models/sync_message.dart';
import '../utils/message_parser.dart';

/// Servicio P2P usando WebRTC para conexión directa entre dispositivos
/// Elimina la dependencia de un servidor centralizado
class P2PService {
  RTCPeerConnection? _peerConnection;
  RTCDataChannel? _dataChannel;
  final StreamController<SyncMessage> _messageController =
      StreamController<SyncMessage>.broadcast();
  final StreamController<String> _connectionController =
      StreamController<String>.broadcast();
  
  bool _isConnected = false;
  String? _roomId;
  String? _localParticipantId;

  /// Configuración de ICE servers (STUN/TURN)
  static final Map<String, dynamic> _iceServers = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
      // Agregar servidor TURN si es necesario para NAT traversal
    ],
  };

  /// Inicia como host (creador de sala)
  Future<void> startAsHost(String roomId, String participantId) async {
    _roomId = roomId;
    _localParticipantId = participantId;

    try {
      _peerConnection = await createPeerConnection(_iceServers);

      // Crear data channel
      _dataChannel = await _peerConnection!.createDataChannel(
        'metronome',
        RTCDataChannelInit()
          ..ordered = true
          ..maxRetransmits = 3,
      );

      _setupDataChannel(_dataChannel!);

      // Manejar ICE candidates
      _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
        // Los ICE candidates se enviarán a través de signaling
        // En modo P2P puro, esto se maneja localmente o vía mDNS
      };

      // Manejar conexión establecida
      _peerConnection!.onConnectionState = (RTCPeerConnectionState state) {
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          _isConnected = true;
          _connectionController.add('connected');
        } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
                   state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          _isConnected = false;
          _connectionController.add('disconnected');
        }
      };

      // Crear oferta
      final offer = await _peerConnection!.createOffer();
      await _peerConnection!.setLocalDescription(offer);

      // En modo P2P, la oferta se compartiría vía mDNS o QR code
      // Por ahora, retornamos la oferta para que se pueda compartir
    } catch (e) {
      throw Exception('Error starting as host: $e');
    }
  }

  /// Se une como cliente (se une a sala existente)
  Future<void> joinAsClient(String roomId, String participantId, String offerSdp) async {
    _roomId = roomId;
    _localParticipantId = participantId;

    try {
      _peerConnection = await createPeerConnection(_iceServers);

      // Escuchar data channel
      _peerConnection!.onDataChannel = (RTCDataChannelEvent event) {
        _dataChannel = event.channel;
        _setupDataChannel(_dataChannel!);
      };

      // Manejar ICE candidates
      _peerConnection!.onIceCandidate = (RTCIceCandidate candidate) {
        // Enviar ICE candidates
      };

      // Manejar conexión
      _peerConnection!.onConnectionState = (RTCPeerConnectionState state) {
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
          _isConnected = true;
          _connectionController.add('connected');
        } else if (state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
                   state == RTCPeerConnectionState.RTCPeerConnectionStateFailed) {
          _isConnected = false;
          _connectionController.add('disconnected');
        }
      };

      // Procesar oferta del host
      await _peerConnection!.setRemoteDescription(
        RTCSessionDescription(offerSdp, 'offer'),
      );

      // Crear respuesta
      final answer = await _peerConnection!.createAnswer();
      await _peerConnection!.setLocalDescription(answer);

      // La respuesta se enviaría de vuelta al host
    } catch (e) {
      throw Exception('Error joining as client: $e');
    }
  }

  /// Configura el data channel
  void _setupDataChannel(RTCDataChannel channel) {
    channel.onMessage = (RTCDataChannelMessage message) {
      try {
        final syncMessage = MessageParser.parse(message.text);
        _messageController.add(syncMessage);
      } catch (e) {
        // Error parsing
      }
    };

    channel.onDataChannelState = (RTCDataChannelState state) {
      if (state == RTCDataChannelState.RTCDataChannelOpen) {
        _isConnected = true;
        _connectionController.add('connected');
      } else if (state == RTCDataChannelState.RTCDataChannelClosed) {
        _isConnected = false;
        _connectionController.add('disconnected');
      }
    };
  }

  /// Envía un mensaje a través del data channel
  void sendMessage(SyncMessage message) {
    if (_dataChannel != null &&
        _dataChannel!.state == RTCDataChannelState.RTCDataChannelOpen) {
      _dataChannel!.send(RTCDataChannelMessage(MessageParser.serialize(message)));
    } else {
      throw Exception('Data channel not open');
    }
  }

  /// Stream de mensajes entrantes
  Stream<SyncMessage> get incomingMessages => _messageController.stream;

  /// Stream de eventos de conexión
  Stream<String> get connectionEvents => _connectionController.stream;

  /// Verifica si está conectado
  bool get isConnected => _isConnected;

  /// Obtiene el SDP local (para compartir)
  Future<String?> getLocalSdp() async {
    if (_peerConnection != null && _peerConnection!.localDescription != null) {
      return _peerConnection!.localDescription!.sdp;
    }
    return null;
  }

  /// Establece el SDP remoto
  Future<void> setRemoteSdp(String sdp, String type) async {
    if (_peerConnection != null) {
      await _peerConnection!.setRemoteDescription(
        RTCSessionDescription(sdp, type),
      );
    }
  }

  /// Agrega un ICE candidate remoto
  Future<void> addIceCandidate(RTCIceCandidate candidate) async {
    if (_peerConnection != null) {
      await _peerConnection!.addCandidate(candidate);
    }
  }

  /// Desconecta
  Future<void> disconnect() async {
    await _dataChannel?.close();
    await _peerConnection?.close();
    _isConnected = false;
    _roomId = null;
    _localParticipantId = null;
  }

  /// Dispose
  Future<void> dispose() async {
    await disconnect();
    _messageController.close();
    _connectionController.close();
  }
}

