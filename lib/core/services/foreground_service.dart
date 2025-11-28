import 'dart:io';
import 'package:flutter/services.dart';

class ForegroundService {
  static const MethodChannel _channel = MethodChannel('com.example.metronome/foreground');

  /// Verifica si la plataforma soporta foreground service
  static bool get isSupported => Platform.isAndroid;

  /// Inicia el servicio de foreground (solo Android)
  static Future<void> start() async {
    if (!isSupported) return; // Solo Android
    
    try {
      await _channel.invokeMethod('start');
    } on PlatformException catch (e) {
      // Error starting service - no crítico, continuar sin foreground
      print('Foreground service error: ${e.message}');
    } catch (e) {
      // Otros errores
      print('Foreground service error: $e');
    }
  }

  /// Detiene el servicio de foreground (solo Android)
  static Future<void> stop() async {
    if (!isSupported) return; // Solo Android
    
    try {
      await _channel.invokeMethod('stop');
    } on PlatformException catch (e) {
      // Error stopping service - no crítico
      print('Foreground service stop error: ${e.message}');
    } catch (e) {
      // Otros errores
      print('Foreground service stop error: $e');
    }
  }
}

