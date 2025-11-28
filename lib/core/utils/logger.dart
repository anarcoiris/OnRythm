import 'dart:developer' as developer;

/// Niveles de log
enum LogLevel {
  debug,
  info,
  warning,
  error,
}

/// Servicio de logging estructurado
class Logger {
  final String name;
  static LogLevel _globalLevel = LogLevel.debug;
  static bool _enableConsoleOutput = true;

  Logger(this.name);

  /// Establece el nivel global de logging
  static void setGlobalLevel(LogLevel level) {
    _globalLevel = level;
  }

  /// Habilita/deshabilita salida a consola
  static void setConsoleOutput(bool enabled) {
    _enableConsoleOutput = enabled;
  }

  void _log(LogLevel level, String message, [Object? error, StackTrace? stackTrace]) {
    if (level.index < _globalLevel.index) {
      return; // No loggear si el nivel es menor al global
    }

    final levelName = level.name.toUpperCase();
    final timestamp = DateTime.now().toIso8601String();
    final logMessage = '[$timestamp] [$levelName] [$name] $message';

    if (_enableConsoleOutput) {
      if (error != null) {
        developer.log(
          logMessage,
          error: error,
          stackTrace: stackTrace,
          name: name,
          level: _getDeveloperLevel(level),
        );
      } else {
        developer.log(
          logMessage,
          name: name,
          level: _getDeveloperLevel(level),
        );
      }
    }
  }

  int _getDeveloperLevel(LogLevel level) {
    switch (level) {
      case LogLevel.debug:
        return 700; // Fine
      case LogLevel.info:
        return 800; // Info
      case LogLevel.warning:
        return 900; // Warning
      case LogLevel.error:
        return 1000; // Severe
    }
  }

  void debug(String message, [Object? error, StackTrace? stackTrace]) {
    _log(LogLevel.debug, message, error, stackTrace);
  }

  void info(String message, [Object? error, StackTrace? stackTrace]) {
    _log(LogLevel.info, message, error, stackTrace);
  }

  void warning(String message, [Object? error, StackTrace? stackTrace]) {
    _log(LogLevel.warning, message, error, stackTrace);
  }

  void error(String message, [Object? error, StackTrace? stackTrace]) {
    _log(LogLevel.error, message, error, stackTrace);
  }
}

