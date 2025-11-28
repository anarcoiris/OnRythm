import 'dart:async';
import '../models/sync_message.dart';
import '../utils/message_parser.dart';

/// Servicio Bluetooth para conexión P2P directa
/// Útil cuando no hay red WiFi disponible
class BluetoothService {
  final StreamController<SyncMessage> _messageController =
      StreamController<SyncMessage>.broadcast();
  final StreamController<String> _connectionController =
      StreamController<String>.broadcast();
  
  bool _isConnected = false;
  bool _isScanning = false;

  /// Verifica si Bluetooth está disponible
  Future<bool> isAvailable() async {
    // Requiere plugin flutter_bluetooth_serial o similar
    // Por ahora retornamos false
    return false;
  }

  /// Habilita Bluetooth
  Future<bool> enable() async {
    // Habilitar Bluetooth
    return false;
  }

  /// Inicia escaneo de dispositivos
  Stream<String> scanForDevices() async* {
    if (_isScanning) return;
    _isScanning = true;

    try {
      // Escanear dispositivos Bluetooth cercanos
      // Retornar stream de direcciones MAC o nombres
      yield* Stream.periodic(
        const Duration(seconds: 1),
        (_) => '',
      ).take(10);
    } finally {
      _isScanning = false;
    }
  }

  /// Conecta a un dispositivo
  Future<void> connect(String deviceAddress) async {
    try {
      // Conectar al dispositivo Bluetooth
      _isConnected = true;
      _connectionController.add('connected');
    } catch (e) {
      _isConnected = false;
      _connectionController.add('error');
      rethrow;
    }
  }

  /// Envía un mensaje
  void sendMessage(SyncMessage message) {
    if (!_isConnected) {
      throw Exception('Not connected');
    }
    // Enviar mensaje vía Bluetooth
    final data = MessageParser.serialize(message);
    // Enviar bytes
  }

  /// Stream de mensajes entrantes
  Stream<SyncMessage> get incomingMessages => _messageController.stream;

  /// Stream de eventos de conexión
  Stream<String> get connectionEvents => _connectionController.stream;

  /// Verifica si está conectado
  bool get isConnected => _isConnected;

  /// Desconecta
  Future<void> disconnect() async {
    _isConnected = false;
    _connectionController.add('disconnected');
  }

  /// Dispose
  void dispose() {
    disconnect();
    _messageController.close();
    _connectionController.close();
  }
}

