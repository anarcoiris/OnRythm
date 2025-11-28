enum ParticipantStatus {
  connected,
  disconnected,
  syncing,
  playing,
}

class Participant {
  final String id;
  final String name;
  final ParticipantStatus status;
  final double? latency;
  final DateTime joinedAt;
  final bool isLeader;
  final bool isAdmin;

  Participant({
    required this.id,
    required this.name,
    required this.status,
    this.latency,
    required this.joinedAt,
    this.isLeader = false,
    this.isAdmin = false,
  });

  factory Participant.fromJson(Map<String, dynamic> json) {
    return Participant(
      id: json['id'] as String,
      name: json['name'] as String,
      status: ParticipantStatus.values.firstWhere(
        (e) => e.toString() == json['status'],
        orElse: () => ParticipantStatus.connected,
      ),
      latency: json['latency'] as double?,
      joinedAt: DateTime.parse(json['joined_at'] as String),
      isLeader: json['is_leader'] as bool? ?? false,
      isAdmin: json['is_admin'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'status': status.toString(),
      'latency': latency,
      'joined_at': joinedAt.toIso8601String(),
      'is_leader': isLeader,
      'is_admin': isAdmin,
    };
  }

  Participant copyWith({
    String? id,
    String? name,
    ParticipantStatus? status,
    double? latency,
    DateTime? joinedAt,
    bool? isLeader,
    bool? isAdmin,
  }) {
    return Participant(
      id: id ?? this.id,
      name: name ?? this.name,
      status: status ?? this.status,
      latency: latency ?? this.latency,
      joinedAt: joinedAt ?? this.joinedAt,
      isLeader: isLeader ?? this.isLeader,
      isAdmin: isAdmin ?? this.isAdmin,
    );
  }
}

