import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'dart:convert';
import 'dart:io';

/// Servicio para gestionar la identidad del usuario
/// Almacena ID único persistente y nombre del usuario
class UserService {
  static const String _userIdKey = 'user_id';
  static const String _userNameKey = 'user_name';
  
  String? _userId;
  String? _userName;
  bool _initialized = false;

  /// Inicializa el servicio y carga datos persistentes
  Future<void> initialize() async {
    if (_initialized) return;

    final prefs = await SharedPreferences.getInstance();
    
    // Cargar o generar ID de usuario
    _userId = prefs.getString(_userIdKey);
    if (_userId == null || _userId!.isEmpty) {
      // Generar nuevo ID único
      _userId = const Uuid().v4();
      await prefs.setString(_userIdKey, _userId!);
    }

    // Cargar nombre del usuario
    _userName = prefs.getString(_userNameKey);
    
    _initialized = true;
  }

  /// Obtiene el ID único del usuario (persistente)
  String getUserId() {
    if (!_initialized) {
      throw Exception('UserService no inicializado. Llama a initialize() primero.');
    }
    return _userId!;
  }

  /// Obtiene el nombre del usuario
  String? getUserName() {
    if (!_initialized) {
      throw Exception('UserService no inicializado. Llama a initialize() primero.');
    }
    return _userName;
  }

  /// Obtiene el nombre del usuario o un valor por defecto
  String getUserNameOrDefault({String defaultName = 'Usuario'}) {
    return getUserName() ?? defaultName;
  }

  /// Establece el nombre del usuario (persistente)
  Future<void> setUserName(String name) async {
    if (!_initialized) {
      await initialize();
    }

    _userName = name.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userNameKey, _userName!);
  }

  /// Verifica si el usuario tiene un nombre configurado
  bool hasUserName() {
    if (!_initialized) return false;
    return _userName != null && _userName!.isNotEmpty;
  }

  /// Genera un identificador único combinando ID y nombre (opcional)
  /// Útil para mostrar en logs o debugging
  String getUserIdentifier() {
    if (!_initialized) {
      return 'uninitialized';
    }
    final name = _userName ?? 'Sin nombre';
    return '${_userId!.substring(0, 8)}_$name';
  }

  /// Resetea el nombre del usuario (mantiene el ID)
  Future<void> clearUserName() async {
    if (!_initialized) {
      await initialize();
    }

    _userName = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userNameKey);
  }

  /// Resetea completamente la identidad del usuario (ID + nombre)
  /// Útil para testing o reset completo
  Future<void> resetIdentity() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userIdKey);
    await prefs.remove(_userNameKey);
    
    _userId = null;
    _userName = null;
    _initialized = false;
    
    // Regenerar ID
    await initialize();
  }

  /// Verifica si el servicio está inicializado
  bool get isInitialized => _initialized;
}

