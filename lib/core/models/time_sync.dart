class TimeSyncResult {
  final double offset; // Offset en milisegundos
  final double rtt; // Round-trip time en milisegundos
  final int serverTimeMs;
  final int localTimeMs;

  TimeSyncResult({
    required this.offset,
    required this.rtt,
    required this.serverTimeMs,
    required this.localTimeMs,
  });
}

class PingPongResult {
  final int t1; // Tiempo local cuando se envió ping
  final int t2; // Tiempo del servidor cuando recibió ping
  final int t3; // Tiempo del servidor cuando envió pong
  final int t4; // Tiempo local cuando se recibió pong
  final double rtt;
  final double offset;

  PingPongResult({
    required this.t1,
    required this.t2,
    required this.t3,
    required this.t4,
  })  : rtt = (t4 - t1) - (t3 - t2).toDouble(),
        offset = ((t2 - t1) + (t3 - t4)) / 2.0;

  double get estimatedRtt => rtt;
  double get estimatedOffset => offset;
}

