import 'package:flutter/material.dart';

class LatencyIndicator extends StatelessWidget {
  final double? latency;
  final double? offset;
  final double? precision;
  final bool isSynced;

  const LatencyIndicator({
    super.key,
    this.latency,
    this.offset,
    this.precision,
    this.isSynced = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!isSynced && offset == null) {
      return Card(
        color: Colors.orange.shade50,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.sync, color: Colors.orange),
              const SizedBox(width: 8),
              const Text('Sincronizando tiempo...'),
            ],
          ),
        ),
      );
    }

    final latencyColor = latency != null ? _getLatencyColor(latency!) : Colors.grey;
    final offsetColor = offset != null ? _getOffsetColor(offset!) : Colors.grey;
    final status = latency != null ? _getLatencyStatus(latency!) : 'No disponible';

    return Card(
      color: offsetColor.withOpacity(0.1),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            if (offset != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isSynced ? Icons.check_circle : Icons.sync_problem,
                    color: offsetColor,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Offset: ${offset!.abs().toStringAsFixed(1)}ms',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: offsetColor,
                    ),
                  ),
                ],
              ),
              if (precision != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Precisión: ±${precision!.toStringAsFixed(1)}ms',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ],
            if (latency != null) ...[
              const SizedBox(height: 8),
              const Divider(),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.speed, color: latencyColor),
                  const SizedBox(width: 8),
                  Text(
                    'Latencia: ${latency!.toStringAsFixed(0)}ms',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: latencyColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                status,
                style: TextStyle(
                  fontSize: 12,
                  color: latencyColor,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Color _getLatencyColor(double latency) {
    if (latency < 30) return Colors.green;
    if (latency < 100) return Colors.orange;
    return Colors.red;
  }

  String _getLatencyStatus(double latency) {
    if (latency < 30) return 'Excelente';
    if (latency < 100) return 'Buena';
    return 'Alta latencia';
  }

  Color _getOffsetColor(double offset) {
    final absOffset = offset.abs();
    if (absOffset < 10) return Colors.green;
    if (absOffset < 50) return Colors.orange;
    return Colors.red;
  }
}

