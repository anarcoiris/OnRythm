class TimeUtils {
  /// Convierte un timestamp absoluto (server time) a tiempo local
  static int toLocalTime(int serverTimeMs, double offset) {
    return (serverTimeMs - offset).round();
  }

  /// Convierte un tiempo local a timestamp absoluto (server time)
  static int toServerTime(int localTimeMs, double offset) {
    return (localTimeMs + offset).round();
  }

  /// Obtiene el tiempo actual en milisegundos desde epoch
  static int now() {
    return DateTime.now().millisecondsSinceEpoch;
  }

  /// Calcula el tiempo futuro en milisegundos
  static int future(int delayMs) {
    return now() + delayMs;
  }

  /// Calcula la diferencia entre dos timestamps
  static int difference(int time1Ms, int time2Ms) {
    return (time1Ms - time2Ms).abs();
  }

  /// Verifica si un timestamp está en el futuro
  static bool isFuture(int timeMs) {
    return timeMs > now();
  }

  /// Verifica si un timestamp está en el pasado
  static bool isPast(int timeMs) {
    return timeMs < now();
  }
}

