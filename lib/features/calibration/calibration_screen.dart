import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'calibration_viewmodel.dart';

class CalibrationScreen extends StatelessWidget {
  const CalibrationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Calibración'),
      ),
      body: Consumer<CalibrationViewModel>(
        builder: (context, viewModel, child) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        const Text(
                          'Sincronización de Tiempo',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (viewModel.currentOffset != null) ...[
                          _StatRow(
                            label: 'Offset',
                            value: '${viewModel.currentOffset!.toStringAsFixed(2)} ms',
                            color: _getOffsetColor(viewModel.currentOffset!),
                          ),
                          const SizedBox(height: 8),
                          _StatRow(
                            label: 'RTT',
                            value: '${viewModel.currentRtt!.toStringAsFixed(2)} ms',
                            color: Colors.blue,
                          ),
                          if (viewModel.precision != null) ...[
                            const SizedBox(height: 8),
                            _StatRow(
                              label: 'Precisión',
                              value: '${viewModel.precision!.toStringAsFixed(2)} ms',
                              color: Colors.orange,
                            ),
                          ],
                        ] else
                          const Text('No calibrado'),
                        const SizedBox(height: 16),
                        ElevatedButton.icon(
                          onPressed: viewModel.isCalibrating
                              ? null
                              : () => viewModel.calibrate(),
                          icon: viewModel.isCalibrating
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.sync),
                          label: Text(viewModel.isCalibrating
                              ? 'Calibrando...'
                              : 'Calibrar Ahora'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (viewModel.error != null)
                  Card(
                    color: Colors.red.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Row(
                        children: [
                          const Icon(Icons.error, color: Colors.red),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              viewModel.error!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Ajuste Manual',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Ajusta el offset manualmente para compensar latencia de audio',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: Slider(
                                value: 0.0,
                                min: -200.0,
                                max: 200.0,
                                divisions: 400,
                                label: '0 ms',
                                onChanged: (value) {
                                  viewModel.adjustOffset(value);
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              onPressed: () => viewModel.reset(),
                              child: const Text('Reset'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Estado de Sincronización',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Builder(
                          builder: (context) {
                            final status = viewModel.getSyncStatus();
                            return Column(
                              children: status.entries.map((entry) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(entry.key),
                                      Text(entry.value.toString()),
                                    ],
                                  ),
                                );
                              }).toList(),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Color _getOffsetColor(double offset) {
    final absOffset = offset.abs();
    if (absOffset < 10) return Colors.green;
    if (absOffset < 50) return Colors.orange;
    return Colors.red;
  }
}

class _StatRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatRow({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}


