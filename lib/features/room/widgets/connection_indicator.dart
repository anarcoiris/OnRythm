import 'package:flutter/material.dart';
import '../../../core/services/network_service.dart' as network;
import 'package:provider/provider.dart';

/// Widget que muestra el estado de conexión de red
class ConnectionIndicator extends StatelessWidget {
  const ConnectionIndicator({super.key});

  @override
  Widget build(BuildContext context) {
    final networkService = context.read<network.NetworkService>();
    
    return StreamBuilder<network.ConnectionState>(
      stream: networkService.connectionState,
      initialData: networkService.connectionStateValue,
      builder: (context, snapshot) {
        final state = snapshot.data ?? network.ConnectionState.disconnected;
        return _buildIndicator(context, state, networkService);
      },
    );
  }

  Widget _buildIndicator(BuildContext context, network.ConnectionState state, network.NetworkService networkService) {
    late IconData icon;
    late Color color;
    late String text;
    bool showReconnectButton = false;

    switch (state) {
      case network.ConnectionState.connected:
        icon = Icons.wifi;
        color = Colors.green;
        text = 'Conectado';
        break;
      case network.ConnectionState.connecting:
        icon = Icons.wifi_find;
        color = Colors.orange;
        text = 'Conectando...';
        break;
      case network.ConnectionState.reconnecting:
        icon = Icons.wifi_protected_setup;
        color = Colors.orange;
        text = 'Reconectando...';
        break;
      case network.ConnectionState.error:
        icon = Icons.wifi_off;
        color = Colors.red;
        text = 'Error';
        showReconnectButton = true;
        break;
      case network.ConnectionState.disconnected:
        icon = Icons.wifi_off;
        color = Colors.grey;
        text = 'Desconectado';
        showReconnectButton = true;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (showReconnectButton) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () async {
                try {
                  await networkService.reconnect();
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error al reconectar: $e')),
                    );
                  }
                }
              },
              child: Icon(
                Icons.refresh,
                size: 16,
                color: color,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

