import 'package:shared_preferences/shared_preferences.dart';

/// Servicio para gestionar la configuración de red
/// Almacena la URL del servidor de señalización
class NetworkConfigService {
  static const String _signalingUrlKey = 'signaling_server_url';
  static const String _defaultSignalingUrl = 'ws://localhost:8080/ws';
  
  String? _signalingUrl;
  bool _initialized = false;

  /// Inicializa el servicio y carga la configuración
  Future<void> initialize() async {
    if (_initialized) return;

    final prefs = await SharedPreferences.getInstance();
    _signalingUrl = prefs.getString(_signalingUrlKey);
    
    _initialized = true;
  }

  /// Obtiene la URL del servidor de señalización
  String getSignalingUrl() {
    if (!_initialized) {
      return _defaultSignalingUrl;
    }
    return _signalingUrl ?? _defaultSignalingUrl;
  }

  /// Establece la URL del servidor de señalización
  Future<void> setSignalingUrl(String url) async {
    if (!_initialized) {
      await initialize();
    }

    _signalingUrl = url.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_signalingUrlKey, _signalingUrl!);
  }

  /// Resetea a la URL por defecto
  Future<void> resetToDefault() async {
    await setSignalingUrl(_defaultSignalingUrl);
  }

  /// Verifica si está usando la URL por defecto
  bool get isUsingDefaultUrl {
    return _signalingUrl == null || _signalingUrl == _defaultSignalingUrl;
  }

  bool get isInitialized => _initialized;
}

