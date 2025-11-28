import 'package:flutter/material.dart';
import '../../../core/models/participant.dart';

class ParticipantList extends StatelessWidget {
  final List<Participant> participants;

  const ParticipantList({
    super.key,
    required this.participants,
  });

  @override
  Widget build(BuildContext context) {
    if (participants.isEmpty) {
      return const Center(
        child: Text('No hay participantes'),
      );
    }

    return ListView.builder(
      shrinkWrap: true,
      itemCount: participants.length,
      itemBuilder: (context, index) {
        final participant = participants[index];
        return _ParticipantTile(participant: participant);
      },
    );
  }
}

class _ParticipantTile extends StatelessWidget {
  final Participant participant;

  const _ParticipantTile({required this.participant});

  @override
  Widget build(BuildContext context) {
    // Determinar color del avatar según rol
    Color avatarColor;
    IconData avatarIcon;
    
    if (participant.isAdmin) {
      avatarColor = Colors.purple;
      avatarIcon = Icons.admin_panel_settings;
    } else if (participant.isLeader) {
      avatarColor = Colors.amber;
      avatarIcon = Icons.star;
    } else {
      avatarColor = Theme.of(context).colorScheme.primary;
      avatarIcon = Icons.person;
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: avatarColor,
          child: Icon(
            avatarIcon,
            color: Colors.white,
          ),
        ),
        title: Row(
          children: [
            Expanded(child: Text(participant.name)),
            if (participant.isAdmin) ...[
              const SizedBox(width: 4),
              const Icon(Icons.admin_panel_settings, size: 16, color: Colors.purple),
              const SizedBox(width: 4),
            ],
            if (participant.isLeader) ...[
              const SizedBox(width: 4),
              const Icon(Icons.star, size: 16, color: Colors.amber),
            ],
          ],
        ),
        subtitle: Text(_getStatusText(participant.status)),
        trailing: participant.latency != null
            ? Chip(
                label: Text('${participant.latency!.toStringAsFixed(0)}ms'),
                backgroundColor: _getLatencyColor(participant.latency!),
              )
            : null,
      ),
    );
  }

  String _getStatusText(ParticipantStatus status) {
    switch (status) {
      case ParticipantStatus.connected:
        return 'Conectado';
      case ParticipantStatus.disconnected:
        return 'Desconectado';
      case ParticipantStatus.syncing:
        return 'Sincronizando...';
      case ParticipantStatus.playing:
        return 'Reproduciendo';
    }
  }

  Color _getLatencyColor(double latency) {
    if (latency < 30) return Colors.green;
    if (latency < 100) return Colors.orange;
    return Colors.red;
  }
}

