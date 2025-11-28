import 'package:flutter/material.dart';

class MetronomeControls extends StatelessWidget {
  final int bpm;
  final String meter;
  final bool isPlaying;
  final bool isLeader;
  final Function(int) onBpmChanged;
  final Function(String) onMeterChanged;
  final VoidCallback onStart;
  final VoidCallback onStop;

  const MetronomeControls({
    super.key,
    required this.bpm,
    required this.meter,
    required this.isPlaying,
    required this.isLeader,
    required this.onBpmChanged,
    required this.onMeterChanged,
    required this.onStart,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isLeader)
              const Padding(
                padding: EdgeInsets.only(bottom: 8.0),
                child: Text(
                  'Solo el leader puede controlar el metrónomo',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
              ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: isLeader ? () => onBpmChanged(bpm - 1) : null,
                  icon: const Icon(Icons.remove),
                ),
                Text(
                  '$bpm BPM',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                IconButton(
                  onPressed: isLeader ? () => onBpmChanged(bpm + 1) : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            Slider(
              value: bpm.toDouble(),
              min: 30,
              max: 300,
              divisions: 270,
              label: '$bpm BPM',
              onChanged: isLeader ? (value) => onBpmChanged(value.toInt()) : null,
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Compás: '),
                DropdownButton<String>(
                  value: meter,
                  items: const [
                    DropdownMenuItem(value: '4/4', child: Text('4/4')),
                    DropdownMenuItem(value: '3/4', child: Text('3/4')),
                    DropdownMenuItem(value: '2/4', child: Text('2/4')),
                    DropdownMenuItem(value: '6/8', child: Text('6/8')),
                  ],
                  onChanged: isLeader ? (value) { if (value != null) onMeterChanged(value); } : null,
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: isPlaying
                  ? (isLeader ? onStop : null)
                  : (isLeader ? onStart : null),
              icon: Icon(isPlaying ? Icons.stop : Icons.play_arrow),
              label: Text(isPlaying ? 'Detener' : 'Iniciar'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: isPlaying ? Colors.red : Colors.green,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

